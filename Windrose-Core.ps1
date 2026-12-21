# Experimental Windrose adapter — Windows PowerShell 5.1.
# Reuse the existing verified copying, absolute-path and offline-tree primitives.
if(!(Get-Command Assert-ValheimOrdinaryPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')}
function Get-WindroseLayout([string]$LocalAppData=$env:LOCALAPPDATA){
    $ctx=Get-DediDeckManageableContext 'windrose' $LocalAppData
    $i=$ctx.DefaultInstall
    [pscustomobject]@{
        LocalAppData=[IO.Path]::GetFullPath($LocalAppData);Root=$ctx.StorageRoot
        Install=$i;Steam=$ctx.DefaultSteam;Data=(Join-Path $i 'R5\Saved')
        Config=(Join-Path $i 'R5\ServerDescription.json');RootConfig=(Join-Path $i 'ServerDescription.json')
        Exe=(Join-Path $i 'WindroseServer.exe');Shipping=(Join-Path $i 'R5\Binaries\Win64\WindroseServer-Win64-Shipping.exe')
        Launcher=(Join-Path $i 'StartServerForeground.bat')
        Logs=(Join-Path $i 'R5\Saved\Logs');OperationLogs=(Join-Path $ctx.StorageRoot 'Logs');Backups=(Join-Path $ctx.StorageRoot 'Backups')
    }
}
function Assert-WindroseLayout($Layout,[string[]]$Protected=@()){
    $expected=Get-WindroseLayout $Layout.LocalAppData
    foreach($key in @('Root','Install','Steam','Data','Config','RootConfig','Exe','Shipping','Launcher','Logs','OperationLogs','Backups')){
        if([string]$Layout.$key -cne [string]$expected.$key){throw 'Windrose layout is not the fixed isolated game layout.'}
        [void](Assert-ValheimOrdinaryPath $Layout.$key)
    }
    $v=(Get-DediDeckGameContext 'valheim' $Layout.LocalAppData).StorageRoot
    foreach($p in @($Protected)+@($v)){
        if($p -and ((Test-ValheimPathWithin $Layout.Root $p) -or (Test-ValheimPathWithin $p $Layout.Root))){throw 'Windrose folders overlap the application or another game. No changes made.'}
    }
}
function Get-WindroseProcesses {
    @(Get-Process -Name 'WindroseServer','WindroseServer-Win64-Shipping' -ErrorAction SilentlyContinue)
}
function Assert-WindroseOffline {
    if(@(Get-WindroseProcesses).Count){throw 'Stop all Windrose dedicated server processes first.'}
    if(Get-Process -Name 'steamcmd' -ErrorAction SilentlyContinue){throw 'Wait for SteamCMD before continuing.'}
}
function Test-WindroseInstalled($Layout){
    (Test-Path -LiteralPath $Layout.Exe -PathType Leaf) -and (Test-Path -LiteralPath $Layout.Shipping -PathType Leaf) -and (Test-Path -LiteralPath $Layout.Launcher -PathType Leaf)
}
function Get-WindroseConfigPath($Layout){
    Assert-WindroseLayout $Layout
    $found=@(@($Layout.Config,$Layout.RootConfig)|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf})
    if($found.Count -gt 1){throw 'Two server description files exist. DediDeck will not guess which is authoritative.'}
    if($found.Count -eq 1){return $found[0]}
}
function Read-WindroseJson([string]$Path){
    [void](Assert-ValheimOrdinaryPath $Path)
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f.PSIsContainer -or $f.Length -gt 2MB){throw 'Configuration file is not an ordinary small JSON file.'}
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
}
function Read-WindroseConfig($Layout){
    $path=Get-WindroseConfigPath $Layout
    if(!$path){return}
    $doc=Read-WindroseJson $path
    if($doc.Version -ne 1 -or !$doc.ServerDescription_Persistent -or $doc.ServerDescription_Persistent -is [array]){throw 'Unrecognized Windrose configuration schema. No automatic edit.'}
    $s=$doc.ServerDescription_Persistent
    foreach($key in @('PersistentServerId','InviteCode','IsPasswordProtected','Password','ServerName','WorldIslandId','MaxPlayerCount','UserSelectedRegion','UseDirectConnection','DirectConnectionServerPort','CanLaunchMultipleServerInstances')){
        if(!$s.PSObject.Properties[$key]){throw "Required Windrose configuration field missing: $key"}
    }
    if([string]$s.PersistentServerId -notmatch '^[A-Fa-f0-9]{32}$' -or [string]$s.WorldIslandId -notmatch '^[A-Fa-f0-9]{32}$' -or [string]$s.InviteCode -cnotmatch '^[A-Za-z0-9]{6,64}$'){throw 'Unexpected Windrose server identity, world ID or invite code. No automatic edit.'}
    if($s.IsPasswordProtected -isnot [bool] -or $s.UseDirectConnection -isnot [bool] -or $s.CanLaunchMultipleServerInstances -isnot [bool]){throw 'Unexpected Windrose boolean settings. No automatic edit.'}
    [pscustomobject]@{Path=$path;Document=$doc;Settings=$s;Hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash}
}
function Get-WindroseWorlds($Layout){
    Assert-WindroseLayout $Layout
    $base=Join-Path $Layout.Data 'SaveProfiles\Default'
    # Read metadata only; never touch the running RocksDB database.
    foreach($store in @('RocksDB_v2_Backups','RocksDB','RocksDB_v2')){
        $root=Join-Path $base $store
        [void](Assert-ValheimOrdinaryPath $root)
        if(!(Test-Path -LiteralPath $root -PathType Container)){continue}
        foreach($version in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction Stop|Select-Object -First 100)){
            [void](Assert-ValheimOrdinaryPath $version.FullName)
            $dir=Join-Path $version.FullName 'Worlds';[void](Assert-ValheimOrdinaryPath $dir)
            if(!(Test-Path -LiteralPath $dir -PathType Container)){continue}
            foreach($world in @(Get-ChildItem -LiteralPath $dir -Directory -Force -ErrorAction Stop|Select-Object -First 1000)){
                [void](Assert-ValheimOrdinaryPath $world.FullName)
                if($world.Name -notmatch '^[A-Fa-f0-9]{32}$'){continue}
                foreach($meta in @((Join-Path $world.FullName 'WorldDescription.json'),(Join-Path $world.FullName '_Latest\WorldDescription.json'))){
                    [void](Assert-ValheimOrdinaryPath $meta)
                    if(!(Test-Path -LiteralPath $meta -PathType Leaf)){continue}
                    try{
                        $d=Read-WindroseJson $meta
                        $w=$d.WorldDescription
                        if($d.Version -eq 1 -and [string]$w.IslandId -ieq $world.Name){
                            [pscustomobject]@{Id=$world.Name;Name=[string]$w.WorldName;Preset=[string]$w.WorldPresetType;Store=$store;Version=$version.Name}
                            break
                        }
                    }catch{continue}
                }
            }
        }
    }
}
function ConvertTo-WindroseSettings($Settings){
    $name=([string]$Settings.Name).Trim();$pass=[string]$Settings.Password;$region=([string]$Settings.Region).Trim().ToUpperInvariant()
    if($name.Length -lt 1 -or $name.Length -gt 64 -or $name -match '[\x00-\x1f]'){throw 'Enter a server name (1–64 printable characters).'}
    if($pass.Length -gt 64 -or $pass -match '[\x00-\x1f]'){throw 'Password must be at most 64 printable characters. Empty means unprotected.'}
    $players=0;if(![int]::TryParse([string]$Settings.Players,[ref]$players) -or $players -lt 1 -or $players -gt 10){throw 'Choose 1–10 players in this preview.'}
    if($region -cnotin @('','EU','SEA','CIS')){throw 'Region must be blank (automatic), EU, SEA or CIS.'}
    $port=0;if(![int]::TryParse([string]$Settings.Port,[ref]$port) -or $port -lt 1024 -or $port -gt 65535){throw 'Choose a direct TCP/UDP port from 1024 to 65535.'}
    if($Settings.Direct -isnot [bool]){throw 'Invalid network mode.'}
    $id=[string]$Settings.WorldId;if($id -and $id -notmatch '^[A-Fa-f0-9]{32}$'){throw 'Invalid world ID.'}
    [pscustomobject]@{Name=$name;Password=$pass;Players=$players;Region=$region;Port=$port;Direct=$Settings.Direct;WorldId=$id}
}
function Save-WindroseConfig($Layout,$Settings,[string]$ExpectedHash){
    Assert-WindroseLayout $Layout;Assert-WindroseOffline
    $s=ConvertTo-WindroseSettings $Settings;$c=Read-WindroseConfig $Layout
    if(!$c){throw 'Start and stop Windrose once to generate its native configuration.'}
    if(!$ExpectedHash -or $c.Hash -cne $ExpectedHash){throw 'Configuration changed since it was loaded. Reload before saving.'}
    $n=$c.Settings
    if($s.WorldId -and $s.WorldId -ine $n.WorldIslandId){
        $worlds=@(Get-WindroseWorlds $Layout|Where-Object {$_.Id -ieq $s.WorldId})
        if(!$worlds.Count){throw 'Selected world metadata is no longer available.'}
        if(@($worlds.Version|Select-Object -Unique).Count -gt 1){throw 'This world exists in multiple game versions; selection needs manual review.'}
        $n.WorldIslandId=$worlds[0].Id
    }
    # Preserve all unknown fields and the native persistent ID/invite code; never edit WorldDescription.
    $n.ServerName=$s.Name;$n.Password=$s.Password;$n.IsPasswordProtected=($s.Password.Length -gt 0)
    $n.MaxPlayerCount=$s.Players;$n.UserSelectedRegion=$s.Region;$n.UseDirectConnection=$s.Direct;$n.DirectConnectionServerPort=$s.Port
    $n.CanLaunchMultipleServerInstances=$false
    $temp=$c.Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    # Keep the original JSON as a verified private recovery copy before modifying it.
    [void][IO.Directory]::CreateDirectory($Layout.Backups)
    $copy=Join-Path $Layout.Backups ('ConfigBefore_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N')+'.json')
    [void](Assert-ValheimOrdinaryPath $copy)
    $copyHash=Copy-Verified $c.Path $copy
    if($copyHash -ne $ExpectedHash){throw 'Configuration changed during recovery copy; edit refused.'}
    try{
        [void](Assert-ValheimOrdinaryPath $temp)
        $json=ConvertTo-Json -InputObject $c.Document -Depth 100
        [IO.File]::WriteAllText($temp,$json,(New-Object Text.UTF8Encoding($false)))
        Assert-WindroseOffline;Assert-WindroseLayout $Layout
        if((Get-FileHash -LiteralPath $c.Path -Algorithm SHA256).Hash -ne $ExpectedHash){throw 'Configuration changed before commit.'}
        [IO.File]::Replace($temp,$c.Path,[NullString]::Value)
    }finally{if(Test-Path -LiteralPath $temp){[IO.File]::Delete($temp)}}
    Read-WindroseConfig $Layout
}
# A fresh server has no native save/config paths. An existing directory, even empty,
# takes the normal verified backup path; malformed or linked paths still fail closed.
function Test-WindroseHasBackupData($Layout){
    Assert-WindroseLayout $Layout
    foreach($path in @($Layout.Data,$Layout.Config,$Layout.RootConfig)){
        if(Test-Path -LiteralPath $path){return $true}
    }
    return $false
}
function Get-WindroseBackupFiles($Layout){
    Assert-WindroseLayout $Layout
    foreach($file in @(Get-ValheimFileTree $Layout.Data)){
        [pscustomobject]@{Path=$file.Path;Rel=('R5\Saved\'+$file.Rel);Length=$file.Length;Ticks=$file.Ticks}
    }
    # Preserve both possible configs if present; editing refuses ambiguity.
    foreach($path in @($Layout.Config,$Layout.RootConfig)){
        if(Test-Path -LiteralPath $path -PathType Leaf){
            $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
            [pscustomobject]@{Path=$f.FullName;Rel=$f.FullName.Substring($Layout.Install.Length+1);Length=$f.Length;Ticks=$f.LastWriteTimeUtc.Ticks}
        }
    }
}
function New-WindroseBackup($Layout){
    Assert-WindroseLayout $Layout;Assert-WindroseOffline
    $files=@(Get-WindroseBackupFiles $Layout|Sort-Object Rel)
    if(!$files.Count){return $null}
    [void][IO.Directory]::CreateDirectory($Layout.Backups)
    $target=Join-Path $Layout.Backups ('Windrose_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $stage=$target+'.partial';[void](Assert-ValheimOrdinaryPath $stage);[void][IO.Directory]::CreateDirectory($stage)
    $manifest=New-Object 'System.Collections.Generic.List[object]'
    try{
        foreach($f in $files){
            Assert-WindroseOffline;[void](Assert-ValheimOrdinaryPath $f.Path)
            $out=Join-Path $stage $f.Rel;[void](Assert-ValheimOrdinaryPath $out)
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $out))
            $hash=Copy-Verified $f.Path $out
            $manifest.Add([pscustomobject]@{File=$f.Rel;SHA256=$hash;Bytes=$f.Length})
        }
        $after=@(Get-WindroseBackupFiles $Layout|Sort-Object Rel)
        if($after.Count -ne $files.Count){throw 'Saved data tree changed during backup.'}
        for($i=0;$i -lt $after.Count;$i++){
            if($after[$i].Rel -cne $files[$i].Rel -or $after[$i].Length -ne $files[$i].Length -or $after[$i].Ticks -ne $files[$i].Ticks -or (Get-FileHash -LiteralPath $after[$i].Path -Algorithm SHA256).Hash -ne $manifest[$i].SHA256){throw 'World data changed during backup.'}
        }
        $doc=@{Schema=1;Game='windrose';Files=$manifest.ToArray()}
        [IO.File]::WriteAllText((Join-Path $stage '_manifest.json'),(ConvertTo-Json -InputObject $doc -Depth 5),(New-Object Text.UTF8Encoding($false)))
        Assert-WindroseOffline;Assert-WindroseLayout $Layout
        [IO.Directory]::Move($stage,$target)
        return $target
    }catch{throw "Windrose backup incomplete (.partial retained). $($_.Exception.Message)"}
}
function Get-WindroseOwnProcesses($Layout){
    # Exact executable paths only, never adopt or signal a foreign process.
    foreach($p in @(Get-WindroseProcesses)){
        try{if($p.Path -ieq $Layout.Exe -or $p.Path -ieq $Layout.Shipping){$p}}catch{}
    }
}
function Get-WindroseLogTail($Layout,[datetime]$StartedUtc){
    [void](Assert-ValheimOrdinaryPath $Layout.Logs)
    if(!(Test-Path -LiteralPath $Layout.Logs -PathType Container)){return ''}
    $f=@(Get-ChildItem -LiteralPath $Layout.Logs -File -Filter '*.log' -ErrorAction Stop|Where-Object {$_.LastWriteTimeUtc -ge $StartedUtc -and $_.CreationTimeUtc -ge $StartedUtc.AddSeconds(-2)}|Sort-Object LastWriteTimeUtc -Descending|Select-Object -First 1)
    if(!$f.Count){return ''}
    Read-ValheimLogTail $f[0].FullName 65536
}
function Test-WindroseInviteEvidence([string]$Log,[string]$Invite){
    if($Invite -cnotmatch '^[A-Za-z0-9]{6,64}$'){return $false}
    # A fresh log line explicitly reporting the code is a startup milestone only.
    return ($Log -cmatch ('(?im:\binvite\s*code\s*[:=]\s*)'+[regex]::Escape($Invite)+'(?![A-Za-z0-9])'))
}
function Get-WindrosePortConflict([int]$Port){
    $props=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties()
    @(@($props.GetActiveTcpListeners())+@($props.GetActiveUdpListeners())|Where-Object {$_.Port -eq $Port})
}
