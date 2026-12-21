# Disposable Windows fixtures; no native executable starts, downloads or real configuration writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Windrose-Core.ps1')
$script:passed=0;$script:mockProcesses=@()
function Get-Process {param([string[]]$Name,$Id,$ErrorAction)foreach($n in @($Name)){if($script:mockProcesses -contains $n){[pscustomobject]@{ProcessName=$n}}}}
function Get-ServerProcesses {if($script:mockProcesses -contains 'IcarusServer'){[pscustomobject]@{ProcessName='IcarusServer'}}}
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:passed++;Write-Host "PASS: $Message"}
function Expect-Throw([scriptblock]$Action,[string]$Message){$failed=$false;try{& $Action|Out-Null}catch{$failed=$true};Expect $failed $Message}
function Write-Fixture([string]$Path,$Content){[void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path));[IO.File]::WriteAllText($Path,[string]$Content,(New-Object Text.UTF8Encoding($false)))}
$base=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckWindroseTest_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($base)
try{
    $p=Get-WindroseLayout $base
    $legacy=Get-DediDeckGameContext 'icarus' $base;$valheim=Get-DediDeckGameContext 'valheim' $base
    Write-Fixture $legacy.ProfilePath 'legacy fixture';Write-Fixture $valheim.ProfilePath 'valheim fixture'
    $legacyHash=(Get-FileHash -LiteralPath $legacy.ProfilePath).Hash;$valheimHash=(Get-FileHash -LiteralPath $valheim.ProfilePath).Hash
    Assert-WindroseLayout $p @($legacy.StorageRoot)
    Expect (!(Test-Path -LiteralPath $p.Root)) 'Layout has no writes'
    Expect ($p.Data -ceq (Join-Path $p.Install 'R5\Saved')) 'Native save directory is inside isolated install'
    Expect-Throw {Assert-WindroseLayout $p @($p.Install)} 'Overlapping protected path refused'
    $fake=Get-WindroseLayout $base;$fake.Data=$legacy.StorageRoot
    Expect-Throw {Assert-WindroseLayout $fake} 'Forged layout refused'
    Expect (!(Read-WindroseConfig $p)) 'No invented first-start native JSON'
    Expect (!(Test-WindroseInstalled $p)) 'Not installed before files exist'
    Expect (!(Test-WindroseHasBackupData $p)) 'Fresh install requires no save backup'
    [void][IO.Directory]::CreateDirectory($p.Data)
    Expect (Test-WindroseHasBackupData $p) 'Existing save folder requires normal backup preflight'
    [IO.Directory]::Delete($p.Data)
    foreach($exe in @($p.Exe,$p.Shipping,$p.Launcher)){Write-Fixture $exe 'fixture only'}
    Expect (Test-WindroseInstalled $p) 'All official launcher/server paths required'
    Expect (!(Test-WindroseHasBackupData $p)) 'Installed binaries alone do not require save backup'
    foreach($name in @('WindroseServer','WindroseServer-Win64-Shipping','steamcmd')){
        $script:mockProcesses=@($name);Expect-Throw {Assert-WindroseOffline} "Offline blocked by $name"
    }
    foreach($name in @('valheim_server','IcarusServer')){
        $script:mockProcesses=@($name);Assert-WindroseOffline;Expect $true "Offline work allowed with $name"
    }
    $script:mockProcesses=@()
    $a='A'*32;$b='B'*32;$id='C'*32
    $doc=@{Version=1;DeploymentId='fixture';FutureTopLevel=@{Flag=$true};ServerDescription_Persistent=@{
        PersistentServerId=$id;InviteCode='AbC12345';IsPasswordProtected=$true;Password='FixturePass';ServerName='Fixture';WorldIslandId=$a;MaxPlayerCount=4
        UserSelectedRegion='EU';UseDirectConnection=$false;DirectConnectionServerPort=7777;CanLaunchMultipleServerInstances=$false;FutureSetting=@{Keep=123};P2pProxyAddress='0.0.0.0'
    }}
    Write-Fixture $p.Config (ConvertTo-Json -InputObject $doc -Depth 8)
    Expect (Test-WindroseHasBackupData $p) 'Existing config requires backup'
    $c=Read-WindroseConfig $p
    Expect ($c.Settings.PersistentServerId -ceq $id -and $c.Settings.InviteCode -ceq 'AbC12345') 'Native identities loaded'
    Write-Fixture $p.RootConfig '{}'
    Expect-Throw {Read-WindroseConfig $p} 'Conflicting root and R5 config refused'
    [IO.File]::Delete($p.RootConfig)
    $worldRoot=Join-Path $p.Data 'SaveProfiles\Default\RocksDB_v2_Backups\0.10.0\Worlds'
    $world=Join-Path $worldRoot $b;$meta=Join-Path $world 'WorldDescription.json'
    Write-Fixture $meta (ConvertTo-Json -InputObject @{Version=1;WorldDescription=@{IslandId=$b;WorldName='Fixture island';WorldPresetType='Medium'}} -Depth 6)
    Write-Fixture (Join-Path $world 'database.fixture') 'world bytes'
    $metaHash=(Get-FileHash -LiteralPath $meta).Hash
    Expect (@(Get-WindroseWorlds $p).Count -eq 1) 'One verified offline world metadata record'
    $settings=[pscustomobject]@{Name='Crew Test';Password='NewFixture';Players=6;Region='SEA';Port=7788;Direct=$true;WorldId=$b}
    $s=ConvertTo-WindroseSettings $settings
    Expect ($s.Players -eq 6 -and $s.Direct) 'Validated server controls'
    $settings.Players=11;Expect-Throw {ConvertTo-WindroseSettings $settings} 'Unsupported player limit refused';$settings.Players=6
    $settings.Region='unknown';Expect-Throw {ConvertTo-WindroseSettings $settings} 'Invalid region refused';$settings.Region='SEA'
    $settings.Port=65536;Expect-Throw {ConvertTo-WindroseSettings $settings} 'Invalid port refused';$settings.Port=7788
    $settings.WorldId='..\other';Expect-Throw {ConvertTo-WindroseSettings $settings} 'Path injection rejected';$settings.WorldId=$b
    Expect-Throw {Save-WindroseConfig $p $settings ('0'*64)} 'Stale config edit refused'
    $script:mockProcesses=@('WindroseServer-Win64-Shipping')
    Expect-Throw {Save-WindroseConfig $p $settings $c.Hash} 'Live config edit refused'
    Expect-Throw {New-WindroseBackup $p} 'Live backup refused'
    $script:mockProcesses=@()
    $new=Save-WindroseConfig $p $settings $c.Hash
    Expect ($new.Settings.ServerName -ceq 'Crew Test' -and $new.Settings.WorldIslandId -ceq $b) 'Name and validated selected world saved'
    Expect ($new.Settings.InviteCode -ceq 'AbC12345' -and $new.Settings.PersistentServerId -ceq $id) 'Server identity and case-sensitive code unchanged'
    Expect ($new.Settings.FutureSetting.Keep -eq 123 -and $new.Document.FutureTopLevel.Flag) 'Unknown JSON properties preserved'
    Expect (@(Get-ChildItem -LiteralPath $p.Backups -File -Filter 'ConfigBefore_*.json').Count -eq 1) 'Original JSON recovery copy retained'
    Expect ((Get-FileHash -LiteralPath $meta).Hash -ceq $metaHash) 'No world metadata or database edit'
    $settings.Password='';$settings.Direct=$false;$settings.WorldId=''
    $new=Save-WindroseConfig $p $settings $new.Hash
    Expect (!$new.Settings.IsPasswordProtected -and $new.Settings.Password -ceq '' -and $new.Settings.WorldIslandId -ceq $b) 'Password protection consistent and current world preserved'
    $backup=New-WindroseBackup $p
    Expect (Test-Path -LiteralPath (Join-Path $backup '_manifest.json') -PathType Leaf) 'Completed verified archive manifest'
    $manifest=Get-Content -LiteralPath (Join-Path $backup '_manifest.json') -Raw|ConvertFrom-Json
    Expect ($manifest.Game -ceq 'windrose' -and @($manifest.Files).Count -eq 3) 'Manifest includes config and two save files, not server binaries'
    foreach($file in $manifest.Files){Expect ((Get-FileHash -LiteralPath (Join-Path $backup $file.File)).Hash -ceq $file.SHA256) "Backup verified: $($file.File)"}
    Expect (Test-WindroseInviteEvidence 'Invite Code: AbC12345' 'AbC12345') 'Exact invite milestone'
    Expect (!(Test-WindroseInviteEvidence 'Invite Code: abc12345' 'AbC12345')) 'Invite case must match'
    Expect (!(Test-WindroseInviteEvidence 'Server started' 'AbC12345')) 'Process alone not readiness'
    Expect (!(Test-WindroseInviteEvidence 'Invite Code: AbC123456' 'AbC12345')) 'No substring code evidence'
    $started=[DateTime]::UtcNow.AddMinutes(-1);$log=Join-Path $p.Logs 'fixture.log'
    Write-Fixture $log 'Invite Code: AbC12345'
    Expect ((Get-WindroseLogTail $p $started) -match 'Invite Code') 'Fresh session log detected'
    Expect ((Get-WindroseLogTail $p ([DateTime]::UtcNow.AddMinutes(1))) -ceq '') 'Old logs not accepted for a new session'
    Expect ((Get-FileHash -LiteralPath $legacy.ProfilePath).Hash -ceq $legacyHash -and (Get-FileHash -LiteralPath $valheim.ProfilePath).Hash -ceq $valheimHash) 'Original game settings untouched'
}finally{Remove-Item -LiteralPath $base -Recurse -Force}
Write-Host "PASS: $script:passed Windrose fixture checks."
