# Native Windows Bedrock adapter. Fixed versioned release roots; no Java/Steam dependency.
function Get-BedrockLayout([string]$LocalAppData=$env:LOCALAPPDATA){
    $c=Get-DediDeckManageableContext 'minecraft-bedrock' $LocalAppData
    [pscustomobject]@{LocalAppData=[IO.Path]::GetFullPath($LocalAppData);Root=$c.StorageRoot;Install=$c.DefaultInstall;Profile=$c.ProfilePath;Metadata=(Join-Path $c.StorageRoot 'installed.json');Backups=(Join-Path $c.StorageRoot 'Backups');Logs=(Join-Path $c.StorageRoot 'Logs')}
}
function Assert-BedrockLayout($Layout,[string[]]$Protected=@()){
    $expected=Get-BedrockLayout $Layout.LocalAppData
    foreach($key in @('Root','Install','Profile','Metadata','Backups','Logs')){
        if([string]$Layout.$key -cne [string]$expected.$key){throw 'Bedrock layout changed; fixed isolated storage is required.'}
        [void](Assert-ValheimOrdinaryPath $Layout.$key)
    }
    foreach($path in $Protected){if($path){[void](Assert-ValheimOrdinaryPath $path);if(Test-DediDeckPathOverlap $Layout.Root $path){throw 'Bedrock storage overlaps another application or game.'}}}
    foreach($id in @('icarus','valheim','windrose','minecraft-java')){
        if(Test-DediDeckPathOverlap $Layout.Root (Get-DediDeckGameContext $id $Layout.LocalAppData).StorageRoot){throw 'Bedrock storage overlaps another game.'}
    }
}
function Assert-BedrockOffline($Layout){
    Assert-BedrockLayout $Layout
    # Do not adopt or stop external BDS processes. Block same-title offline mutation while any BDS runs.
    if(@(Get-Process -Name bedrock_server -ErrorAction SilentlyContinue).Count){throw 'A Bedrock server is running. Stop it in its own console first.'}
}
function New-BedrockSettings {
    [pscustomobject]@{Name='My Bedrock server';World='Bedrock World';Port=19132;PortV6=19133;Players=8;GameMode='survival';Difficulty='normal';ViewDistance=12;LAN=$true;AllowList=$false;Gamertags=@()}
}
function ConvertTo-BedrockSettings($InputSettings){
    $s=New-BedrockSettings
    $s.Name=[string]$InputSettings.Name;$s.World=[string]$InputSettings.World
    if([string]::IsNullOrWhiteSpace($s.Name) -or $s.Name.Length -gt 80 -or $s.Name -match '[;\x00-\x1f\x7f]'){throw 'Enter a server name (1-80 characters, no semicolon or line break).'}
    if($s.World -notmatch '^[A-Za-z0-9][A-Za-z0-9 _-]{0,47}$' -or $s.World.EndsWith(' ') -or $s.World -match '^(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){throw 'Use a simple world folder name, up to 48 letters, numbers, spaces, dash or underscore.'}
    foreach($f in @('Port','PortV6','Players','ViewDistance')){
        $n=0;if(![int]::TryParse([string]$InputSettings.$f,[ref]$n)){throw ($f+' must be a whole number.')};$s.$f=$n
    }
    if($s.Port -lt 1024 -or $s.Port -gt 65535 -or $s.PortV6 -lt 1024 -or $s.PortV6 -gt 65535 -or $s.Port -eq $s.PortV6){throw 'Choose different IPv4 and IPv6 ports in 1024-65535.'}
    if($s.Players -lt 1 -or $s.Players -gt 100 -or $s.ViewDistance -lt 5 -or $s.ViewDistance -gt 32){throw 'Player limit is 1-100; view distance is 5-32 chunks.'}
    $s.GameMode=[string]$InputSettings.GameMode;$s.Difficulty=[string]$InputSettings.Difficulty
    if($s.GameMode -cnotin @('survival','creative','adventure') -or $s.Difficulty -cnotin @('peaceful','easy','normal','hard')){throw 'Choose a supported game mode and difficulty.'}
    if($InputSettings.LAN -isnot [bool] -or $InputSettings.AllowList -isnot [bool]){throw 'Invalid LAN or allowlist setting.'}
    $s.LAN=$InputSettings.LAN;$s.AllowList=$InputSettings.AllowList
    $names=New-Object 'System.Collections.Generic.List[string]'
    foreach($value in @($InputSettings.Gamertags)){
        if($null -eq $value){continue};$name=([string]$value).Trim()
        if(!$name){continue}
        if($name.Length -gt 32 -or $name -match '[\x00-\x1f\x7f]' -or $name -match '[;"]'){throw 'Enter one valid Xbox Gamertag per line.'}
        if($name -notin $names){$names.Add($name)}
    }
    if($names.Count -gt 100){throw 'At most 100 allowlist entries are supported.'}
    if($s.AllowList -and !$names.Count){throw 'Enter at least one Gamertag when the allowlist is enabled.'}
    $s.Gamertags=$names.ToArray()
    return $s
}
function Get-BedrockReservedPorts($Settings){
    $s=ConvertTo-BedrockSettings $Settings
    $ports=@($s.Port,$s.PortV6)
    if($s.LAN){$ports+=@(19132,19133)}
    $ports|Select-Object -Unique
}
function Read-BedrockProfile($Layout){
    Assert-BedrockLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Profile -PathType Leaf)){return (New-BedrockSettings)}
    ConvertTo-BedrockSettings (Get-Content -LiteralPath $Layout.Profile -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop)
}
function Save-BedrockProfile($Layout,$Settings){
    Assert-BedrockOffline $Layout;$s=ConvertTo-BedrockSettings $Settings
    Write-MinecraftAtomic $Layout.Profile (ConvertTo-Json -InputObject $s -Depth 5)
    return $s
}
function Get-BedrockPropertiesText([string[]]$Lines,$Settings){
    $s=ConvertTo-BedrockSettings $Settings
    $managed=[ordered]@{'server-name'=$s.Name;'level-name'=$s.World;'gamemode'=$s.GameMode;'difficulty'=$s.Difficulty;'max-players'=$s.Players;'view-distance'=$s.ViewDistance;'server-port'=$s.Port;'server-portv6'=$s.PortV6;'enable-lan-visibility'=([string]$s.LAN).ToLowerInvariant();'allow-list'=([string]$s.AllowList).ToLowerInvariant();'online-mode'='true';'transport'='nethernet';'server-ip'='';'server-udp-ports'='';'default-player-permission-level'='member'}
    $out=New-Object 'System.Collections.Generic.List[string]'
    foreach($line in @($Lines)){
        if($null -eq $line){continue}
        if($line -match '^\s*(?:#|$)'){$out.Add([string]$line);continue}
        $m=[regex]::Match([string]$line,'^\s*([A-Za-z0-9_.-]+)\s*=.*$')
        if(!$m.Success){throw 'Unsupported server.properties syntax. Normalize it offline before DediDeck changes it.'}
        if(!$managed.Contains($m.Groups[1].Value)){$out.Add([string]$line)}
    }
    foreach($key in $managed.Keys){$out.Add($key+'='+$managed[$key])}
    return (($out -join "`r`n")+"`r`n")
}
function Write-BedrockConfiguration($Layout,$Installed,$Settings){
    Assert-BedrockOffline $Layout
    $active=Read-BedrockInstalled $Layout
    if(!$active -or $active.Directory -cne $Installed.Directory){throw 'Active installation changed before configuration.'}
    $s=ConvertTo-BedrockSettings $Settings
    $file=Join-Path $active.Directory 'server.properties';[void](Assert-ValheimOrdinaryPath $file)
    $lines=if(Test-Path -LiteralPath $file -PathType Leaf){[IO.File]::ReadAllLines($file,[Text.Encoding]::UTF8)}else{@()}
    $text=Get-BedrockPropertiesText $lines $s
    if($s.AllowList){
        $path=Join-Path $active.Directory 'allowlist.json';[void](Assert-ValheimOrdinaryPath $path)
        $existing=@()
        if(Test-Path -LiteralPath $path -PathType Leaf){$doc=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop;foreach($entry in $doc){$existing+=@($entry)}}
        $items=New-Object 'System.Collections.Generic.List[object]'
        foreach($name in $s.Gamertags){
            $old=@($existing|Where-Object {$_.name -ieq $name})
            if($old.Count -eq 1){$items.Add($old[0])}else{$items.Add([pscustomobject]@{name=$name;ignoresPlayerLimit=$false})}
        }
        Write-MinecraftAtomic $path (ConvertTo-Json -InputObject @($items.ToArray()) -Depth 8)
    }
    Write-MinecraftAtomic $file $text
}
function Test-BedrockVersion([string]$Version){
    # Current supported stable BDS packages use a four-part version; NetherNet support starts at the 26.60 generation.
    if($Version -notmatch '^\d{1,4}(?:\.\d{1,4}){3}$'){return $false}
    try{return ([version]$Version -ge [version]'1.26.60.0')}catch{return $false}
}
function ConvertTo-BedrockRelease([string]$Url){
    $u=$null
    if(![uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$u) -or $u.Scheme -ne 'https' -or $u.Port -ne 443 -or $u.UserInfo -or $u.Query -or $u.Fragment -or $u.Host -cne 'www.minecraft.net'){throw 'Untrusted Bedrock download host or URL.'}
    $m=[regex]::Match($u.AbsolutePath,'^/bedrockdedicatedserver/bin-win/bedrock-server-(\d{1,4}(?:\.\d{1,4}){3})\.zip$')
    if(!$m.Success -or !(Test-BedrockVersion $m.Groups[1].Value)){throw 'Only modern stable Windows Bedrock releases are supported; no Preview/Linux/old transport packages.'}
    [pscustomobject]@{Version=$m.Groups[1].Value;Url=$u.AbsoluteUri;Source='Official HTTPS'}
}
function ConvertFrom-BedrockLinks($Doc){
    $links=@($Doc.result.links|Where-Object {$_.downloadType -ceq 'serverBedrockWindows'})
    if($links.Count -ne 1){throw 'Official stable Windows download link unavailable.'}
    ConvertTo-BedrockRelease ([string]$links[0].downloadUrl)
}
function Invoke-BedrockFetch([string]$Url,[string]$Kind,[long]$MaxBytes,[string]$Destination=''){
    if($Kind -eq 'Metadata'){
        if($Url -cne 'https://net-secondary.web.minecraft-services.net/api/v1.0/download/links'){throw 'Untrusted Bedrock metadata endpoint.'}
    }else{[void](ConvertTo-BedrockRelease $Url)}
    [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $request=[Net.HttpWebRequest]::Create([uri]$Url);$request.AllowAutoRedirect=$false;$request.Timeout=35000;$request.ReadWriteTimeout=35000;$request.UserAgent='DediDeck/0.9.5.0'
    $response=$null;$inputStream=$null;$out=$null
    try{
        $response=$request.GetResponse()
        if([int]$response.StatusCode -ne 200 -or $response.ContentLength -gt $MaxBytes){throw 'Unexpected response or download too large.'}
        $inputStream=$response.GetResponseStream()
        if($Destination){$out=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)}else{$out=New-Object IO.MemoryStream}
        $buffer=New-Object byte[] 65536;$size=0L
        while(($n=$inputStream.Read($buffer,0,$buffer.Length)) -gt 0){$size+=$n;if($size -gt $MaxBytes){throw 'Download exceeded size limit.'};$out.Write($buffer,0,$n)}
        if($response.ContentLength -ge 0 -and $size -ne $response.ContentLength){throw 'Incomplete Bedrock download.'}
        if($Destination){$out.Flush();return $size}
        return ,($out.ToArray())
    }finally{if($out){$out.Dispose()};if($inputStream){$inputStream.Dispose()};if($response){$response.Dispose()}}
}
function Get-BedrockRelease {
    $bytes=Invoke-BedrockFetch 'https://net-secondary.web.minecraft-services.net/api/v1.0/download/links' 'Metadata' 2MB
    ConvertFrom-BedrockLinks ([Text.Encoding]::UTF8.GetString($bytes)|ConvertFrom-Json -ErrorAction Stop)
}
function Get-BedrockZipRelativePath([string]$Name){
    if(!$Name -or $Name -match '^[\\/]' -or $Name -match '[:*?"<>|\x00-\x1f]'){throw 'Unsafe path in Bedrock ZIP.'}
    $rel=$Name.Replace('/','\').TrimEnd('\')
    if(!$rel){throw 'Empty ZIP entry.'}
    foreach($part in $rel.Split('\')){
        if(!$part -or $part -in @('.','..') -or $part.EndsWith('.') -or $part.EndsWith(' ') -or $part -match '^(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)'){throw 'Unsafe Windows file name in Bedrock ZIP.'}
    }
    return $rel
}
function Expand-BedrockZip([string]$Zip,[string]$Stage){
    [void](Assert-ValheimOrdinaryPath $Zip);[void](Assert-ValheimOrdinaryPath $Stage)
    if(Test-Path -LiteralPath $Stage){throw 'Extraction destination already exists.'}
    Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($Zip)
    try{
        if($archive.Entries.Count -lt 2 -or $archive.Entries.Count -gt 150000){throw 'Unexpected ZIP entry count.'}
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $size=0L;$entries=New-Object 'System.Collections.Generic.List[object]'
        foreach($entry in $archive.Entries){
            $rel=Get-BedrockZipRelativePath $entry.FullName
            $isDir=$entry.FullName.EndsWith('/') -or $entry.FullName.EndsWith('\')
            $attr=[int64]$entry.ExternalAttributes
            if((($attr -shr 16) -band 0xF000) -eq 0xA000 -or ($attr -band 0x400)){throw 'Linked ZIP entry refused.'}
            if(!$seen.Add($rel)){throw 'Duplicate/case-colliding ZIP entry refused.'}
            if($entry.Length -lt 0 -or $entry.Length -gt 2GB){throw 'Unexpected ZIP entry size.'}
            $size+=$entry.Length;if($size -gt 12GB){throw 'Extracted size exceeds safety limit.'}
            $dest=[IO.Path]::GetFullPath((Join-Path $Stage $rel))
            if(!(Test-ValheimPathWithin $dest $Stage)){throw 'Archive entry escaped staging directory.'}
            $entries.Add([pscustomobject]@{Entry=$entry;Path=$dest;Directory=$isDir})
        }
        [void][IO.Directory]::CreateDirectory($Stage)
        foreach($item in $entries){
            if($item.Directory){[void][IO.Directory]::CreateDirectory($item.Path);continue}
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $item.Path))
            $entryStream=$item.Entry.Open();$output=$null
            try{
                $output=[IO.File]::Open($item.Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                $buf=New-Object byte[] 65536;$read=0L
                while(($n=$entryStream.Read($buf,0,$buf.Length)) -gt 0){$read+=$n;if($read -gt $item.Entry.Length){throw 'ZIP entry exceeded recorded length.'};$output.Write($buf,0,$n)}
                if($read -ne $item.Entry.Length){throw 'Incomplete ZIP entry.'}
            }finally{if($output){$output.Dispose()};$entryStream.Dispose()}
        }
    }finally{$archive.Dispose()}
    foreach($name in @('bedrock_server.exe','server.properties')){
        if(!(Test-Path -LiteralPath (Join-Path $Stage $name) -PathType Leaf)){throw 'Missing Windows Bedrock executable or configuration. No activation.'}
    }
    # Basic PE magic sanity check, not a publisher signature.
    $exe=[IO.File]::OpenRead((Join-Path $Stage 'bedrock_server.exe'))
    try{if($exe.Length -lt 512 -or $exe.ReadByte() -ne 77 -or $exe.ReadByte() -ne 90){throw 'Bedrock executable is not a Windows PE file.'}}finally{$exe.Dispose()}
}
function Get-BedrockBinaryRecords([string]$Directory){
    foreach($f in Get-ChildItem -LiteralPath $Directory -File -Force -ErrorAction Stop){
        if($f.Name -ieq 'bedrock_server.exe' -or $f.Extension -ieq '.dll'){
            [void](Assert-ValheimOrdinaryPath $f.FullName);[pscustomobject]@{File=$f.Name;SHA256=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash;Bytes=$f.Length}
        }
    }
}
function Get-BedrockPackRecords([string]$Directory){
    foreach($name in @('behavior_packs','resource_packs','world_templates')){
        $path=Join-Path $Directory $name
        foreach($f in Get-ValheimFileTree $path){[pscustomobject]@{File=($name+'\'+$f.Rel);SHA256=(Get-FileHash -LiteralPath $f.Path -Algorithm SHA256).Hash;Bytes=$f.Length}}
    }
}
function Read-BedrockInstalled($Layout,[switch]$Verify){
    Assert-BedrockLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Metadata -PathType Leaf)){return $null}
    $m=Get-Content -LiteralPath $Layout.Metadata -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($m.Schema -ne 1 -or !(Test-BedrockVersion ([string]$m.Version)) -or [string]$m.ArchiveSHA256 -notmatch '^[a-fA-F0-9]{64}$' -or [string]$m.Folder -notmatch ('^release-'+[regex]::Escape([string]$m.Version)+'-[a-f0-9]{12}$') -or $m.Source -notin @('Official HTTPS','User supplied ZIP')){throw 'Invalid Bedrock installation record.'}
    $dir=Join-Path $Layout.Install ([string]$m.Folder);[void](Assert-ValheimOrdinaryPath $dir)
    $exe=Join-Path $dir 'bedrock_server.exe';[void](Assert-ValheimOrdinaryPath $exe)
    if($Verify){
        if(!(Test-Path -LiteralPath $dir -PathType Container)){throw 'Active Bedrock directory missing.'}
        $actual=@(Get-BedrockBinaryRecords $dir|Sort-Object File);$expected=@($m.BinaryFiles|Sort-Object File)
        if(!$actual.Count -or $actual.Count -ne $expected.Count -or 'bedrock_server.exe' -notin $actual.File){throw 'Bedrock executable/DLL inventory changed. Repair before launching.'}
        for($i=0;$i -lt $actual.Count;$i++){if($actual[$i].File -cne $expected[$i].File -or $actual[$i].SHA256 -ine $expected[$i].SHA256 -or $actual[$i].Bytes -ne $expected[$i].Bytes){throw 'Bedrock executable or DLL hash changed. Repair first.'}}
    }
    [pscustomobject]@{Version=[string]$m.Version;Directory=$dir;Exe=$exe;Folder=$m.Folder;ArchiveSHA256=$m.ArchiveSHA256;Source=$m.Source;BinaryFiles=@($m.BinaryFiles);PackFiles=@($m.PackFiles)}
}
function Get-BedrockDataFiles([string]$Directory){
    [void](Assert-ValheimOrdinaryPath $Directory)
    foreach($name in @('worlds','config')){
        foreach($f in Get-ValheimFileTree (Join-Path $Directory $name)){[pscustomobject]@{Path=$f.Path;Rel=($name+'\'+$f.Rel);Length=$f.Length;Ticks=$f.Ticks}}
    }
    foreach($name in @('server.properties','allowlist.json','permissions.json')){
        $path=Join-Path $Directory $name;[void](Assert-ValheimOrdinaryPath $path)
        if(Test-Path -LiteralPath $path -PathType Leaf){$f=Get-Item -LiteralPath $path;[pscustomobject]@{Path=$f.FullName;Rel=$name;Length=$f.Length;Ticks=$f.LastWriteTimeUtc.Ticks}}
    }
}
function Copy-BedrockSnapshot([object[]]$Files,[string]$Destination,[switch]$ReplaceDefaults){
    $result=New-Object 'System.Collections.Generic.List[object]'
    foreach($f in $Files){
        $dest=Join-Path $Destination $f.Rel
        [void](Assert-ValheimOrdinaryPath $f.Path);[void](Assert-ValheimOrdinaryPath $dest)
        if(!(Test-ValheimPathWithin $dest $Destination)){throw 'Snapshot escaped destination.'}
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
        if(Test-Path -LiteralPath $dest){
            if(!$ReplaceDefaults -or !(Test-Path -LiteralPath $dest -PathType Leaf)){throw 'Existing snapshot destination refused.'}
            $temp=$dest+'.'+[guid]::NewGuid().ToString('N')+'.migration'
            try{$hash=Copy-Verified $f.Path $temp;[IO.File]::Replace($temp,$dest,[NullString]::Value)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
        }else{$hash=Copy-Verified $f.Path $dest}
        $result.Add([pscustomobject]@{File=$f.Rel;SHA256=$hash;Bytes=$f.Length})
    }
    $result.ToArray()
}
function Assert-BedrockSnapshotStable([object[]]$Before,[object[]]$After,[object[]]$Manifest){
    if($Before.Count -ne $After.Count -or $Before.Count -ne $Manifest.Count){throw 'Bedrock data tree changed during copying.'}
    for($i=0;$i -lt $Before.Count;$i++){
        if($Before[$i].Rel -cne $After[$i].Rel -or $Before[$i].Length -ne $After[$i].Length -or $Before[$i].Ticks -ne $After[$i].Ticks -or (Get-FileHash -LiteralPath $After[$i].Path -Algorithm SHA256).Hash -ine $Manifest[$i].SHA256){throw 'Bedrock data changed during copy.'}
    }
}
function New-BedrockBackup($Layout){
    Assert-BedrockOffline $Layout;$m=Read-BedrockInstalled $Layout
    if(!$m){return $null}
    $files=@(Get-BedrockDataFiles $m.Directory|Sort-Object Rel)
    if(!$files.Count){return $null}
    [void][IO.Directory]::CreateDirectory($Layout.Backups)
    $final=Join-Path $Layout.Backups ('Bedrock_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8));$partial=$final+'.partial'
    [void](Assert-ValheimOrdinaryPath $partial);[void][IO.Directory]::CreateDirectory($partial)
    try{
        $manifest=@(Copy-BedrockSnapshot $files (Join-Path $partial 'Data'))
        $after=@(Get-BedrockDataFiles $m.Directory|Sort-Object Rel);Assert-BedrockSnapshotStable $files $after $manifest
        Assert-BedrockOffline $Layout
        Write-MinecraftAtomic (Join-Path $partial '_manifest.json') (ConvertTo-Json -InputObject @{Schema=1;Game='minecraft-bedrock';Version=$m.Version;ArchiveSHA256=$m.ArchiveSHA256;Files=$manifest} -Depth 7)
        [IO.Directory]::Move($partial,$final);return $final
    }catch{throw ('Bedrock backup incomplete; partial retained. '+$_.Exception.Message)}
}
function Assert-BedrockStockPacks($Installed){
    $old=@($Installed.PackFiles|Sort-Object File);$now=@(Get-BedrockPackRecords $Installed.Directory|Sort-Object File)
    if($old.Count -ne $now.Count){throw 'Shared packs changed. Automatic update paused to protect add-ons. Existing release remains intact.'}
    for($i=0;$i -lt $old.Count;$i++){if($old[$i].File -cne $now[$i].File -or $old[$i].SHA256 -ine $now[$i].SHA256){throw 'Shared packs changed; no automatic migration of custom add-ons in this vanilla preview.'}}
}
function Install-BedrockRelease($Layout,$Release,[string]$LocalZip=''){
    Assert-BedrockOffline $Layout
    $old=Read-BedrockInstalled $Layout
    if($old -and [version]$Release.Version -lt [version]$old.Version){throw 'Downgrade refused. Keep the previous release and compatible world backups.'}
    if($old){Assert-BedrockStockPacks $old}
    if(!(Test-BedrockVersion ([string]$Release.Version))){throw 'Unsupported stable Bedrock version.'}
    [void][IO.Directory]::CreateDirectory($Layout.Install)
    $nonce=[guid]::NewGuid().ToString('N').Substring(0,12);$folder='release-'+$Release.Version+'-'+$nonce
    $stage=Join-Path $Layout.Install ($folder+'.partial');$final=Join-Path $Layout.Install $folder
    $zip=Join-Path $Layout.Install ('download-'+$nonce+'.zip')
    try{
        if($LocalZip){
            [void](Assert-ValheimOrdinaryPath $LocalZip)
            if([IO.Path]::GetFileName($LocalZip) -cne ('bedrock-server-'+$Release.Version+'.zip') -or !(Test-Path -LiteralPath $LocalZip -PathType Leaf) -or (Get-Item -LiteralPath $LocalZip).Length -gt 2GB){throw 'Choose the official named stable Windows ZIP.'}
            $hash=Copy-Verified $LocalZip $zip
        }else{
            $checked=ConvertTo-BedrockRelease ([string]$Release.Url)
            if($checked.Version -cne $Release.Version){throw 'Release URL/version mismatch.'}
            [void](Invoke-BedrockFetch $checked.Url 'Server' 2GB $zip)
            $hash=(Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash
        }
        Expand-BedrockZip $zip $stage
        if((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $hash){throw 'Downloaded archive changed during extraction.'}
        $binary=@(Get-BedrockBinaryRecords $stage|Sort-Object File)
        $packs=@(Get-BedrockPackRecords $stage|Sort-Object File)
        if($old){
            $files=@(Get-BedrockDataFiles $old.Directory|Sort-Object Rel)
            $copied=@(Copy-BedrockSnapshot $files $stage -ReplaceDefaults)
            Assert-BedrockSnapshotStable $files @(Get-BedrockDataFiles $old.Directory|Sort-Object Rel) $copied
        }
        Assert-BedrockOffline $Layout
        # Activation is a single atomic pointer update. Existing release remains untouched.
        [IO.Directory]::Move($stage,$final)
        $source=if($LocalZip){'User supplied ZIP'}else{'Official HTTPS'}
        Write-MinecraftAtomic $Layout.Metadata (ConvertTo-Json -InputObject @{Schema=1;Version=$Release.Version;Folder=$folder;ArchiveSHA256=$hash;Source=$source;BinaryFiles=$binary;PackFiles=$packs} -Depth 7)
        Read-BedrockInstalled $Layout -Verify
    }finally{if(Test-Path -LiteralPath $zip){Remove-Item -LiteralPath $zip -Force}}
}
function Import-BedrockWorld($Layout,[string]$Source,[string]$World){
    Assert-BedrockOffline $Layout;$m=Read-BedrockInstalled $Layout
    if(!$m){throw 'Install Bedrock first.'}
    $sourcePath=Assert-ValheimOrdinaryPath $Source
    if(Test-DediDeckPathOverlap $sourcePath $Layout.Root){throw 'Choose a closed local Bedrock world outside this server root.'}
    if(Get-Process -Name 'Minecraft.Windows' -ErrorAction SilentlyContinue){throw 'Close the Minecraft Bedrock client before copying its world.'}
    $s=New-BedrockSettings;$s.World=$World;$s=ConvertTo-BedrockSettings $s
    if(!(Test-Path -LiteralPath (Join-Path $sourcePath 'level.dat') -PathType Leaf) -or !(Test-Path -LiteralPath (Join-Path $sourcePath 'db') -PathType Container)){throw 'Select an extracted Bedrock world folder containing level.dat and db. Java worlds are incompatible.'}
    $worlds=Join-Path $m.Directory 'worlds';[void](Assert-ValheimOrdinaryPath $worlds)
    $dest=Join-Path $worlds $s.World
    if(Test-Path -LiteralPath $dest){throw 'World name already exists. No overwrite.'}
    $stage=Join-Path $worlds ('.import-'+[guid]::NewGuid().ToString('N')+'.partial')
    $files=@(Get-ValheimFileTree $sourcePath|Sort-Object Rel)
    if(!$files.Count){throw 'Empty source world.'}
    [void](Assert-ValheimOrdinaryPath $stage);[void][IO.Directory]::CreateDirectory($stage)
    try{
        $data=@(Copy-BedrockSnapshot $files $stage)
        Assert-BedrockSnapshotStable $files @(Get-ValheimFileTree $sourcePath|Sort-Object Rel) $data
        Assert-BedrockOffline $Layout
        if(Get-Process -Name 'Minecraft.Windows' -ErrorAction SilentlyContinue){throw 'Minecraft reopened during copying.'}
        [IO.Directory]::Move($stage,$dest);return $dest
    }catch{throw ('Import incomplete; source untouched, partial retained. '+$_.Exception.Message)}
}

function Test-BedrockTerms($Layout){
    $path=Join-Path $Layout.Root 'terms.json';[void](Assert-ValheimOrdinaryPath $path)
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $false}
    try{$d=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop;return ($d.Accepted -is [bool] -and $d.Accepted)}catch{return $false}
}
function Set-BedrockTerms($Layout,[bool]$Accepted){
    Assert-BedrockOffline $Layout
    if(!$Accepted){throw 'Read and accept the Minecraft EULA and acknowledge privacy information first.'}
    Write-MinecraftAtomic (Join-Path $Layout.Root 'terms.json') (ConvertTo-Json -InputObject @{Accepted=$true;RecordedUtc=[datetime]::UtcNow.ToString('o')})
}
