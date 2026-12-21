# Disposable Windows fixtures; no network, Java downloads or native server process starts.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Fleet-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
. (Join-Path $PSScriptRoot 'Minecraft-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
function Expect-Throw([scriptblock]$action,[string]$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Expect $failed $message}
function Get-MinecraftExternalProcesses($Layout){if($script:fixtureOnline){[pscustomobject]@{ProcessId=1234}}}
$base=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckMinecraftFixture_'+[guid]::NewGuid().ToString('N'))
$layout=Get-MinecraftLayout $base
try{
    Assert-MinecraftLayout $layout
    Expect (!(Test-Path -LiteralPath $base)) 'Layout and profile defaults are read-only'
    Expect (!(Test-MinecraftEula $layout)) 'EULA not accepted on first run'
    $s=Read-MinecraftProfile $layout
    Expect ($s.Port -eq 25565 -and $s.RAM -eq 2 -and $s.World -ceq 'world') 'Beginner defaults'
    $bad=New-MinecraftSettings;$bad.World='..\foreign';Expect-Throw {ConvertTo-MinecraftSettings $bad} 'World path traversal blocked'
    $bad.World='CON';Expect-Throw {ConvertTo-MinecraftSettings $bad} 'Reserved Windows name blocked'
    $bad.World='logs';Expect-Throw {ConvertTo-MinecraftSettings $bad} 'Generated cache name blocked'
    $bad.World='safe';$bad.RAM=0;Expect-Throw {ConvertTo-MinecraftSettings $bad} 'Invalid heap blocked'
    $bad.RAM=2;$bad.Port=65536;Expect-Throw {ConvertTo-MinecraftSettings $bad} 'Invalid TCP port blocked'
    $bad.Port=25565;$bad.Name="Injected`r`nonline-mode=false";Expect-Throw {ConvertTo-MinecraftSettings $bad} 'Line injection blocked'
    Expect-Throw {Assert-MinecraftLayout $layout @($layout.Root)} 'Cross-game protected-path overlap blocked'
    Expect-Throw {Assert-DediDeckIcarusReservedPaths @($layout.Data) $base} 'ICARUS cannot select Minecraft save root'
    $s.Name='A: Nice = Server';$s.World='My World'
    Expect ((Get-MinecraftPropertiesText $null $s) -match 'server-port=25565') 'Fresh server properties generated without an existing file'
    $props=Get-MinecraftPropertiesText @('# original','unknown-key=keep','online-mode=false','server-port=1','enable-rcon=true') $s
    Expect ($props -match '(?m)^unknown-key=keep\r?$' -and $props -match '(?m)^online-mode=true\r?$' -and $props -notmatch 'online-mode=false') 'Preserve unknown config and enforce online authentication'
    Expect ($props -match '(?m)^enable-rcon=false\r?$' -and $props -match '(?m)^server-port=25565\r?$') 'Admin RCON disabled and TCP port written'
    Expect ($props.Contains('level-name=My\ World') -and $props.Contains('motd=A\:\ Nice\ \=\ Server')) 'Properties safe escaping'
    Expect-Throw {Get-MinecraftPropertiesText @('online\-mode=false') $s} 'Escaped key refused'
    Expect-Throw {Get-MinecraftPropertiesText @('motd=continued\','online-mode=false') $s} 'Property continuation refused'
    Expect-Throw {Set-MinecraftEula $layout $false} 'No implicit EULA acceptance'
    Expect (!(Test-Path -LiteralPath $base)) 'Invalid operations made no files'
    Set-MinecraftEula $layout $true
    Expect (Test-MinecraftEula $layout) 'Explicit EULA saved'
    $s=Save-MinecraftProfile $layout $s
    Expect ((Read-MinecraftProfile $layout).World -ceq 'My World') 'Separate profile round trip'
    Write-MinecraftConfiguration $layout $s
    $world=Join-Path $layout.Data $s.World
    [void][IO.Directory]::CreateDirectory($world)
    [IO.File]::WriteAllText((Join-Path $world 'level.dat'),'disposable world fixture')
    $cache=Join-Path $layout.Data 'libraries';[void][IO.Directory]::CreateDirectory($cache);[IO.File]::WriteAllText((Join-Path $cache 'cache.jar'),'not save data')
    $backup=New-MinecraftBackup $layout
    $manifest=Get-Content -LiteralPath (Join-Path $backup '_manifest.json') -Raw|ConvertFrom-Json
    Expect ($manifest.Game -ceq 'minecraft-java' -and @($manifest.Files).Count -eq 3) 'Backup contains world, EULA and configuration, not cache'
    foreach($f in $manifest.Files){Expect ((Get-FileHash -LiteralPath (Join-Path $backup $f.File)).Hash -eq $f.SHA256) ('Verified backup: '+$f.File)}
    $source=Join-Path $base 'local-world'
    [void][IO.Directory]::CreateDirectory($source)
    [IO.File]::WriteAllText((Join-Path $source 'level.dat'),'local fixture')
    $originalHash=(Get-FileHash -LiteralPath (Join-Path $source 'level.dat')).Hash
    $dest=Import-MinecraftWorld $layout $source 'Imported'
    Expect ((Get-FileHash -LiteralPath (Join-Path $dest 'level.dat')).Hash -eq $originalHash) 'Local world copied'
    Expect ((Get-FileHash -LiteralPath (Join-Path $source 'level.dat')).Hash -eq $originalHash) 'Source unaffected'
    Expect-Throw {Import-MinecraftWorld $layout $source 'Imported'} 'Existing destination cannot be overwritten'
    $lock=Join-Path $source 'session.lock';[IO.File]::WriteAllText($lock,'lock fixture')
    $file=[IO.File]::Open($lock,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{Expect-Throw {Import-MinecraftWorld $layout $source 'Locked'} 'Active world lock refuses import'}finally{$file.Dispose()}
    $script:fixtureOnline=$true
    Expect-Throw {New-MinecraftBackup $layout} 'External managed-root process blocks offline backup'
    Expect-Throw {Write-MinecraftConfiguration $layout $s} 'External Java process blocks settings mutation'
    $script:fixtureOnline=$false
    $script:fixtureBytes=New-Object byte[] 2048;for($i=0;$i -lt $script:fixtureBytes.Length;$i++){$script:fixtureBytes[$i]=[byte]($i%256)}
    $sha=Get-MinecraftBytesSHA1 $script:fixtureBytes
    $m=[pscustomobject]@{versions=@([pscustomobject]@{id='1.99.1';type='release'})}
    $v=[pscustomobject]@{id='1.99.1';javaVersion=[pscustomobject]@{majorVersion=21};downloads=[pscustomobject]@{server=[pscustomobject]@{url='https://piston-data.mojang.com/v1/objects/fixture/server.jar';sha1=$sha;size=2048}}}
    $r=ConvertTo-MinecraftRelease $m $v '1.99.1'
    Expect ($r.JavaMajor -eq 21 -and $r.SHA1 -eq $sha) 'Release metadata carries runtime requirement and official hash'
    Expect-Throw {ConvertTo-MinecraftRelease $m $v 'snapshot'} 'Snapshot or unknown release refused'
    Expect-Throw {Assert-MinecraftOfficialUri 'http://piston-data.mojang.com/file' 'Server'} 'HTTP refused'
    Expect-Throw {Assert-MinecraftOfficialUri 'https://piston-data.mojang.com.evil.invalid/file' 'Server'} 'Lookalike host refused'
    Expect-Throw {Assert-MinecraftOfficialUri 'https://user@piston-data.mojang.com/file' 'Server'} 'URL credentials refused'
    # Simulate a successful official byte download and a damaged retry.
    function Invoke-MinecraftFetch([string]$Url,[string]$Kind,[long]$MaxBytes,[string]$Destination=''){
        if(!$Destination){throw 'Fixture forbids live metadata requests.'}
        if($script:corrupt){[IO.File]::WriteAllBytes($Destination,(New-Object byte[] 2048))}
        else{[IO.File]::WriteAllBytes($Destination,$script:fixtureBytes)}
        return 2048L
    }
    $installed=Install-MinecraftRelease $layout $r
    Expect ((Read-MinecraftInstalled $layout -Verify).Version -ceq '1.99.1') 'Verified install activates versioned JAR'
    $metadataHash=(Get-FileHash -LiteralPath $layout.Metadata).Hash
    $script:corrupt=$true
    Expect-Throw {Install-MinecraftRelease $layout $r} 'Corrupt download rejected before activation'
    Expect ((Get-FileHash -LiteralPath $layout.Metadata).Hash -eq $metadataHash -and (Read-MinecraftInstalled $layout -Verify).SHA1 -ceq $sha) 'Failed repair keeps verified previous installation'
    if(!('DediDeckMinecraftProcess' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'MinecraftProcess.cs')}
    Expect ([DediDeckMinecraftProcess]::IsReadyLine('[12:00:00] [Server thread/INFO]: Done (3.14s)! For help, type "help"')) 'Official startup marker'
    Expect (![DediDeckMinecraftProcess]::IsReadyLine('[12:00:00] [Server thread/INFO]: <player> Done (3.14s)! For help, type "help"')) 'Chat cannot spoof startup marker'
    Expect (@(Get-DediDeckFleetPortConflicts @(25565) @([pscustomobject]@{GameId='minecraft-java';Ports=@(25565)}) 'valheim').Count -eq 1) 'Minecraft TCP port reserved from other managed servers'
}finally{if(Test-Path -LiteralPath $base){Remove-Item -LiteralPath $base -Recurse -Force}}
Write-Host "Minecraft fixture checks passed: $script:passed"
