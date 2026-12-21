# Vanilla Java adapter: isolated fixed paths, official metadata and offline copy verification.
# No server downloads or file writes until an explicit action.
function Get-MinecraftLayout([string]$LocalAppData=$env:LOCALAPPDATA){
    $ctx=Get-DediDeckManageableContext 'minecraft-java' $LocalAppData
    [pscustomobject]@{LocalAppData=[IO.Path]::GetFullPath($LocalAppData);Root=$ctx.StorageRoot;Install=$ctx.DefaultInstall;Data=$ctx.DefaultData;Profile=$ctx.ProfilePath;Metadata=(Join-Path $ctx.DefaultInstall 'installed.json');Backups=(Join-Path $ctx.StorageRoot 'Backups');Logs=(Join-Path $ctx.StorageRoot 'Logs')}
}
function Assert-MinecraftLayout($Layout,[string[]]$Protected=@()){
    $expected=Get-MinecraftLayout $Layout.LocalAppData
    foreach($key in @('Root','Install','Data','Profile','Metadata','Backups','Logs')){
        if([string]$Layout.$key -cne [string]$expected.$key){throw 'Minecraft layout was changed. Fixed game-specific folders are required.'}
        [void](Assert-ValheimOrdinaryPath $Layout.$key)
    }
    foreach($path in $Protected){if($path){[void](Assert-ValheimOrdinaryPath $path);if(Test-DediDeckPathOverlap $Layout.Root $path){throw 'Minecraft storage overlaps existing application or game paths.'}}}
    foreach($id in @('valheim','windrose','icarus')){
        if(Test-DediDeckPathOverlap $Layout.Root (Get-DediDeckGameContext $id $Layout.LocalAppData).StorageRoot){throw 'Minecraft storage overlaps another game.'}
    }
}
function New-MinecraftSettings {
    [pscustomobject]@{Name='My Minecraft server';World='world';Port=25565;RAM=2;Players=8;GameMode='survival';Difficulty='normal';JavaPath=''}
}
function ConvertTo-MinecraftSettings($InputSettings){
    $s=New-MinecraftSettings
    $s.Name=[string]$InputSettings.Name;$s.World=[string]$InputSettings.World
    if([string]::IsNullOrWhiteSpace($s.Name) -or $s.Name.Length -gt 80 -or $s.Name -match '[\x00-\x1f\x7f]'){throw 'Enter a server name (1-80 characters, no line breaks).'}
    if($s.World -notmatch '^[A-Za-z0-9][A-Za-z0-9 _-]{0,47}$' -or $s.World.EndsWith(' ') -or $s.World -match '^(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]|logs|libraries|versions|crash-reports|debug|config|mods|plugins|cache)$'){throw 'Use a simple world folder name, up to 48 characters (letters, numbers, spaces, dash, underscore).'}
    foreach($field in @('Port','RAM','Players')){
        $n=0;if(![int]::TryParse([string]$InputSettings.$field,[ref]$n)){throw ($field+' must be a whole number.')}
        $s.$field=$n
    }
    if($s.Port -lt 1024 -or $s.Port -gt 65535){throw 'TCP port must be between 1024 and 65535.'}
    if($s.RAM -lt 1 -or $s.RAM -gt 64){throw 'Server maximum heap must be 1-64 GiB.'}
    if($s.Players -lt 1 -or $s.Players -gt 100){throw 'Player limit must be 1-100.'}
    $s.GameMode=[string]$InputSettings.GameMode;$s.Difficulty=[string]$InputSettings.Difficulty
    if($s.GameMode -cnotin @('survival','creative','adventure','spectator') -or $s.Difficulty -cnotin @('peaceful','easy','normal','hard')){throw 'Select a supported game mode and difficulty.'}
    $s.JavaPath=[string]$InputSettings.JavaPath
    if($s.JavaPath){$s.JavaPath=Assert-ValheimOrdinaryPath $s.JavaPath;if([IO.Path]::GetFileName($s.JavaPath) -ine 'java.exe'){throw 'Choose java.exe, not javaw.exe or a script.'}}
    return $s
}
function Write-MinecraftAtomic([string]$Path,[string]$Content,[Text.Encoding]$Encoding=(New-Object Text.UTF8Encoding($false))){
    [void](Assert-ValheimOrdinaryPath $Path);[void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{[IO.File]::WriteAllText($temp,$Content,$Encoding);if(Test-Path -LiteralPath $Path){[IO.File]::Replace($temp,$Path,[NullString]::Value)}else{[IO.File]::Move($temp,$Path)}}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
}
function Read-MinecraftProfile($Layout){
    Assert-MinecraftLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Profile -PathType Leaf)){return (New-MinecraftSettings)}
    ConvertTo-MinecraftSettings (Get-Content -LiteralPath $Layout.Profile -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop)
}
function Save-MinecraftProfile($Layout,$Settings){
    Assert-MinecraftLayout $Layout;Assert-MinecraftOffline $Layout
    $s=ConvertTo-MinecraftSettings $Settings
    Write-MinecraftAtomic $Layout.Profile (ConvertTo-Json -InputObject $s -Depth 3)
    return $s
}
function Get-MinecraftExternalProcesses($Layout){
    # Other Java clients and servers are not adopted or terminated.
    $needle=$Layout.Root.TrimEnd('\')+'\'
    foreach($p in @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe' OR Name = 'javaw.exe'" -ErrorAction Stop)){
        if($p.CommandLine -and $p.CommandLine.IndexOf($needle,[StringComparison]::OrdinalIgnoreCase) -ge 0){$p}
    }
}
function Assert-MinecraftWorldUnlocked([string]$World){
    $lock=Join-Path $World 'session.lock'
    [void](Assert-ValheimOrdinaryPath $lock)
    if(Test-Path -LiteralPath $lock -PathType Leaf){
        try{$handle=[IO.File]::Open($lock,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$handle.Dispose()}catch{throw 'A world session.lock is in use or inaccessible. Close Minecraft/the server before offline operations.'}
    }
}
function Assert-MinecraftOffline($Layout){
    Assert-MinecraftLayout $Layout
    if(@(Get-MinecraftExternalProcesses $Layout).Count){throw 'A Java process references this Minecraft server folder. Stop it in its own console before changing files.'}
    if(Test-Path -LiteralPath $Layout.Data -PathType Container){
        foreach($dir in Get-ChildItem -LiteralPath $Layout.Data -Directory -Force -ErrorAction Stop){
            [void](Assert-ValheimOrdinaryPath $dir.FullName)
            Assert-MinecraftWorldUnlocked $dir.FullName
        }
    }
}
function ConvertTo-MinecraftProperty([string]$Value){
    $sb=New-Object Text.StringBuilder
    foreach($ch in $Value.ToCharArray()){
        $n=[int]$ch
        if($n -lt 32 -or $n -gt 126){[void]$sb.Append(('\u{0:x4}' -f $n))}
        elseif($ch -eq '\'){[void]$sb.Append('\\')}
        elseif($ch -eq ' ' -or $ch -eq '=' -or $ch -eq ':' -or $ch -eq '#' -or $ch -eq '!'){[void]$sb.Append('\');[void]$sb.Append($ch)}
        else{[void]$sb.Append($ch)}
    }
    return $sb.ToString()
}
function Get-MinecraftPropertiesText([string[]]$Lines,$Settings){
    $s=ConvertTo-MinecraftSettings $Settings
    $managed=[ordered]@{'motd'=(ConvertTo-MinecraftProperty $s.Name);'level-name'=(ConvertTo-MinecraftProperty $s.World);'server-port'=$s.Port;'max-players'=$s.Players;'gamemode'=$s.GameMode;'difficulty'=$s.Difficulty;'server-ip'='';'online-mode'='true';'enable-rcon'='false';'enable-query'='false';'enable-jmx-monitoring'='false';'management-server-enabled'='false'}
    $out=New-Object 'System.Collections.Generic.List[string]'
    foreach($line in @($Lines)){
        if($null -eq $line){continue}
        if($line -match '^\s*(?:[#!]|$)'){ $out.Add([string]$line);continue }
        # Refuse exotic escaped keys/continuation rather than accidentally preserve an override.
        $keyMatch=[regex]::Match([string]$line,'^\s*([A-Za-z0-9_.-]+)\s*=.*$')
        if(!$keyMatch.Success -or $line -match '(?<!\\)(?:\\\\)*\\$'){throw 'Unsupported server.properties syntax. Back up and normalize the file before DediDeck edits it.'}
        if(!$managed.Contains($keyMatch.Groups[1].Value)){$out.Add([string]$line)}
    }
    foreach($key in $managed.Keys){$out.Add($key+'='+$managed[$key])}
    return (($out -join "`r`n")+"`r`n")
}
function Write-MinecraftConfiguration($Layout,$Settings){
    Assert-MinecraftOffline $Layout
    $path=Join-Path $Layout.Data 'server.properties';[void](Assert-ValheimOrdinaryPath $path)
    $latin=[Text.Encoding]::GetEncoding(28591)
    $lines=if(Test-Path -LiteralPath $path -PathType Leaf){[IO.File]::ReadAllLines($path,$latin)}else{@()}
    $content=Get-MinecraftPropertiesText $lines $Settings
    Write-MinecraftAtomic $path $content $latin
}
function Test-MinecraftEula($Layout){
    $path=Join-Path $Layout.Data 'eula.txt';[void](Assert-ValheimOrdinaryPath $path)
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $false}
    $entries=@([IO.File]::ReadAllLines($path)|Where-Object {$_ -match '^\s*eula\s*='})
    return ($entries.Count -eq 1 -and $entries[0] -match '^\s*eula\s*=\s*true\s*$')
}
function Set-MinecraftEula($Layout,[bool]$Accepted){
    if(!$Accepted){throw 'Explicit Minecraft EULA acceptance is required.'}
    Assert-MinecraftOffline $Layout
    Write-MinecraftAtomic (Join-Path $Layout.Data 'eula.txt') "# Accepted by the local user through DediDeck. https://www.minecraft.net/en-us/eula`r`neula=true`r`n"
}
function Assert-MinecraftOfficialUri([string]$Url,[string]$Kind){
    $u=$null
    if(![Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$u) -or $u.Scheme -ne 'https' -or $u.Port -ne 443 -or $u.UserInfo -or $u.Query -or $u.Fragment){throw 'Untrusted Minecraft download URL.'}
    $allowed=if($Kind -eq 'Metadata'){@('piston-meta.mojang.com','launchermeta.mojang.com')}else{@('piston-data.mojang.com','launcher.mojang.com')}
    if($u.Host -cnotin $allowed){throw 'Download host is not an approved Mojang host.'}
    return $u
}
function Invoke-MinecraftFetch([string]$Url,[string]$Kind,[long]$MaxBytes,[string]$Destination=''){
    $uri=Assert-MinecraftOfficialUri $Url $Kind
    [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $request=[Net.HttpWebRequest]::Create($uri);$request.AllowAutoRedirect=$false;$request.Timeout=25000;$request.ReadWriteTimeout=25000;$request.UserAgent='DediDeck/0.9.3.9'
    $response=$null;$inputStream=$null;$outputStream=$null
    try{
        $response=$request.GetResponse()
        if([int]$response.StatusCode -ne 200 -or $response.ContentLength -gt $MaxBytes){throw 'Download response exceeded the expected size or was not successful.'}
        $inputStream=$response.GetResponseStream()
        if($Destination){$outputStream=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)}
        else{$outputStream=New-Object IO.MemoryStream}
        $buffer=New-Object byte[] 65536;$total=0L
        while(($count=$inputStream.Read($buffer,0,$buffer.Length)) -gt 0){
            $total+=$count;if($total -gt $MaxBytes){throw 'Download exceeded the permitted byte limit.'};$outputStream.Write($buffer,0,$count)
        }
        if($Destination){$outputStream.Flush();return $total}
        return ,($outputStream.ToArray())
    }finally{if($outputStream){$outputStream.Dispose()};if($inputStream){$inputStream.Dispose()};if($response){$response.Dispose()}}
}
function Get-MinecraftBytesSHA1([byte[]]$Bytes){
    $h=[Security.Cryptography.SHA1]::Create();try{return ([BitConverter]::ToString($h.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}
}
function ConvertTo-MinecraftRelease($Manifest,$VersionDoc,[string]$Wanted){
    $entry=@($Manifest.versions|Where-Object {$_.id -ceq $Wanted -and $_.type -ceq 'release'})
    if($entry.Count -ne 1 -or $Wanted -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,39}$' -or [string]$VersionDoc.id -cne $Wanted){throw 'Only an official stable Java release is supported.'}
    $download=$VersionDoc.downloads.server
    if(!$download -or [string]$download.sha1 -notmatch '^[a-fA-F0-9]{40}$' -or [long]$download.size -lt 1024 -or [long]$download.size -gt 1GB){throw 'Official server download metadata is incomplete.'}
    [void](Assert-MinecraftOfficialUri ([string]$download.url) 'Server')
    $major=[int]$VersionDoc.javaVersion.majorVersion
    if($major -lt 8 -or $major -gt 100){throw 'Java requirement unavailable; this version cannot be installed automatically.'}
    [pscustomobject]@{Version=$Wanted;JavaMajor=$major;SHA1=([string]$download.sha1).ToLowerInvariant();Size=[long]$download.size;Url=[string]$download.url}
}
function Get-MinecraftRelease([string]$Wanted=''){
    $bytes=Invoke-MinecraftFetch 'https://piston-meta.mojang.com/mc/game/version_manifest_v2.json' 'Metadata' 16MB
    $manifest=[Text.Encoding]::UTF8.GetString($bytes)|ConvertFrom-Json -ErrorAction Stop
    if(!$Wanted){$Wanted=[string]$manifest.latest.release}
    $entry=@($manifest.versions|Where-Object {$_.id -ceq $Wanted -and $_.type -ceq 'release'})
    if($entry.Count -ne 1 -or [string]$entry[0].sha1 -notmatch '^[a-fA-F0-9]{40}$'){throw 'Stable version metadata is missing its official hash.'}
    $docBytes=Invoke-MinecraftFetch ([string]$entry[0].url) 'Metadata' 8MB
    if((Get-MinecraftBytesSHA1 $docBytes) -ine [string]$entry[0].sha1){throw 'Official version metadata hash mismatch.'}
    $doc=[Text.Encoding]::UTF8.GetString($docBytes)|ConvertFrom-Json -ErrorAction Stop
    ConvertTo-MinecraftRelease $manifest $doc $Wanted
}
function Read-MinecraftInstalled($Layout,[switch]$Verify){
    Assert-MinecraftLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Metadata -PathType Leaf)){return $null}
    $m=Get-Content -LiteralPath $Layout.Metadata -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($m.Version -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,39}$' -or $m.SHA1 -notmatch '^[a-fA-F0-9]{40}$' -or [int]$m.JavaMajor -lt 8 -or [int]$m.JavaMajor -gt 100 -or [long]$m.Size -lt 1024 -or [long]$m.Size -gt 1GB){throw 'Invalid Minecraft installation record.'}
    $jar=Join-Path $Layout.Install ('server-'+$m.Version+'-'+$m.SHA1.ToLowerInvariant()+'.jar')
    [void](Assert-ValheimOrdinaryPath $jar)
    if($Verify -and (!(Test-Path -LiteralPath $jar -PathType Leaf) -or (Get-Item -LiteralPath $jar).Length -ne [long]$m.Size -or (Get-FileHash -LiteralPath $jar -Algorithm SHA1).Hash -ine $m.SHA1)){throw 'Installed JAR is missing or does not match the recorded official hash. Use Repair installed version.'}
    [pscustomobject]@{Version=[string]$m.Version;JavaMajor=[int]$m.JavaMajor;SHA1=[string]$m.SHA1;Size=[long]$m.Size;Jar=$jar}
}
function Install-MinecraftRelease($Layout,$Release){
    Assert-MinecraftOffline $Layout
    [void][IO.Directory]::CreateDirectory($Layout.Install)
    $jar=Join-Path $Layout.Install ('server-'+$Release.Version+'-'+$Release.SHA1+'.jar')
    [void](Assert-ValheimOrdinaryPath $jar)
    $part=$jar+'.'+[guid]::NewGuid().ToString('N')+'.partial'
    try{
        $received=Invoke-MinecraftFetch $Release.Url 'Server' $Release.Size $part
        if($received -ne $Release.Size -or (Get-FileHash -LiteralPath $part -Algorithm SHA1).Hash -ine $Release.SHA1){throw 'Server download size or official SHA-1 mismatch; installation not changed.'}
        Assert-MinecraftOffline $Layout
        if(Test-Path -LiteralPath $jar){[IO.File]::Replace($part,$jar,[NullString]::Value)}else{[IO.File]::Move($part,$jar)}
        # Commit pointer only after verified jar is present. Previous versioned jars remain.
        Write-MinecraftAtomic $Layout.Metadata (ConvertTo-Json -InputObject @{Version=$Release.Version;JavaMajor=$Release.JavaMajor;SHA1=$Release.SHA1;Size=$Release.Size})
        Read-MinecraftInstalled $Layout -Verify
    }finally{if(Test-Path -LiteralPath $part){Remove-Item -LiteralPath $part -Force}}
}
function Get-MinecraftJavaCandidates([string]$Preferred=''){
    if($Preferred){$Preferred;return}
    $cmd=Get-Command java.exe -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1
    if($cmd){$cmd.Source}
    if($env:JAVA_HOME){Join-Path $env:JAVA_HOME 'bin\java.exe'}
    foreach($base in @($env:ProgramFiles,${env:ProgramFiles(x86)})){
        if(!$base){continue}
        foreach($vendor in @('Java','Microsoft','Eclipse Adoptium','Amazon Corretto','Zulu','BellSoft')){
            $dir=Join-Path $base $vendor
            if(Test-Path -LiteralPath $dir -PathType Container){foreach($jdk in Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue|Select-Object -First 30){Join-Path $jdk.FullName 'bin\java.exe'}}
        }
    }
    if($env:APPDATA){
        $runtime=Join-Path $env:APPDATA '.minecraft\runtime'
        if(Test-Path -LiteralPath $runtime -PathType Container){
            foreach($component in Get-ChildItem -LiteralPath $runtime -Directory -ErrorAction SilentlyContinue|Select-Object -First 15){
                $platform=Join-Path $component.FullName 'windows-x64'
                if(Test-Path -LiteralPath $platform -PathType Container){foreach($jdk in Get-ChildItem -LiteralPath $platform -Directory -ErrorAction SilentlyContinue|Select-Object -First 5){Join-Path $jdk.FullName 'bin\java.exe'}}
            }
        }
    }
}
function Test-MinecraftJava([string]$Path){
    # Only a short version probe may be forcibly terminated, never the game server.
    $Path=Assert-ValheimOrdinaryPath $Path
    if([IO.Path]::GetFileName($Path) -ine 'java.exe' -or !(Test-Path -LiteralPath $Path -PathType Leaf)){throw 'java.exe not found.'}
    $si=New-Object Diagnostics.ProcessStartInfo;$si.FileName=$Path;$si.Arguments='-XshowSettings:properties -version';$si.UseShellExecute=$false;$si.CreateNoWindow=$true;$si.RedirectStandardOutput=$true;$si.RedirectStandardError=$true
    foreach($key in @('JAVA_TOOL_OPTIONS','_JAVA_OPTIONS','JDK_JAVA_OPTIONS')){$si.EnvironmentVariables.Remove($key)}
    $p=New-Object Diagnostics.Process;$p.StartInfo=$si
    try{
        if(!$p.Start()){throw 'Java probe did not start.'}
        $stdout=$p.StandardOutput.ReadToEndAsync();$stderr=$p.StandardError.ReadToEndAsync()
        if(!$p.WaitForExit(6000)){try{$p.Kill()}catch{};throw 'Java version probe timed out.'}
        if(!$stdout.Wait(2000) -or !$stderr.Wait(2000)){throw 'Java version output unavailable.'}
        $log=$stdout.Result+"`n"+$stderr.Result
        if($p.ExitCode -ne 0 -or $log -notmatch '(?m)^\s*java\.specification\.version\s*=\s*(?:1\.)?(\d+)\s*$'){throw 'Java version was not recognized.'}
        $major=[int]$Matches[1];$is64=$log -match '(?m)^\s*sun\.arch\.data\.model\s*=\s*64\s*$'
        return [pscustomobject]@{Path=$Path;Major=$major;Is64=$is64}
    }finally{$p.Dispose()}
}
function Find-MinecraftJava([int]$Required,[string]$Preferred=''){
    foreach($candidate in @(Get-MinecraftJavaCandidates $Preferred|Select-Object -Unique|Select-Object -First 40)){
        try{$info=Test-MinecraftJava $candidate;if($info.Major -eq $Required -and $info.Is64){return $info}}catch{}
    }
    throw ("64-bit Java $Required was not found. Install that exact major version or browse to its java.exe; then retry.")
}
function Get-MinecraftDataTree($Layout){
    Assert-MinecraftLayout $Layout
    if(!(Test-Path -LiteralPath $Layout.Data -PathType Container)){return}
    # Back up worlds, configuration, access lists and other data; not regeneratable caches or logs.
    foreach($entry in Get-ChildItem -LiteralPath $Layout.Data -Force -ErrorAction Stop){
        [void](Assert-ValheimOrdinaryPath $entry.FullName)
        if($entry.PSIsContainer){
            if($entry.Name -in @('libraries','versions','logs','crash-reports','debug','cache')){continue}
            foreach($f in Get-ValheimFileTree $entry.FullName){[pscustomobject]@{Path=$f.Path;Rel=($entry.Name+'\'+$f.Rel);Length=$f.Length;Ticks=$f.Ticks}}
        }else{[pscustomobject]@{Path=$entry.FullName;Rel=$entry.Name;Length=$entry.Length;Ticks=$entry.LastWriteTimeUtc.Ticks}}
    }
}
function New-MinecraftBackup($Layout){
    Assert-MinecraftOffline $Layout
    $files=@(Get-MinecraftDataTree $Layout|Sort-Object Rel)
    if(!$files.Count){return $null}
    [void][IO.Directory]::CreateDirectory($Layout.Backups)
    $target=Join-Path $Layout.Backups ('Minecraft_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8));$stage=$target+'.partial'
    [void](Assert-ValheimOrdinaryPath $stage);[void][IO.Directory]::CreateDirectory($stage)
    $manifest=New-Object 'System.Collections.Generic.List[object]'
    try{
        foreach($f in $files){
            [void](Assert-ValheimOrdinaryPath $f.Path);$dest=Join-Path $stage ('Data\'+$f.Rel)
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
            $hash=Copy-Verified $f.Path $dest
            $manifest.Add([pscustomobject]@{File=('Data\'+$f.Rel);SHA256=$hash;Bytes=$f.Length})
        }
        $after=@(Get-MinecraftDataTree $Layout|Sort-Object Rel)
        if($after.Count -ne $files.Count){throw 'Minecraft file tree changed during backup.'}
        for($i=0;$i -lt $after.Count;$i++){
            if($after[$i].Rel -cne $files[$i].Rel -or $after[$i].Length -ne $files[$i].Length -or $after[$i].Ticks -ne $files[$i].Ticks -or (Get-FileHash -LiteralPath $after[$i].Path -Algorithm SHA256).Hash -ne $manifest[$i].SHA256){throw 'Minecraft data changed during backup.'}
        }
        Assert-MinecraftOffline $Layout
        $installed=$null;try{$installed=Read-MinecraftInstalled $Layout}catch{}
        Write-MinecraftAtomic (Join-Path $stage '_manifest.json') (ConvertTo-Json -InputObject @{Schema=1;Game='minecraft-java';InstalledVersion=if($installed){$installed.Version}else{''};JarSHA1=if($installed){$installed.SHA1}else{''};Files=$manifest.ToArray()} -Depth 5)
        [IO.Directory]::Move($stage,$target);return $target
    }catch{throw ('Minecraft backup incomplete; retained as .partial. '+$_.Exception.Message)}
}
function Import-MinecraftWorld($Layout,[string]$Source,[string]$Name){
    Assert-MinecraftOffline $Layout
    $source=Assert-ValheimOrdinaryPath $Source
    if(Test-DediDeckPathOverlap $source $Layout.Root){throw 'Choose a local world outside the DediDeck Minecraft storage root.'}
    $s=New-MinecraftSettings;$s.World=$Name;$s=ConvertTo-MinecraftSettings $s
    $dest=Join-Path $Layout.Data $s.World
    if(Test-Path -LiteralPath $dest){throw 'That world name already exists. Choose another; no overwrite.'}
    if(!(Test-Path -LiteralPath (Join-Path $source 'level.dat') -PathType Leaf)){throw 'Select a Java Edition world folder containing level.dat.'}
    Assert-MinecraftWorldUnlocked $source
    $files=@(Get-ValheimFileTree $source|Where-Object {$_.Rel -ne 'session.lock'}|Sort-Object Rel)
    $stage=Join-Path $Layout.Data ('.import_'+[guid]::NewGuid().ToString('N')+'.partial')
    [void](Assert-ValheimOrdinaryPath $stage);[void][IO.Directory]::CreateDirectory($stage)
    try{
        $hashes=New-Object 'System.Collections.Generic.List[string]'
        foreach($f in $files){$out=Join-Path $stage $f.Rel;[void][IO.Directory]::CreateDirectory((Split-Path -Parent $out));$hashes.Add((Copy-Verified $f.Path $out))}
        Assert-MinecraftWorldUnlocked $source
        $after=@(Get-ValheimFileTree $source|Where-Object {$_.Rel -ne 'session.lock'}|Sort-Object Rel)
        if($after.Count -ne $files.Count){throw 'Source world changed during import.'}
        for($i=0;$i -lt $after.Count;$i++){if($after[$i].Rel -cne $files[$i].Rel -or $after[$i].Length -ne $files[$i].Length -or $after[$i].Ticks -ne $files[$i].Ticks -or (Get-FileHash -LiteralPath $after[$i].Path -Algorithm SHA256).Hash -ne $hashes[$i]){throw 'Source world changed during import.'}}
        Assert-MinecraftOffline $Layout;[IO.Directory]::Move($stage,$dest);return $dest
    }catch{throw ('World import incomplete; original untouched. Partial copy retained: '+$_.Exception.Message)}
}
