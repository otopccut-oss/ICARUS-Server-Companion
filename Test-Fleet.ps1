# Windows fixture checks. No server launches, external downloads or file mutations.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Fleet-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
. (Join-Path $PSScriptRoot 'Windrose-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
function Expect-Throw([scriptblock]$action,[string]$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Expect $failed $message}
$base=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckFleetFixture_'+[guid]::NewGuid().ToString('N'))
$v=(Get-DediDeckGameContext 'valheim' $base).StorageRoot
$w=(Get-DediDeckGameContext 'windrose' $base).StorageRoot
$b=(Get-DediDeckGameContext 'minecraft-bedrock' $base).StorageRoot
$j=(Get-DediDeckGameContext 'minecraft-java' $base).StorageRoot
Expect (!(Test-DediDeckPathOverlap $b $j)) 'Minecraft editions separate'
Expect-Throw {Assert-DediDeckIcarusReservedPaths @($b) $base} 'ICARUS cannot use Bedrock root'
$i=(Get-DediDeckGameContext 'icarus' $base).StorageRoot
Expect (!(Test-DediDeckPathOverlap $v $w)) 'Independent storage roots'
Expect (Test-DediDeckPathOverlap $v (Join-Path $v 'Worlds')) 'Nested path rejected'
Expect (Test-DediDeckPathOverlap (Join-Path $v 'Worlds') $v) 'Ancestor overlap detected in both directions'
Expect (Test-DediDeckPathOverlap $v ($v.ToUpperInvariant())) 'Case-insensitive equality'
Expect (!(Test-DediDeckPathOverlap $v ($v+'-other'))) 'Prefix alone does not overlap'
Assert-DediDeckIcarusReservedPaths @($i) $base
Expect-Throw {Assert-DediDeckIcarusReservedPaths @($v) $base} 'ICARUS cannot use Valheim root'
Expect-Throw {Assert-DediDeckIcarusReservedPaths @((Join-Path $w 'ServerData')) $base} 'ICARUS cannot use a nested Windrose path'
Expect-Throw {Assert-DediDeckIcarusReservedPaths @($base) $base} 'ICARUS cannot use parent of game roots'
$claims=@([pscustomobject]@{GameId='icarus';Ports=@(17777,27015)},[pscustomobject]@{GameId='valheim';Ports=@(2456,2457)})
Expect (@(Get-DediDeckFleetPortConflicts @(2456) $claims 'windrose').Count -eq 1) 'Cross-game port collision'
Expect (@(Get-DediDeckFleetPortConflicts @(2456,2457) $claims 'valheim').Count -eq 0) 'Same-game reservation ignored'
Expect (@(Get-DediDeckFleetPortConflicts @(7777) $claims 'windrose').Count -eq 0) 'Distinct port permitted'
Expect (!(Test-DediDeckFleetWorkspaceBusy @{Identity=@{Pid=123};Ready=$true})) 'Healthy Valheim is not a transition'
Expect (Test-DediDeckFleetWorkspaceActive @{Identity=@{Pid=123};Ready=$true}) 'Active session prevents closing manager'
Expect (Test-DediDeckFleetWorkspaceBusy @{Job='fixture'}) 'Backup serialization'
Expect (Test-DediDeckFleetWorkspaceBusy @{Worker='fixture'}) 'Installer serialization'
Expect (Test-DediDeckFleetWorkspaceBusy @{StopRequested=$true}) 'Shutdown serialization'
Expect (Test-DediDeckFleetWorkspaceBusy @{LaunchAt=[DateTime]::UtcNow}) 'Windrose startup serialization'
Expect (!(Test-DediDeckFleetWorkspaceBusy @{LaunchAt=[DateTime]::UtcNow.AddMinutes(-2)})) 'Established Windrose session does not serialize ordinary operations'
Expect (!(Test-DediDeckFleetWorkspaceActive @{})) 'Idle workspace can close'
$script:mock=@()
function Get-Process {param([string[]]$Name,$ErrorAction)foreach($n in $Name){if($n -in $script:mock){[pscustomobject]@{ProcessName=$n}}}}
$script:mock=@('IcarusServer','WindroseServer');Assert-ValheimOffline;Expect $true 'Valheim offline operation with other games active'
$script:mock=@('IcarusServer','valheim_server');Assert-WindroseOffline;Expect $true 'Windrose offline operation with other games active'
Expect-Throw {Assert-ValheimOffline} 'Valheim still blocks its own running process'
$script:mock=@('WindroseServer');Expect-Throw {Assert-WindroseOffline} 'Windrose still blocks its own running process'
$script:mock=@('steamcmd');Expect-Throw {Assert-ValheimOffline} 'Valheim blocks external SteamCMD'
Expect-Throw {Assert-WindroseOffline} 'Windrose blocks external SteamCMD'
# Pure registry fixture: no WPF windows or timers created.
. (Join-Path $PSScriptRoot 'Fleet-UI.ps1')
$script:dedideckFleet['valheim']=[pscustomobject]@{Tag=@{Identity=@{Pid=123};Ready=$true}}
Expect (!(Get-DediDeckFleetTransition 'windrose')) 'Online Valheim does not block Windrose'
Expect (Test-DediDeckFleetBlocksClose) 'Active Valheim prevents full exit'
$script:dedideckFleet['windrose']=[pscustomobject]@{Tag=@{Job='fixture'}}
Expect ((Get-DediDeckFleetTransition 'valheim') -ceq 'windrose') 'Windrose backup blocks Valheim transition'
Expect-Throw {Assert-DediDeckFleetTransition 'icarus'} 'Windrose backup blocks ICARUS mutation'
$script:dedideckFleet.Clear()
$script:dedideckFleet['minecraft-bedrock']=[pscustomobject]@{Tag=@{Identity=@{Pid=555};Ready=$true}}
Expect (Test-DediDeckFleetBlocksClose) 'Active Bedrock prevents manager exit'
Expect (!(Get-DediDeckFleetTransition 'minecraft-java')) 'Healthy Bedrock does not block Java'
$script:dedideckFleet.Clear()
Expect (!(Test-DediDeckFleetBlocksClose)) 'Empty fleet permits exit'
Expect (!(Test-Path -LiteralPath $base)) 'No fixture directories created'
Write-Host "Fleet fixture checks passed: $script:passed"
