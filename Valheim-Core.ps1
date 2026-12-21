# Valheim's first adapter. Pure context/config/backup helpers; no ICARUS settings writes.
# Windows PowerShell 5.1. Load Core.ps1 and GameCatalog-Core.ps1 first.
function Get-ValheimLayout([string]$LocalAppData=$env:LOCALAPPDATA){
    $ctx=Get-DediDeckManageableContext -Id 'valheim' -LocalAppData $LocalAppData
    [pscustomobject]@{LocalAppData=[IO.Path]::GetFullPath($LocalAppData);Root=$ctx.StorageRoot;Profile=$ctx.ProfilePath
        Install=$ctx.DefaultInstall;Data=$ctx.DefaultData;Steam=$ctx.DefaultSteam
        Exe=(Join-Path $ctx.DefaultInstall 'valheim_server.exe');Logs=(Join-Path $ctx.StorageRoot 'Logs');Backups=(Join-Path $ctx.StorageRoot 'Backups')}
}
function Assert-ValheimOrdinaryPath([string]$Path){
    if(!$Path -or $Path -notmatch '^[A-Za-z]:\\' -or $Path.Substring(2) -match '[:*?"<>|\x00-\x1f]' -or $Path -match '(?:^|\\)\.{1,2}(?:\\|$)' -or $Path -match '[ .](?:\\|$)'){throw 'Valheim requires ordinary absolute local Windows drive paths.'}
    $full=[IO.Path]::GetFullPath($Path)
    $p=$full
    while($p){
        if(Test-Path -LiteralPath $p){
            $item=Get-Item -LiteralPath $p -Force -ErrorAction Stop
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Linked Valheim path refused: $p"}
        }
        $next=[IO.Path]::GetDirectoryName($p);if(!$next -or $next -eq $p){break};$p=$next
    }
    return $full
}
function Test-ValheimPathWithin([string]$Path,[string]$Root){
    $p=[IO.Path]::GetFullPath($Path).TrimEnd('\');$r=[IO.Path]::GetFullPath($Root).TrimEnd('\')
    return ($p.Equals($r,[StringComparison]::OrdinalIgnoreCase) -or $p.StartsWith($r+'\',[StringComparison]::OrdinalIgnoreCase))
}
function Assert-ValheimLayout($Layout,[string[]]$Protected=@()){
    $expected=Get-ValheimLayout $Layout.LocalAppData
    foreach($key in @('Root','Profile','Install','Data','Steam','Exe','Logs','Backups')){
        if([string]$Layout.$key -cne [string]$expected.$key){throw 'Valheim layout was changed. Fixed game-specific folders are required in this preview.'}
        [void](Assert-ValheimOrdinaryPath $Layout.$key)
    }
    foreach($p in $Protected){
        if(!$p){continue}
        if((Test-ValheimPathWithin $Layout.Root $p) -or (Test-ValheimPathWithin $p $Layout.Root)){throw 'Valheim folders overlap existing ICARUS or application paths. No changes made.'}
    }
}
function Get-ValheimProcesses {@(Get-Process -Name 'valheim_server' -ErrorAction SilentlyContinue)}
function Assert-ValheimOffline {
    if(@(Get-ValheimProcesses).Count){throw 'Stop all Valheim dedicated-server processes first.'}
    if(Get-Process -Name steamcmd -ErrorAction SilentlyContinue){throw 'Wait for SteamCMD to finish first.'}
}
function New-ValheimSettings {
    [pscustomobject]@{Name='My Valheim server';World='Dedicated';Port=2456;Password=(New-Password);Public=$false;Crossplay=$false}
}
function ConvertTo-ValheimSettings($Settings){
    if(!$Settings){throw 'Missing Valheim settings.'}
    $name=([string]$Settings.Name).Trim();$world=([string]$Settings.World).Trim();$pass=[string]$Settings.Password
    if($name -notmatch '^[\p{L}\p{N} _.,!()\-]{1,64}$' -or $name.StartsWith('-')){throw 'Server name: 1-64 letters, numbers, spaces or simple punctuation.'}
    if($world -notmatch '^[\p{L}\p{N}][\p{L}\p{N} _\-]{0,47}$' -or $world -match '[ .]$' -or $world -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){throw 'World name: 1-48 letters, numbers, spaces, underscores or hyphens; no reserved filename.'}
    if($pass -notmatch '^[A-Za-z0-9_\-]{5,64}$' -or $pass.StartsWith('-')){throw 'Password: 5-64 letters, numbers, underscores or hyphens.'}
    if($name.IndexOf($pass,[StringComparison]::OrdinalIgnoreCase) -ge 0 -or $world.IndexOf($pass,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw 'Use a password that is not part of the server or world name.'}
    $port=0;if(![int]::TryParse([string]$Settings.Port,[ref]$port) -or $port -lt 1024 -or $port -gt 65534){throw 'Choose a base UDP port from 1024 to 65534 (Valheim also uses base+1).'}
    if($Settings.Public -isnot [bool] -or $Settings.Crossplay -isnot [bool]){throw 'Invalid visibility or crossplay setting.'}
    [pscustomobject]@{Name=$name;World=$world;Port=$port;Password=$pass;Public=$Settings.Public;Crossplay=$Settings.Crossplay}
}
function Read-ValheimProfile($Layout){
    Assert-ValheimLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Profile)){return (New-ValheimSettings)}
    $raw=Get-Content -LiteralPath $Layout.Profile -Raw -Encoding UTF8|ConvertFrom-Json
    if($raw.Schema -ne 1 -or $raw.Game -cne 'valheim' -or !$raw.PasswordProtected){throw 'Invalid Valheim profile. Keep a copy of it for recovery; DediDeck will not overwrite it automatically.'}
    try{
        $secure=ConvertTo-SecureString ([string]$raw.PasswordProtected) -ErrorAction Stop
        $bstr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try{$password=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)}finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)}
    }catch{throw 'Cannot read the encrypted Valheim password under this Windows account. The profile has not been changed.'}
    ConvertTo-ValheimSettings ([pscustomobject]@{Name=$raw.Name;World=$raw.World;Port=$raw.Port;Password=$password;Public=$raw.Public;Crossplay=$raw.Crossplay})
}
function Save-ValheimProfile($Layout,$Settings){
    Assert-ValheimLayout $Layout;Assert-ValheimOffline
    $s=ConvertTo-ValheimSettings $Settings
    [void][IO.Directory]::CreateDirectory($Layout.Root)
    $encrypted=ConvertFrom-SecureString (ConvertTo-SecureString $s.Password -AsPlainText -Force)
    $json=ConvertTo-Json -InputObject @{Schema=1;Game='valheim';Name=$s.Name;World=$s.World;Port=$s.Port;Public=$s.Public;Crossplay=$s.Crossplay;PasswordProtected=$encrypted}
    $temp=$Layout.Profile+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllText($temp,$json,(New-Object Text.UTF8Encoding($false)))
        Assert-ValheimOffline;Assert-ValheimLayout $Layout
        if(Test-Path -LiteralPath $Layout.Profile){[IO.File]::Replace($temp,$Layout.Profile,[NullString]::Value)}else{[IO.File]::Move($temp,$Layout.Profile)}
    }finally{if(Test-Path -LiteralPath $temp){[IO.File]::Delete($temp)}}
    return $s
}
function Get-ValheimArguments($Layout,$Settings,[string]$LogPath){
    $s=ConvertTo-ValheimSettings $Settings
    Assert-ValheimLayout $Layout
    $log=Assert-ValheimOrdinaryPath $LogPath
    if(!(Test-ValheimPathWithin $log $Layout.Logs) -or $log -eq $Layout.Logs -or [IO.Path]::GetExtension($log) -ne '.log'){throw 'Valheim session log must be inside its Logs folder.'}
    $argsList=@('-nographics','-batchmode','-name',$s.Name,'-port',[string]$s.Port,'-world',$s.World,'-password',$s.Password,'-savedir',$Layout.Data,'-public',$(if($s.Public){'1'}else{'0'}),'-logFile',$log)
    if($s.Crossplay){$argsList+='-crossplay'}
    return $argsList
}
function Get-ValheimFileTree([string]$Root){
    $rootPath=Assert-ValheimOrdinaryPath $Root
    if(!(Test-Path -LiteralPath $rootPath)){return}
    if(!(Test-Path -LiteralPath $rootPath -PathType Container)){throw 'Expected a Valheim directory.'}
    $stack=New-Object 'System.Collections.Generic.Stack[string]';$stack.Push($rootPath);$count=0
    while($stack.Count){
        $folder=$stack.Pop();[void](Assert-ValheimOrdinaryPath $folder)
        foreach($entry in Get-ChildItem -LiteralPath $folder -Force -ErrorAction Stop){
            $count++;if($count -gt 150000){throw 'Valheim tree exceeds the safety scan limit.'}
            if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked Valheim files or folders are not supported.'}
            if($entry.PSIsContainer){$stack.Push($entry.FullName)}else{
                [pscustomobject]@{Path=$entry.FullName;Rel=$entry.FullName.Substring($rootPath.TrimEnd('\').Length).TrimStart('\');Length=$entry.Length;Ticks=$entry.LastWriteTimeUtc.Ticks}
            }
        }
    }
}
function New-ValheimBackup($Layout){
    Assert-ValheimLayout $Layout;Assert-ValheimOffline
    $files=@(Get-ValheimFileTree $Layout.Data|Sort-Object Rel)
    if(!$files.Count){return $null}
    [void][IO.Directory]::CreateDirectory($Layout.Backups)
    $target=Join-Path $Layout.Backups ('Valheim_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $stage=$target+'.partial'
    [void](Assert-ValheimOrdinaryPath $stage)
    [void][IO.Directory]::CreateDirectory($stage)
    $manifest=New-Object 'System.Collections.Generic.List[object]'
    try{
        foreach($f in $files){
            Assert-ValheimOffline
            [void](Assert-ValheimOrdinaryPath $f.Path)
            $dest=Join-Path $stage ('Data\'+$f.Rel)
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
            $hash=Copy-Verified $f.Path $dest
            $manifest.Add([pscustomobject]@{File=('Data\'+$f.Rel);SHA256=$hash;Bytes=$f.Length})
        }
        $after=@(Get-ValheimFileTree $Layout.Data|Sort-Object Rel)
        if($after.Count -ne $files.Count){throw 'World tree changed during backup.'}
        for($i=0;$i -lt $after.Count;$i++){
            if($after[$i].Rel -cne $files[$i].Rel -or $after[$i].Length -ne $files[$i].Length -or $after[$i].Ticks -ne $files[$i].Ticks -or (Get-FileHash -LiteralPath $after[$i].Path -Algorithm SHA256).Hash -ne $manifest[$i].SHA256){throw 'World data changed during backup.'}
        }
        $doc=@{Schema=1;Game='valheim';Files=$manifest.ToArray()}
        [IO.File]::WriteAllText((Join-Path $stage '_manifest.json'),(ConvertTo-Json -InputObject $doc -Depth 5),(New-Object Text.UTF8Encoding($false)))
        Assert-ValheimOffline;Assert-ValheimLayout $Layout
        [IO.Directory]::Move($stage,$target)
        return $target
    }catch{throw "Valheim backup incomplete; retained as .partial. $($_.Exception.Message)"}
}
function Get-ValheimWorldPairs($Layout){
    Assert-ValheimLayout $Layout
    $dir=Join-Path $Layout.Data 'worlds_local'
    [void](Assert-ValheimOrdinaryPath $dir)
    if(!(Test-Path -LiteralPath $dir -PathType Container)){return}
    foreach($f in Get-ChildItem -LiteralPath $dir -File -Filter '*.fwl' -ErrorAction Stop){
        if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
        $db=Join-Path $dir ($f.BaseName+'.db')
        [void](Assert-ValheimOrdinaryPath $db)
        if(Test-Path -LiteralPath $db -PathType Leaf){$f.BaseName}
    }
}
function Import-ValheimWorldPair($Layout,[string]$Fwl){
    Assert-ValheimLayout $Layout;Assert-ValheimOffline
    if(Get-Process -Name 'valheim' -ErrorAction SilentlyContinue){throw 'Close the Valheim game before importing a local world.'}
    $fwlPath=Assert-ValheimOrdinaryPath $Fwl
    if([IO.Path]::GetExtension($fwlPath) -ne '.fwl' -or !(Test-Path -LiteralPath $fwlPath -PathType Leaf)){throw 'Choose an existing .fwl world metadata file.'}
    $world=[IO.Path]::GetFileNameWithoutExtension($fwlPath)
    $test=New-ValheimSettings;$test.World=$world;[void](ConvertTo-ValheimSettings $test)
    $dbPath=Assert-ValheimOrdinaryPath ([IO.Path]::ChangeExtension($fwlPath,'.db'))
    if(!(Test-Path -LiteralPath $dbPath -PathType Leaf)){throw 'The matching .db world file is missing. Export or copy both from Valheim first.'}
    $dest=Join-Path $Layout.Data 'worlds_local'
    [void](Assert-ValheimOrdinaryPath $dest)
    $tf=Join-Path $dest ($world+'.fwl');$td=Join-Path $dest ($world+'.db')
    [void](Assert-ValheimOrdinaryPath $tf);[void](Assert-ValheimOrdinaryPath $td)
    if((Test-Path -LiteralPath $tf) -or (Test-Path -LiteralPath $td)){throw 'A world with that name already exists. No overwrite is allowed in this preview.'}
    [void][IO.Directory]::CreateDirectory($dest)
    # Stage a complete verified pair outside the actual server world directory.
    $stage=Join-Path $Layout.Root ('Import_'+[guid]::NewGuid().ToString('N')+'.partial')
    [void](Assert-ValheimOrdinaryPath $stage)
    [void][IO.Directory]::CreateDirectory($stage)
    $sf=Join-Path $stage ($world+'.fwl');$sd=Join-Path $stage ($world+'.db')
    $moved=$false
    try{
        [void](Copy-Verified $fwlPath $sf);[void](Copy-Verified $dbPath $sd)
        Assert-ValheimOffline
        if(Get-Process -Name valheim -ErrorAction SilentlyContinue){throw 'Valheim started during import.'}
        if((Get-FileHash -LiteralPath $sf).Hash -ne (Get-FileHash -LiteralPath $fwlPath).Hash -or (Get-FileHash -LiteralPath $sd).Hash -ne (Get-FileHash -LiteralPath $dbPath).Hash){throw 'Source world changed while copying.'}
        Assert-ValheimLayout $Layout
        [void](Assert-ValheimOrdinaryPath $tf);[void](Assert-ValheimOrdinaryPath $td)
        [IO.File]::Move($sd,$td);$moved=$true
        [IO.File]::Move($sf,$tf)
        try{[IO.Directory]::Delete($stage,$false)}catch{} # Both files are committed; empty staging cleanup is best effort.
        return $world
    }catch{
        if($moved -and !(Test-Path -LiteralPath $sd) -and (Test-Path -LiteralPath $td)){
            try{[IO.File]::Move($td,$sd)}catch{}
        }
        throw "Import not confirmed. Review the staging folder $stage and server worlds. $($_.Exception.Message)"
    }
}
function Get-ValheimPortConflict([int]$Port){
    $used=@([Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveUdpListeners()|ForEach-Object Port)
    @(@($Port,($Port+1))|Where-Object {$_ -in $used})
}
function Test-ValheimReadyLog([string]$Text){
    return ($Text -match '(?im)\bGame server connected\b')
}
function Get-ValheimJoinCode([string]$Log){
    # Match observed native session messages, not a six-digit player name/chat message.
    $pattern='(?im)^\s*(?:[0-9][0-9/.:, T-]*:\s*)?Session\s+"[^"\r\n]+"\s+(?:with|registered with)\s+join code\s+([0-9]{6})(?=\s+and IP\b|\s*$)'
    $matchesFound=[regex]::Matches($Log,$pattern)
    if($matchesFound.Count){return $matchesFound[$matchesFound.Count-1].Groups[1].Value}
    return ''
}
function Read-ValheimLogTail([string]$Path,[int]$MaxBytes=65536){
    if(!(Test-Path -LiteralPath $Path -PathType Leaf)){return ''}
    [void](Assert-ValheimOrdinaryPath $Path)
    $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
    try{
        $len=[int][Math]::Min($MaxBytes,$stream.Length)
        if($len -le 0){return ''}
        [void]$stream.Seek(-$len,[IO.SeekOrigin]::End)
        $buf=New-Object byte[] $len;$read=$stream.Read($buf,0,$len)
        return [Text.Encoding]::UTF8.GetString($buf,0,$read)
    }finally{$stream.Dispose()}
}
