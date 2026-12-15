# Read-only advisory rules. No network requests, repairs, process actions or data writes.
function Get-IntelligenceLogHints([string]$Tail){
    # Match only explicit error-like lines, not arbitrary informational messages.
    # Fixed advice, never echo log contents (which can contain secrets).
    $lines=@($Tail -split '\r?\n' | Where-Object{$_ -match '(?i)\b(?:error\s*:|fatal\s+error|fatal\s*:)'})
    $text=$lines -join "`n"
    if($text -match '(?i)address already in use|WSAEADDRINUSE|failed to bind|bind failed'){ 'A network port may already be in use. Open Diagnostics and check for another server before changing ports.' }
    if($text -match '(?i)no space left|disk full|not enough space on the disk|ERROR_DISK_FULL'){ 'A log reports insufficient disk space. Make room safely before installing or backing up.' }
    if($text -match '(?i)out of memory|ran out of memory|memory allocation failed'){ 'A log reports a memory allocation problem. Close other apps or consider hosting on a separate PC.' }
    if($text -match '(?i)(?:failed to (?:load|mount|open)|missing|corrupt(?:ed)?)[^\r\n]{0,160}(?:\.pak\b|pak file|mod\b)'){ 'A log suggests a mod or package problem. Compare client and server mods; do not remove mods from a live world.' }
    if($text -match '(?i)access is denied|permission denied|access denied'){ 'A log reports denied access. Check the selected folders and their permissions; avoid disabling security software.' }
}
function Get-IntelligenceDiskSnapshot([string[]]$Paths){
    $seen=@{};$values=@();$unknown=0
    foreach($path in $Paths){
        try{
            if(!$path -or $path -notmatch '^[A-Za-z]:[\\/]'){throw 'Not a local drive path'}
            $root=[IO.Path]::GetPathRoot($path)
            if($seen.ContainsKey($root)){continue};$seen[$root]=$true
            $drive=New-Object IO.DriveInfo($root)
            if(!$drive.IsReady -or $drive.DriveType -notin @([IO.DriveType]::Fixed,[IO.DriveType]::Removable)){throw 'Drive unavailable'}
            $values+= [pscustomobject]@{Drive=$root;FreeGiB=($drive.AvailableFreeSpace/1GB)}
        }catch{$unknown++}
    }
    [pscustomobject]@{Volumes=@($values);Unknown=$unknown;Complete=($unknown -eq 0 -and $values.Count -gt 0)}
}
function Get-IntelligenceReport($Setup,[string]$State,$Disk,[string]$BackupState,[bool]$Scheduled,[bool]$OneShot,[int]$LogErrors=-1,[string[]]$Hints=@(),[double]$RamPercent=-1,[double]$CpuSeconds=0){
    $issues=New-Object 'System.Collections.Generic.List[string]';$unknown=New-Object 'System.Collections.Generic.List[string]';$notes=New-Object 'System.Collections.Generic.List[string]'
    if(!$Setup){$unknown.Add('Setup has not been checked yet.')}
    else{
        if(!$Setup.Installed){$issues.Add('Your server is not installed at the selected location. Use guided setup to install it or select the existing folder.')}
        if(!$Setup.Configured){$issues.Add('Your saved server settings need attention. Review the server name and separate passwords.')}
        if(!$Setup.WorldValid){$issues.Add('The selected world could not be found. Choose an existing world or use the lobby; do not overwrite your saves.')}
    }
    switch -Exact ($State){
        'SERVER RUNNING' {$notes.Add('The server answered a local discovery check. Joining from another PC still needs a real test.')}
        'SERVER STOPPED' {$notes.Add('Server is stopped. This is normal when you are not playing.')}
        'SERVER STARTING' {$unknown.Add('Server is starting. Wait for it to finish before checking connections.')}
        'SHUTTING DOWN' {$unknown.Add('Server is shutting down. Wait for the process to exit.')}
        'INSTALLING / UPDATING' {$unknown.Add('Installation or update is in progress. Wait until it finishes.')}
        'RECOVERY PENDING' {$issues.Add('Crash recovery is pending. Review recent activity before starting again.')}
        default {$unknown.Add('Server discovery or process state is not confirmed. Open Diagnostics if this persists.')}
    }
    if(!$Disk -or !$Disk.Complete){$unknown.Add('Free space is not known for all selected drives.')}
    if($Disk){foreach($v in @($Disk.Volumes)){
        if($null -eq $v -or [double]::IsNaN($v.FreeGiB) -or [double]::IsInfinity($v.FreeGiB) -or $v.FreeGiB -lt 0){$unknown.Add('A storage reading is unavailable.');continue}
        $notes.Add(('Drive {0}: {1:N1} GiB free.' -f $v.Drive,$v.FreeGiB))
        if($v.FreeGiB -lt 5){$issues.Add(('Drive {0} is low on space (under 5 GiB). Free space before backups or updates.' -f $v.Drive))}
    }}
    if($Disk -and $Disk.Volumes.Count -gt 0){$notes.Add('Free-space readings do not guarantee a backup will fit. Rotation needs room for a new verified copy first.')}
    if($BackupState -like 'Backup manifest found:*'){$notes.Add('A completed backup manifest was found. Its files have not been reverified.')}
    elseif($BackupState -eq 'No completed offline backup found'){$issues.Add('No completed offline backup was found. Make a separate backup before changing your world.')}
    else{$unknown.Add('Backup status is not available yet.')}
    if($OneShot){$notes.Add('One offline backup is queued. It will not stop the server.')}
    elseif($Scheduled){$notes.Add('Scheduled backups are armed for this Companion session; they wait until the server is offline.')}
    else{$notes.Add('Scheduled backups are not armed. You can set them up under Automation.')}
    if($LogErrors -lt 0){$unknown.Add('No readable recent log sample yet.')}
    elseif($LogErrors -gt 0){$issues.Add(('The latest bounded log sample contains {0} error line(s). They may be old or repeated, not necessarily active faults.' -f $LogErrors))}
    else{$notes.Add('No explicit error lines in the latest bounded log sample; this does not rule out problems.')}
    foreach($hint in $Hints){if($hint){$issues.Add($hint)}}
    if([double]::IsNaN($RamPercent) -or [double]::IsInfinity($RamPercent) -or $RamPercent -lt 0 -or $RamPercent -gt 100){$unknown.Add('System memory pressure is not known.')}
    elseif($RamPercent -ge 90){$issues.Add('System memory is nearly full. Close unused apps or reduce the workload.')}
    if($State -eq 'SERVER RUNNING' -and $CpuSeconds -ge 60){$issues.Add('Server CPU use has been high for at least a minute. Check Performance and reduce other workloads.')}
    $summary=if($issues.Count){'Needs attention'}elseif($unknown.Count){'Some checks unavailable'}else{'No issues flagged by these checks'}
    $severity=if($issues.Count){'Warning'}elseif($unknown.Count){'Unknown'}else{'OK'}
    $body=@($issues.ToArray())+@($unknown.ToArray())+@($notes.ToArray())
    [pscustomobject]@{Summary=$summary;Severity=$severity;Body=($body -join "`r`n`r`n");Issues=$issues.ToArray();Unknown=$unknown.ToArray()}
}
