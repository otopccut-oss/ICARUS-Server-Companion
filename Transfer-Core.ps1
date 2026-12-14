# Shared transfer operations. Windows PowerShell 5.1, no GUI dependencies.
function Assert-TransferOffline {
    Assert-Offline
    if (@(Get-Process -Name 'Icarus','Icarus-Win64-Shipping','Icarus-Win64-Development','Icarus-Win64-Test','steamcmd' -ErrorAction SilentlyContinue).Count) { throw 'Close ICARUS and SteamCMD before transferring files.' }
}
function Get-SafeTransferPath([string]$Path) {
    $full=[IO.Path]::GetFullPath($Path)
    $p=$full
    while($p){
        if(Test-Path -LiteralPath $p){$item=Get-Item -LiteralPath $p -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Linked path is not supported: $p"}}
        $parent=[IO.Path]::GetDirectoryName($p);if(!$parent -or $parent -eq $p){break};$p=$parent
    }
    return $full
}
function Assert-TransferName([string]$Name,[string]$Kind) {
    if(!$Name -or $Name -ne [IO.Path]::GetFileName($Name) -or $Name -match '[\\/:*?"<>|\x00-\x1f]' -or $Name -match '[ .]$' -or $Name -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)'){throw 'Unsafe file name.'}
    $ext=[IO.Path]::GetExtension($Name)
    if(($Kind -eq 'World' -and $ext -ne '.json') -or ($Kind -eq 'Mods' -and $ext -ne '.pak') -or $Kind -notin @('World','Mods')){throw 'Unexpected file extension or transfer type.'}
    if($Name -eq '_manifest.json'){throw 'Reserved file name.'}
}
function Get-TransferHash([string]$Path) {
    $p=Get-SafeTransferPath $Path
    if(!(Test-Path -LiteralPath $p)){return $null}
    if(!(Test-Path -LiteralPath $p -PathType Leaf)){throw "Expected a regular file: $p"}
    return (Get-FileHash -LiteralPath $p -Algorithm SHA256 -ErrorAction Stop).Hash
}
function Get-ModInventory([string]$Folder) {
    $Folder=Get-SafeTransferPath $Folder
    if(!(Test-Path -LiteralPath $Folder)){return}
    if(!(Test-Path -LiteralPath $Folder -PathType Container)){throw 'Mod path is not a folder.'}
    $items=@(Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Stop)
    if(@($items|Where-Object {$_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $_.Extension -in @('.utoc','.ucas')}).Count){throw 'Nested folders, linked files and IoStore (.utoc/.ucas) packages are unsupported. Review the mods folder manually.'}
    foreach($f in ($items|Where-Object {$_.Extension -eq '.pak'}|Sort-Object Name)){
        Assert-TransferName $f.Name 'Mods'
        [pscustomobject]@{Name=$f.Name;Path=$f.FullName;Hash=(Get-TransferHash $f.FullName);Length=$f.Length;Time=$f.LastWriteTime}
    }
}
function New-TransferEntry([string]$Name,[string]$Source,[string]$Destination,[string]$Kind) {
    Assert-TransferName $Name $Kind
    $target=Join-Path $Destination $Name
    $old=Get-TransferHash $target;$new=$null
    if($Source){$Source=Get-SafeTransferPath $Source;if($Source -eq (Get-SafeTransferPath $target)){throw 'Source and destination are the same file.'};$new=Get-TransferHash $Source;if(!$new){throw "Source missing: $Source"}}
    [pscustomobject]@{Name=$Name;Source=$Source;Old=$old;New=$new;Action=$(if($old -eq $new){'Identical'}elseif(!$old){'Add'}elseif(!$new){'Remove'}else{'Replace'})}
}
function Get-ModPlan([string]$Source,[string]$Destination,[bool]$Mirror=$false) {
    $src=Get-SafeTransferPath $Source;$dst=Get-SafeTransferPath $Destination
    if($src -eq $dst){throw 'Client and server mods folders are the same.'}
    $a=@(Get-ModInventory $src);$b=@(Get-ModInventory $dst)
    foreach($f in $a){New-TransferEntry $f.Name $f.Path $dst 'Mods'}
    foreach($f in $b){if($f.Name -notin @($a|ForEach-Object Name)){if($Mirror){New-TransferEntry $f.Name '' $dst 'Mods'}else{[pscustomobject]@{Name=$f.Name;Source='';Old=$f.Hash;New=$f.Hash;Action='Server only (keep)'}}}}
}
function Assert-TransferPlan($Entries,[string]$Destination,[string]$Kind) {
    $seen=@{}
    foreach($e in $Entries){
        Assert-TransferName $e.Name $Kind
        if($seen.ContainsKey($e.Name)){throw 'Duplicate file in plan.'};$seen[$e.Name]=$true
        if((Get-TransferHash (Join-Path $Destination $e.Name)) -ne $e.Old){throw "Destination changed since preview: $($e.Name). Refresh and retry."}
        if($e.Source -and (Get-TransferHash $e.Source) -ne $e.New){throw "Source changed since preview: $($e.Name). Refresh and retry."}
        if($e.Old -ne $e.New -and $e.New -and !$e.Source){throw 'Missing transfer source.'}
    }
}
function Set-TransferFile([string]$Target,[string]$Source,[string]$Expected) {
    # Copy to a unique sibling and replace atomically on the destination volume.
    $Target=Get-SafeTransferPath $Target
    if(!$Source){if(Test-Path -LiteralPath $Target){[IO.File]::Delete($Target)};return}
    $tmp=$Target+'.companion.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try {
        $hash=Copy-Verified $Source $tmp
        if($hash -ne $Expected){throw 'Staged content failed verification.'}
        if(Test-Path -LiteralPath $Target){[IO.File]::Replace($tmp,$Target,[NullString]::Value)}else{[IO.File]::Move($tmp,$Target)}
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}
function Invoke-Transfer($Entries,[string]$Destination,[string]$BackupRoot,[string]$Kind) {
    Assert-TransferOffline
    $Destination=Get-SafeTransferPath $Destination;$BackupRoot=Get-SafeTransferPath $BackupRoot
    $entries=@($Entries);Assert-TransferPlan $entries $Destination $Kind
    $changes=@($entries|Where-Object {$_.Old -ne $_.New});if(!$changes.Count){return $null}
    if($Kind -eq 'World' -and $changes.Count -ne 1){throw 'Only one prospect per transfer is supported.'}
    New-Item -ItemType Directory -Force -Path $BackupRoot|Out-Null
    $backup=Join-Path $BackupRoot ($Kind+'_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $partial=$backup+'.partial';$before=Join-Path $partial 'before';$stage=Join-Path $partial 'staged'
    New-Item -ItemType Directory -Path $before,$stage -Force|Out-Null
    $manifest=@()
    foreach($e in $changes){
        if($e.Old){if((Copy-Verified (Join-Path $Destination $e.Name) (Join-Path $before $e.Name)) -ne $e.Old){throw 'Backup hash changed.'}}
        if($e.New){if((Copy-Verified $e.Source (Join-Path $stage $e.Name)) -ne $e.New){throw 'Source hash changed.'}}
        $manifest+=[pscustomobject]@{Name=$e.Name;Before=$e.Old;After=$e.New}
    }
    @{Schema=1;Kind=$Kind;Destination=$Destination;Files=$manifest}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $partial 'transfer.json') -Encoding UTF8
    Assert-TransferOffline;Assert-TransferPlan $entries $Destination $Kind
    [IO.Directory]::Move($partial,$backup)
    $before=Join-Path $backup 'before';$stage=Join-Path $backup 'staged';$done=@()
    try {
        New-Item -ItemType Directory -Force -Path $Destination|Out-Null
        foreach($e in $changes){
            Assert-TransferOffline
            $target=Join-Path $Destination $e.Name
            if((Get-TransferHash $target) -ne $e.Old){throw 'Destination changed during transfer.'}
            $from=if($e.New){Join-Path $stage $e.Name}else{''}
            Set-TransferFile $target $from $e.New
            $done+= $e
            if((Get-TransferHash $target) -ne $e.New){throw 'Final hash verification failed.'}
        }
        Assert-TransferOffline
        foreach($e in $changes){if((Get-TransferHash (Join-Path $Destination $e.Name)) -ne $e.New){throw 'Final verification failed.'}}
        # Retain staged originals as well as the prior destination for manual recovery.
        return $backup
    }catch{
        $failure=$_.Exception.Message
        try{
            Assert-TransferOffline
            for($i=$done.Count-1;$i -ge 0;$i--){$e=$done[$i];$target=Join-Path $Destination $e.Name;if((Get-TransferHash $target) -ne $e.New){throw 'Destination changed; automatic rollback would be unsafe.'};$from=if($e.Old){Join-Path $before $e.Name}else{''};Set-TransferFile $target $from $e.Old;if((Get-TransferHash $target) -ne $e.Old){throw 'Rollback verification failed.'}}
        }catch{throw "Transfer failed: $failure. Automatic rollback incomplete: $($_.Exception.Message). Stop the game/server and review backup: $backup"}
        throw "Transfer failed; applied changes rolled back. $failure. Backup: $backup"
    }
}
function Get-TransferRestorePlan([string]$Manifest,[string]$Destination,[string]$Kind) {
    $Manifest=Get-SafeTransferPath $Manifest;$Destination=Get-SafeTransferPath $Destination
    if([IO.Path]::GetFileName($Manifest) -ne 'transfer.json' -or (Split-Path -Leaf (Split-Path -Parent $Manifest)) -like '*.partial'){throw 'Select a completed transfer.json backup.'}
    $m=Get-Content -LiteralPath $Manifest -Raw -ErrorAction Stop|ConvertFrom-Json
    if($m.Schema -ne 1 -or $m.Kind -ne $Kind -or $m.Destination -ne $Destination){throw 'Backup does not match this destination or transfer type.'}
    if(!@($m.Files).Count -or ($Kind -eq 'World' -and @($m.Files).Count -ne 1)){throw 'Invalid backup manifest.'}
    foreach($e in $m.Files){
        Assert-TransferName $e.Name $Kind
        if($e.Before -and $e.Before -notmatch '^[0-9A-Fa-f]{64}$'){throw 'Invalid backup hash.'}
        $source=if($e.Before){Join-Path (Join-Path (Split-Path -Parent $Manifest) 'before') $e.Name}else{''}
        if($source -and (Get-TransferHash $source) -ne $e.Before){throw "Backup hash mismatch: $($e.Name)"}
        New-TransferEntry $e.Name $source $Destination $Kind
    }
}
function Export-ModPack([string]$Folder,[string]$Zip) {
    Assert-TransferOffline
    $files=@(Get-ModInventory $Folder);if(!$files.Count){throw 'No .pak mods to export.'}
    $Zip=Get-SafeTransferPath $Zip
    if([IO.Path]::GetExtension($Zip) -ne '.zip' -or (Test-Path -LiteralPath $Zip)){throw 'Choose a new ZIP file; existing archives are not overwritten.'}
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Add-Type -AssemblyName System.IO.Compression
    $tmp=$Zip+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        $z=[IO.Compression.ZipFile]::Open($tmp,[IO.Compression.ZipArchiveMode]::Create)
        try{foreach($f in $files){[void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,$f.Path,$f.Name,[IO.Compression.CompressionLevel]::Optimal)}}finally{$z.Dispose()}
        $z=[IO.Compression.ZipFile]::OpenRead($tmp)
        try{
            if($z.Entries.Count -ne $files.Count){throw 'Archive entry count mismatch.'}
            foreach($f in $files){$entry=$z.GetEntry($f.Name);if(!$entry){throw 'Missing archive entry.'};$stream=$entry.Open();$sha=[Security.Cryptography.SHA256]::Create();try{$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose();$stream.Dispose()};if($hash -ne $f.Hash -or (Get-TransferHash $f.Path) -ne $f.Hash){throw 'Archive verification failed.'}}
        }finally{$z.Dispose()}
        Assert-TransferOffline;[IO.File]::Move($tmp,$Zip)
        return $Zip
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}
# Steam paths on ordinary Windows installations are case-insensitive. Preserve the first spelling.
function Select-UniqueSteamPath([string[]]$Paths) {
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($path in $Paths){
        if([string]::IsNullOrWhiteSpace($path)){continue}
        try{
            $full=[IO.Path]::GetFullPath($path.Replace('/','\'))
            $root=[IO.Path]::GetPathRoot($full)
            if($full.Length -gt $root.Length){$full=$full.TrimEnd([char[]]@('\','/'))}
        }catch{continue}
        if($seen.Add($full)){$full}
    }
}
function Find-ClientInstall {
    $roots=@()
    foreach($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam')){try{$v=Get-ItemProperty -LiteralPath $key -ErrorAction Stop;foreach($p in @($v.SteamPath,$v.InstallPath)){if($p){$roots+=([string]$p).Replace('/','\')}}}catch{}}
    if(${env:ProgramFiles(x86)}){$roots+=Join-Path ${env:ProgramFiles(x86)} 'Steam'}
    $libraries=@($roots)
    foreach($r in (Select-UniqueSteamPath $roots)){
        $vdf=Join-Path $r 'steamapps\libraryfolders.vdf'
        if(Test-Path -LiteralPath $vdf){try{foreach($line in (Get-Content -LiteralPath $vdf)){if($line -match '^\s*"path"\s+"([^"]+)"'){$libraries+=$Matches[1].Replace('\\','\').Replace('/','\')}}}catch{}}
    }
        $candidates=@()
    foreach($r in (Select-UniqueSteamPath $libraries)){
        $apps=Join-Path $r 'steamapps';$manifest=Join-Path $apps 'appmanifest_1149460.acf';$name='Icarus'
        if(Test-Path -LiteralPath $manifest){try{foreach($line in (Get-Content -LiteralPath $manifest)){if($line -match '^\s*"installdir"\s+"([^"\\/:]+)"'){$name=$Matches[1];break}}}catch{}}
        $candidate=Join-Path $apps ('common\'+$name)
        if(Test-Path -LiteralPath (Join-Path $candidate 'Icarus\Content\Paks') -PathType Container){$candidates+=$candidate}
    }
    Select-UniqueSteamPath $candidates
}
