# Local ICARUS archive staging only. No API, HTTP, authentication or credential handling.
function Assert-LocalModGame([string]$Game){
    if($Game -cne 'icarus'){throw 'Only local ICARUS PAK import is supported.'}
}
function Assert-LocalModFilename([string]$Name){
    if($Name -and [IO.Path]::GetFileNameWithoutExtension($Name).TrimEnd([char[]]@(' ','.')) -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){throw 'Unsupported or unsafe package filename.'}
    if(!$Name -or $Name.Length -gt 180 -or $Name -notmatch '^[^\\/:*?"<>|\x00-\x1f]+\.(pak|zip|rar|7z)$' -or $Name -match '^[ .]|[ .]$|^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)'){throw 'Unsupported or unsafe package filename. Use the browser and local import for this file.'}
}
function Get-LocalModStageRoot([string]$Root){
    $p=Get-SafeTransferPath $Root
    if(!(Test-Path -LiteralPath $p)){[void][IO.Directory]::CreateDirectory($p)}
    return (Get-SafeTransferPath $p)
}
function Expand-LocalModPakZip([string]$Zip,[string]$Target,$State){
    Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($Zip)
    try{
        $seen=@{};$plans=@();$total=0L
        if($archive.Entries.Count -gt 1024){throw 'Archive entry limit exceeded.'}
        foreach($entry in $archive.Entries){
            $path=$entry.FullName.Replace('\','/')
            if(!$path -or $path -match '(^/|:|(^|/)\.\.?(/|$)|[\x00-\x1f])' -or (($entry.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000 -or ($entry.ExternalAttributes -band 0x400)){throw 'Unsafe ZIP entry.'}
            if($path.EndsWith('/')){continue}
            $name=($path.Split('/') | Select-Object -Last 1)
            if([IO.Path]::GetExtension($name) -in @('.utoc','.ucas')){throw 'IoStore packages require manual installation; this build stages .pak only.'}
            if([IO.Path]::GetExtension($name) -ne '.pak'){continue}
            Assert-LocalModFilename $name;Assert-TransferName $name 'Mods'
            if($seen.ContainsKey($name)){throw 'Duplicate package filename in archive.'}
            $seen[$name]=$true;$total+=$entry.Length
            if($entry.Length -le 0 -or $total -gt 1GB -or $plans.Count -ge 64){throw 'Archive expansion limit exceeded.'}
            $plans+= [pscustomobject]@{Entry=$entry;Name=$name}
        }
        foreach($plan in $plans){
            if($State.Cancel){throw 'Import cancelled.'}
            $dst=Join-Path $Target $plan.Name
            $src=$plan.Entry.Open();$out=$null
            try{
                $out=[IO.File]::Open($dst,[IO.FileMode]::CreateNew)
                $buffer=New-Object byte[] 65536;$copied=0L
                while(($n=$src.Read($buffer,0,$buffer.Length)) -gt 0){
                    if($State.Cancel){throw 'Import cancelled.'}
                    $copied+=$n;if($copied -gt $plan.Entry.Length){throw 'Archive length mismatch.'};$out.Write($buffer,0,$n)
                }
                if($copied -ne $plan.Entry.Length){throw 'Archive length mismatch.'}
            }finally{if($out){$out.Dispose()};$src.Dispose()}
        }
        return $plans.Count
    }finally{$archive.Dispose()}
}
function Get-LocalStagedPackages([string]$Root,[string]$Game='icarus'){
    if(!(Test-Path -LiteralPath $Root)){return}
    $Root=Get-SafeTransferPath $Root
    foreach($folder in @(Get-ChildItem -LiteralPath $Root -Directory -ErrorAction Stop|Where-Object {$_.Name -match ('^'+[regex]::Escape($Game)+'_\d+_\d+_[a-f0-9]{12}$')}|Sort-Object LastWriteTime -Descending|Select-Object -First 100)){
        if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
        try{
            $receipt=Get-SafeTransferPath (Join-Path $folder.FullName 'receipt.json')
            if(!(Test-Path -LiteralPath $receipt -PathType Leaf) -or (Get-Item -LiteralPath $receipt).Length -gt 1MB){continue}
            $r=Get-Content -LiteralPath $receipt -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
            if($r.Game -cne $Game){continue}
            foreach($p in @($r.Packages)){if(!$p){continue};Assert-TransferName $p.Name 'Mods'
                $path=Get-SafeTransferPath (Join-Path (Join-Path $folder.FullName 'packages') $p.Name)
                if($p.SHA256 -match '^[a-fA-F0-9]{64}$' -and (Test-Path -LiteralPath $path -PathType Leaf) -and (Get-TransferHash $path) -eq $p.SHA256){
                    [pscustomobject]@{Name=$p.Name;Path=$path;Hash=$p.SHA256;ModId=$r.ModId;FileId=$r.FileId;Label=$(if($r.Origin -eq 'Manual'){"$($p.Name)  |  Local archive (unlinked)"}else{"$($p.Name)  |  Mod $($r.ModId) / File $($r.FileId)"})}
                }
            }
        }catch{continue}
    }
}
function Import-LocalModArchive([string]$Source,[string]$Root,[string]$Game,$State){
    Assert-LocalModGame $Game
    $source=Get-SafeTransferPath $Source
    $name=[IO.Path]::GetFileName($source)
    Assert-LocalModFilename $name
    if([IO.Path]::GetExtension($name) -notin @('.pak','.zip')){throw 'Unsupported or unsafe package filename. Extract RAR/7z manually.'}
    $size=(Get-Item -LiteralPath $source -ErrorAction Stop).Length
    if($size -le 0 -or $size -gt 512MB){throw 'Archive is empty or exceeds the 512 MiB staging limit.'}
    $base=Get-LocalModStageRoot $Root
    $folder=Join-Path $base ($Game+'_0_0_'+[guid]::NewGuid().ToString('N').Substring(0,12));$partial=$folder+'.partial'
    [void][IO.Directory]::CreateDirectory($partial)
    try{
        $target=Join-Path $partial $name
        $State.Total=$size;$State.Bytes=0L;$State.Message='Copying local archive'
        $inputStream=[IO.File]::Open($source,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read);$out=$null
        try{
            $out=[IO.File]::Open($target,[IO.FileMode]::CreateNew)
            $buf=New-Object byte[] 65536
            while(($n=$inputStream.Read($buf,0,$buf.Length)) -gt 0){
                if($State.Cancel){throw 'Import cancelled.'};if($State.Bytes+$n -gt $size){throw 'Archive changed during copy.'};$out.Write($buf,0,$n);$State.Bytes+=$n
            }
        }finally{if($out){$out.Dispose()};$inputStream.Dispose()}
        if($State.Bytes -ne $size -or (Get-TransferHash $source) -ne (Get-TransferHash $target)){throw 'Archive copy failed verification.'}
        $State.Total=0;$State.Message='Checking staged package'
        $pakFolder=Join-Path $partial 'packages';[void][IO.Directory]::CreateDirectory($pakFolder)
        if([IO.Path]::GetExtension($name) -eq '.zip'){$count=Expand-LocalModPakZip $target $pakFolder $State}
        else{Assert-TransferName $name 'Mods';[IO.File]::Copy($target,(Join-Path $pakFolder $name),$false);$count=1}
        if($State.Cancel){throw 'Import cancelled.'}
        if(!$count){throw 'Archive contains no supported .pak files.'}
        $files=@(Get-ChildItem -LiteralPath $pakFolder -File|ForEach-Object {[pscustomobject]@{Name=$_.Name;SHA256=(Get-TransferHash $_.FullName)}})
        [pscustomobject]@{Game=$Game;ModId=0;FileId=0;Origin='Manual';Archive=$name;SHA256=(Get-TransferHash $target);Packages=$files;DownloadedUtc=[datetime]::UtcNow.ToString('o')}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $partial 'receipt.json') -Encoding UTF8
        [IO.Directory]::Move($partial,$folder)
        return [pscustomobject]@{Folder=$folder;Count=$count;Note='Local file staged and fingerprinted; source identity is not verified.'}
    }finally{if(Test-Path -LiteralPath $partial){Remove-Item -LiteralPath $partial -Recurse -Force -ErrorAction SilentlyContinue}}
}
