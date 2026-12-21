# ICARUS removal planner. No arbitrary recursive deletion, no client/SteamCMD
# removal. A reviewed, freshly reconstructed plan is required before mutation.
# Loaded alongside Core.ps1 and Transfer-Core.ps1. Windows PowerShell 5.1.
function Get-MaintenancePath([string]$Path){
    if([string]::IsNullOrWhiteSpace($Path) -or $Path -notmatch '^[A-Za-z]:\\' -or $Path.Substring(2) -match '[:*?"<>|\x00-\x1f]' -or $Path -match '(?:^|\\)\.{1,2}(?:\\|$)' -or $Path -match '[ .](?:\\|$)'){throw 'Maintenance requires an ordinary absolute local drive path.'}
    $full=[IO.Path]::GetFullPath($Path).TrimEnd('\')
    if($full.Length -le 3){throw 'Maintenance cannot target a drive root.'}
    [void](Get-SafeTransferPath $full)
    return $full
}
function Test-MaintenanceWithin([string]$Path,[string]$Root){
    return ($Path.Equals($Root,[StringComparison]::OrdinalIgnoreCase) -or $Path.StartsWith($Root+'\',[StringComparison]::OrdinalIgnoreCase))
}
function Test-MaintenanceOverlap([string]$A,[string]$B){
    return ((Test-MaintenanceWithin $A $B) -or (Test-MaintenanceWithin $B $A))
}
function Assert-MaintenanceOrdinary($Item){
    if(!$Item -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Linked or inaccessible maintenance entry. Nothing will be removed through a link.'}
    if($Item -isnot [IO.FileInfo] -and $Item -isnot [IO.DirectoryInfo]){throw 'Maintenance encountered an unexpected filesystem object.'}
}
function Get-MaintenanceSnapshot([string]$Path){
    $root=Get-MaintenancePath $Path
    $item=Get-Item -LiteralPath $root -Force -ErrorAction Stop
    Assert-MaintenanceOrdinary $item
    $queue=New-Object 'System.Collections.Generic.Stack[System.IO.FileSystemInfo]'
    $queue.Push($item)
    $rows=New-Object 'System.Collections.Generic.List[object]'
    [long]$bytes=0;[int]$count=0
    while($queue.Count){
        $entry=$queue.Pop();Assert-MaintenanceOrdinary $entry
        if(!(Test-MaintenanceWithin $entry.FullName $root)){throw 'Maintenance entry escaped the target.'}
        $rel=if($entry.FullName -eq $root){''}else{$entry.FullName.Substring($root.Length+1)}
        if($rows.Count -ge 250000){throw 'Maintenance target exceeds the safe scan limit. Review it manually.'}
        if($entry -is [IO.DirectoryInfo]){
            [void](Get-MaintenancePath $entry.FullName)
            $rows.Add([pscustomobject]@{Rel=$rel;Directory=$true;Length=[long]0;Ticks=[long]0})
            foreach($child in Get-ChildItem -LiteralPath $entry.FullName -Force -ErrorAction Stop){Assert-MaintenanceOrdinary $child;$queue.Push($child)}
        }else{
            $rows.Add([pscustomobject]@{Rel=$rel;Directory=$false;Length=[long]$entry.Length;Ticks=[long]$entry.LastWriteTimeUtc.Ticks})
            $bytes+=[long]$entry.Length;$count++
        }
    }
    $sorted=@($rows | Sort-Object Rel)
    $json=ConvertTo-Json -InputObject $sorted -Depth 3 -Compress
    $hasher=[Security.Cryptography.SHA256]::Create()
    try{$stamp=[BitConverter]::ToString($hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($json))).Replace('-','')}finally{$hasher.Dispose()}
    [pscustomobject]@{Path=$root;Rows=$sorted;Bytes=$bytes;Count=$count;Stamp=$stamp;Directory=($item -is [IO.DirectoryInfo])}
}
function Get-MaintenanceHashMap($Snapshot){
    $actual=@{}
    foreach($row in $Snapshot.Rows){if(!$row.Directory){$actual[$row.Rel]=$row}}
    return $actual
}
function Test-MaintenanceWorldBackup([string]$Folder){
    try{
        $snap=Get-MaintenanceSnapshot $Folder;$actual=Get-MaintenanceHashMap $snap
        if(!$actual.ContainsKey('_manifest.json')){return $false}
        $parsed=Get-Content -LiteralPath (Join-Path $Folder '_manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json;$manifest=@($parsed)
        if(!$manifest.Count -or $actual.Count -ne ($manifest.Count+1)){return $false}
        $seen=@{}
        foreach($m in $manifest){
            $rel=[string]$m.file
            if(!$rel -or $rel -eq '_manifest.json' -or !$actual.ContainsKey($rel) -or $seen.ContainsKey($rel) -or $m.sha256 -notmatch '^[0-9a-fA-F]{64}$'){return $false}
            $seen[$rel]=$true
            if((Get-FileHash -LiteralPath (Join-Path $Folder $rel) -Algorithm SHA256).Hash -ne $m.sha256){return $false}
        }
        return $true
    }catch{return $false}
}
function Test-MaintenanceServerTransfer([string]$Folder,[string[]]$ServerDestinations){
    try{
        $snapshot=Get-MaintenanceSnapshot $Folder;$actual=Get-MaintenanceHashMap $snapshot
        if(!$actual.ContainsKey('transfer.json')){return $false}
        $m=Get-Content -LiteralPath (Join-Path $Folder 'transfer.json') -Raw -Encoding UTF8|ConvertFrom-Json
        if($m.Schema -ne 1 -or $m.Kind -notin @('World','Mods') -or [string]$m.Destination -notin $ServerDestinations){return $false}
        if(!$m.Files -or ($m.Kind -eq 'World' -and @($m.Files).Count -ne 1)){return $false}
        $wanted=@{'transfer.json'=$true}
        foreach($entry in @($m.Files)){
            Assert-TransferName ([string]$entry.Name) ([string]$m.Kind)
            if(!$entry.Before -and !$entry.After){return $false}
            foreach($pair in @(@('before',[string]$entry.Before),@('staged',[string]$entry.After))){
                if(!$pair[1]){continue}
                $rel=$pair[0]+'\'+$entry.Name
                if($pair[1] -notmatch '^[0-9a-fA-F]{64}$' -or !$actual.ContainsKey($rel) -or $wanted.ContainsKey($rel)){return $false}
                $wanted[$rel]=$true
                if((Get-FileHash -LiteralPath (Join-Path $Folder $rel) -Algorithm SHA256).Hash -ne $pair[1]){return $false}
            }
        }
        return ($wanted.Count -eq $actual.Count)
    }catch{return $false}
}
function Add-MaintenanceCandidate($Targets,[string]$Path,[string]$Category){
    if(!(Test-Path -LiteralPath $Path)){return}
    $p=Get-MaintenancePath $Path
    foreach($t in $Targets){if(Test-MaintenanceOverlap $t.Path $p){throw 'Maintenance targets overlap. Review the applied paths.'}}
    $snap=Get-MaintenanceSnapshot $p
    $Targets.Add([pscustomobject]@{Path=$p;Category=$Category;Count=$snap.Count;Bytes=$snap.Bytes;Stamp=$snap.Stamp;Directory=$snap.Directory})
}
function Get-DediDeckMaintenancePlan {
    param([Parameter(Mandatory=$true)][string]$Install,[Parameter(Mandatory=$true)][string]$Data,[Parameter(Mandatory=$true)][string]$Steam,
          [string[]]$ProtectedRoots=@(),[string[]]$ProtectedContainers=@(),
          [ValidateSet('Uninstall','Reinstall','Wipe')][string]$Mode='Uninstall',
          [bool]$RemoveSettings=$false,[bool]$RemoveWorlds=$false,[bool]$RemoveBackups=$false,[bool]$RemoveMods=$false)
    $i=Get-MaintenancePath $Install;$d=Get-MaintenancePath $Data;$s=Get-MaintenancePath $Steam
    if((Test-MaintenanceOverlap $i $s) -or (Test-MaintenanceOverlap $d $s)){throw 'Server paths overlap SteamCMD. Correct the applied paths first.'}
    if((Test-MaintenanceOverlap $i $d) -and $d -ne (Join-Path $i 'Icarus')){throw 'Overlapping installation and data paths are unsupported except the standard Icarus subfolder.'}
    foreach($root in $ProtectedRoots){
        if(!$root){continue}
        $p=Get-MaintenancePath $root
        if((Test-MaintenanceOverlap $p $i) -or (Test-MaintenanceOverlap $p $d)){throw "Server path overlaps protected files: $p"}
    }
    foreach($container in $ProtectedContainers){
        if(!$container){continue}
        $p=Get-MaintenancePath $container
        if((Test-MaintenanceWithin $p $i) -or (Test-MaintenanceWithin $p $d)){throw "Server path would include a protected container: $p"}
    }
    if($Mode -eq 'Wipe'){$RemoveSettings=$true;$RemoveWorlds=$true;$RemoveBackups=$true;$RemoveMods=$true}
    $exe=Join-Path $i 'IcarusServer.exe'
    $ship=Join-Path $i 'Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe'
    foreach($clientExe in @('Icarus.exe','Icarus\Binaries\Win64\Icarus-Win64-Shipping.exe','Icarus\Binaries\Win64\Icarus-Win64-Development.exe','Icarus\Binaries\Win64\Icarus-Win64-Test.exe')){
        if(Test-Path -LiteralPath (Join-Path $i $clientExe)){throw 'Normal ICARUS game binaries detected. Maintenance refused.'}
    }
    foreach($clientData in @('Saved\Config\WindowsClient','Saved\PlayerData\Local')){
        if(Test-Path -LiteralPath (Join-Path $d $clientData)){throw 'Possible normal-game data detected in the selected server data folder. Maintenance refused.'}
    }
    $hasExe=Test-Path -LiteralPath $exe -PathType Leaf;$hasShip=Test-Path -LiteralPath $ship -PathType Leaf
    if($hasExe -ne $hasShip){throw 'Incomplete server identity. Use Verify / Repair before removal.'}
    $targets=New-Object 'System.Collections.Generic.List[object]'
    $notes=New-Object 'System.Collections.Generic.List[string]'
    $settings=Join-Path $d 'Saved\Config\WindowsServer'
    $worldRoot=Join-Path $d 'Saved\PlayerData\DedicatedServer'
    $worlds=Join-Path $worldRoot 'Prospects'
    $active=Join-Path $i 'Icarus\Content\Paks\mods'
    $disabled=Join-Path $d 'CompanionDisabledMods'
    $backs=Join-Path $d 'CompanionBackups'
    if(!$hasExe){
        if($Mode -ne 'Wipe' -or (!(Test-Path -LiteralPath (Join-Path $settings 'ServerSettings.ini') -PathType Leaf) -and !(Test-Path -LiteralPath $worlds -PathType Container))){
            throw 'No complete dedicated server detected at the applied installation path. No removal planned.'
        }
        $notes.Add('Server binaries are already absent. Only identifiable server data will be considered.')
    }else{
        # These are deliberately specific server-installation roots, not the
        # installation directory as a whole. Unknown root files remain untouched.
        [void](Get-MaintenancePath $ship)
        Add-MaintenanceCandidate $targets $exe 'Server binaries'
        foreach($rel in @('Engine','Icarus\Binaries','Icarus\Plugins','Icarus\Config')){
            Add-MaintenanceCandidate $targets (Join-Path $i $rel) 'Server binaries'
        }
        $content=Join-Path $i 'Icarus\Content'
        if(Test-Path -LiteralPath $content){
            [void](Get-MaintenancePath $content)
            foreach($entry in Get-ChildItem -LiteralPath $content -Force -ErrorAction Stop){
                Assert-MaintenanceOrdinary $entry
                if($entry.Name -eq 'Paks'){continue}
                # Non-PAK content can include manually placed files; preserve it.
                $notes.Add("Unclassified content left in place: $($entry.FullName)")
            }
        }
        $paks=Join-Path $content 'Paks'
        if(Test-Path -LiteralPath $paks){
            [void](Get-MaintenancePath $paks)
            foreach($entry in Get-ChildItem -LiteralPath $paks -Force -ErrorAction Stop){
                Assert-MaintenanceOrdinary $entry
                if($entry.Name -eq 'mods'){continue}
                # Only recognized Unreal base package names; arbitrary custom
                # PAKs outside the managed mod directory are not classified.
                if(!$entry.PSIsContainer -and $entry.Name -match '^(pakchunk[0-9]+(?:[-_.].*)?|Icarus(?:Server)?[-_]WindowsServer(?:[-_.].*)?)\.(pak|sig|utoc|ucas)$'){
                    Add-MaintenanceCandidate $targets $entry.FullName 'Server binaries'
                }else{$notes.Add("Unclassified package left in place: $($entry.FullName)")}
            }
        }
        $manifest=Join-Path $i 'steamapps\appmanifest_2089300.acf'
        if(Test-Path -LiteralPath $manifest -PathType Leaf){
            [void](Get-MaintenancePath $manifest)
            if((Get-Content -LiteralPath $manifest -Raw -ErrorAction Stop) -match '(?im)^\s*"appid"\s*"2089300"\s*$'){Add-MaintenanceCandidate $targets $manifest 'Server binaries'}
            else{$notes.Add('Unrecognized Steam manifest left in place.')}
        }
    }
    if($RemoveSettings){Add-MaintenanceCandidate $targets $settings 'Server settings'}
    if($RemoveWorlds){Add-MaintenanceCandidate $targets $worldRoot 'Worlds and saves'}
    if($RemoveMods){Add-MaintenanceCandidate $targets $active 'Server mods';Add-MaintenanceCandidate $targets $disabled 'Server mods'}
    if($Mode -eq 'Wipe'){
        foreach($rel in @('Saved\Logs','Saved\Crashes')){Add-MaintenanceCandidate $targets (Join-Path $d $rel) 'Server logs'}
    }
    if($RemoveBackups -and (Test-Path -LiteralPath $backs -PathType Container)){
        [void](Get-MaintenancePath $backs)
        foreach($entry in Get-ChildItem -LiteralPath $backs -Force -ErrorAction Stop){
            Assert-MaintenanceOrdinary $entry
            if($entry.PSIsContainer -and $entry.Name -eq 'Transfers'){
                foreach($transfer in Get-ChildItem -LiteralPath $entry.FullName -Force -ErrorAction Stop){
                    Assert-MaintenanceOrdinary $transfer
                    if($transfer.PSIsContainer -and $transfer.Name -match '^(World|Mods)_\d{8}_\d{6}_\d{3}_[0-9a-f]{8}$' -and (Test-MaintenanceServerTransfer $transfer.FullName @($worlds,$active,$disabled))){
                        Add-MaintenanceCandidate $targets $transfer.FullName 'Verified server backups'
                    }else{$notes.Add("Client, incomplete or unverified transfer backup retained: $($transfer.FullName)")}
                }
            }elseif($entry.PSIsContainer -and $entry.Name -match '^Worlds_(?:Auto_\d{8}_\d{6}_\d{3}_[0-9a-f]{8}|\d{8}_\d{6}_\d{3}_[0-9a-f]{6})$' -and (Test-MaintenanceWorldBackup $entry.FullName)){
                Add-MaintenanceCandidate $targets $entry.FullName 'Verified server backups'
            }else{$notes.Add("Incomplete or unverified backup retained: $($entry.FullName)")}
        }
    }
    if(!$targets.Count){throw 'No identifiable server files match the selected maintenance operation.'}
    foreach($t in $targets){
        if(!(Test-MaintenanceWithin $t.Path $i) -and !(Test-MaintenanceWithin $t.Path $d)){throw 'Maintenance target escaped applied paths.'}
        if($t.Path -eq $i -or $t.Path -eq $d){throw 'Maintenance cannot remove an entire configured root.'}
        if(Test-MaintenanceOverlap $t.Path $s){throw 'Maintenance target overlaps SteamCMD.'}
        foreach($p in $ProtectedRoots){if($p -and (Test-MaintenanceOverlap $t.Path (Get-MaintenancePath $p))){throw 'Maintenance target overlaps protected files.'}}
    }
    [long]$bytes=0;[long]$count=0;foreach($t in $targets){$bytes+=$t.Bytes;$count+=$t.Count}
    $phrase=if($Mode -eq 'Wipe' -or $RemoveSettings -or $RemoveWorlds -or $RemoveBackups -or $RemoveMods){'DELETE ICARUS'}elseif($Mode -eq 'Reinstall'){'REINSTALL ICARUS'}else{'UNINSTALL ICARUS'}
    [pscustomobject]@{Mode=$Mode;Install=$i;Data=$d;Steam=$s;RemoveSettings=$RemoveSettings;RemoveWorlds=$RemoveWorlds;RemoveBackups=$RemoveBackups;RemoveMods=$RemoveMods
        Targets=@($targets.ToArray() | Sort-Object Path);Notes=@($notes.ToArray());Bytes=$bytes;Count=$count;Phrase=$phrase}
}
function Assert-MaintenanceSamePlan($Reviewed,$Fresh){
    if(!$Reviewed -or !$Fresh){throw 'Preview the maintenance operation first.'}
    foreach($key in @('Mode','Install','Data','Steam','RemoveSettings','RemoveWorlds','RemoveBackups','RemoveMods','Phrase')){
        if($Reviewed.$key -cne $Fresh.$key){throw 'Maintenance options or applied paths changed. Preview again.'}
    }
    $a=@($Reviewed.Targets);$b=@($Fresh.Targets)
    if($a.Count -ne $b.Count){throw 'Files changed since preview. Preview again.'}
    for($n=0;$n -lt $a.Count;$n++){
        if($a[$n].Path -cne $b[$n].Path -or $a[$n].Stamp -cne $b[$n].Stamp -or $a[$n].Category -cne $b[$n].Category){throw 'Files changed since preview. Preview again.'}
    }
}
function Remove-MaintenanceStaged($Snapshot){
    # Delete precisely the scanned file entries, then empty directories deepest
    # first. Never recursively delete a live or staged root in one operation.
    $path=$Snapshot.Path
    $fresh=Get-MaintenanceSnapshot $path
    if($fresh.Stamp -cne $Snapshot.Stamp){throw "Staged files changed. Recovery files retained at $path"}
    foreach($row in @($fresh.Rows|Where-Object{!$_.Directory})){
        $file=if($row.Rel){Join-Path $path $row.Rel}else{$path}
        $file=Get-MaintenancePath $file
        $item=Get-Item -LiteralPath $file -Force -ErrorAction Stop;Assert-MaintenanceOrdinary $item
        if($item.PSIsContainer -or $item.Length -ne $row.Length -or $item.LastWriteTimeUtc.Ticks -ne $row.Ticks){throw "Staged file changed: $file"}
        # If the file is read-only or locked, stop rather than changing attributes.
        [IO.File]::Delete($file)
    }
    foreach($row in @($fresh.Rows|Where-Object Directory|Sort-Object @{Expression={$_.Rel.Length};Descending=$true})){
        $dir=if($row.Rel){Join-Path $path $row.Rel}else{$path}
        $dir=Get-MaintenancePath $dir
        $item=Get-Item -LiteralPath $dir -Force -ErrorAction Stop;Assert-MaintenanceOrdinary $item
        [IO.Directory]::Delete($dir,$false)
    }
}
function Invoke-DediDeckMaintenance {
    param($Reviewed,[string]$Confirmation,[string]$Install,[string]$Data,[string]$Steam,[string[]]$ProtectedRoots=@(),[string[]]$ProtectedContainers=@())
    Assert-TransferOffline
    if(!$Reviewed -or $Confirmation -cne $Reviewed.Phrase){throw 'The exact confirmation phrase is required.'}
    # Reconstruct from the live applied paths/options; never trust supplied file paths.
    $fresh=Get-DediDeckMaintenancePlan -Install $Install -Data $Data -Steam $Steam -ProtectedRoots $ProtectedRoots -ProtectedContainers $ProtectedContainers -Mode $Reviewed.Mode -RemoveSettings $Reviewed.RemoveSettings -RemoveWorlds $Reviewed.RemoveWorlds -RemoveBackups $Reviewed.RemoveBackups -RemoveMods $Reviewed.RemoveMods
    Assert-MaintenanceSamePlan $Reviewed $fresh
    if($Confirmation -cne $fresh.Phrase){throw 'Confirmation no longer matches the operation.'}
    $moved=New-Object 'System.Collections.Generic.List[object]'
    try{
        foreach($t in $fresh.Targets){
            Assert-TransferOffline
            $snap=Get-MaintenanceSnapshot $t.Path
            if($snap.Stamp -cne $t.Stamp){throw 'File changed during staging.'}
            $stage=$t.Path+'.dedideck-removal-'+[guid]::NewGuid().ToString('N')
            [void](Get-MaintenancePath $stage)
            if(Test-Path -LiteralPath $stage){throw 'Staging name collision.'}
            if($t.Directory){[IO.Directory]::Move($t.Path,$stage)}else{[IO.File]::Move($t.Path,$stage)}
            $moved.Add([pscustomobject]@{Original=$t.Path;Stage=$stage;Directory=$t.Directory;Stamp=$t.Stamp})
        }
        foreach($m in $moved){
            Assert-TransferOffline
            $snap=Get-MaintenanceSnapshot $m.Stage
            if($snap.Stamp -cne $m.Stamp){throw 'Staged contents changed.'}
        }
        Assert-TransferOffline
    }catch{
        $reason=$_.Exception.Message;$left=@()
        for($n=$moved.Count-1;$n -ge 0;$n--){
            $m=$moved[$n]
            try{
                Assert-TransferOffline
                [void](Get-MaintenancePath $m.Original);[void](Get-MaintenancePath $m.Stage)
                if(Test-Path -LiteralPath $m.Original){throw 'Original path occupied.'}
                if((Get-MaintenanceSnapshot $m.Stage).Stamp -cne $m.Stamp){throw 'Staged contents changed.'}
                if($m.Directory){[IO.Directory]::Move($m.Stage,$m.Original)}else{[IO.File]::Move($m.Stage,$m.Original)}
            }catch{$left+="$($m.Stage) -> $($m.Original)"}
        }
        if($left.Count){throw "Removal staging failed: $reason. Some recovery files remain (staged location -> original): $($left -join '; ')"}
        throw "Removal cancelled and staged files restored: $reason"
    }
    try{
        foreach($m in $moved){
            Assert-TransferOffline
            $snap=Get-MaintenanceSnapshot $m.Stage
            if($snap.Stamp -cne $m.Stamp){throw 'Staged contents changed.'}
            Remove-MaintenanceStaged $snap
        }
    }catch{
        $remaining=@($moved|Where-Object {Test-Path -LiteralPath $_.Stage}|ForEach-Object {"$($_.Stage) -> $($_.Original)"})
        throw "Removal was only partially completed: $($_.Exception.Message). No automatic reinstall. Remaining recovery files: $($remaining -join '; ')"
    }
    return $fresh
}
