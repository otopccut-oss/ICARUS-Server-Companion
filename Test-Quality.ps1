# Isolated state/plan/LAN fixtures. No powercfg, network traffic, or real profile writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Quality-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
Expect ((Get-QualityServerState $false $false $false $false $false $false $false) -eq 'SERVER STOPPED') 'Offline red state'
Expect ((Get-QualityServerState $false $false $true $false $false $false $false) -eq 'SERVER STARTING') 'Startup before process'
Expect ((Get-QualityServerState $true $true $true $false $false $false $false) -eq 'SERVER STARTING') 'Process launch is not readiness'
Expect ((Get-QualityServerState $true $true $false $false $false $false $false) -eq 'PROCESS UP / QUERY UNKNOWN') 'Unconfirmed query stays yellow'
Expect ((Get-QualityServerState $true $true $true $false $false $false $true) -eq 'SERVER RUNNING') 'Verified local query is running'
Expect ((Get-QualityServerState $true $true $false $true $false $false $true) -eq 'SHUTTING DOWN') 'Shutdown overrides ready reply'
Expect ((Get-QualityServerState $true $false $false $false $false $false $true) -eq 'STATE UNVERIFIED') 'Ambiguous process never shown ready'
Expect ((Get-QualityServerState $false $false $false $false $true $false $false) -eq 'INSTALLING / UPDATING') 'Install status'
Expect ((Get-QualityServerState $false $false $false $false $false $true $false) -eq 'RECOVERY PENDING') 'Recovery status'
Expect ((Get-QualityStateBrush 'SERVER RUNNING') -eq 'StatusGreen') 'Running green'
Expect ((Get-QualityStateBrush 'SERVER STOPPED') -eq 'StatusRed') 'Stopped red'
Expect ((Get-QualityStateBrush 'SHUTTING DOWN') -eq 'StatusYellow') 'Stopping yellow'
Expect ((Get-QualityStateBrush 'PROCESS UP / QUERY UNKNOWN') -eq 'StatusYellow') 'Unknown yellow'
$when=Get-Date;$server=[pscustomobject]@{Key='2:100'}
$bound=[pscustomobject]@{Key='2:100';Install='C:\Fixture';Port=27015;Bound=$true;Ready=$false;At=$when}
Expect (Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27015 $when) 'Owned socket observation valid'
Expect (!(Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27015 $when -RequireReady)) 'Socket without discovery never means ready'
$bound.Ready=$true
Expect (Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27015 $when -RequireReady) 'Current query response is ready'
Expect (!(Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27015 ($when.AddSeconds(46)) -RequireReady)) 'Stale sample refused'
Expect (!(Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27016 $when -RequireReady)) 'Wrong port refused'
$server.Key='3:200'
Expect (!(Test-CompanionReadinessSample $bound $server 'C:\Fixture' 27015 $when -RequireReady)) 'Different process cannot inherit readiness' 
$text=@'
Power Scheme GUID: 381b4222-f694-41f0-9685-ff5bb260df2e (Balanced) *
Power Scheme GUID: 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c (High performance)
Power Scheme GUID: e9a42b02-d5df-448d-aa00-03f14749eb61 (Ultimate performance)
Power Scheme GUID: 12345678-1234-1234-1234-123456789abc (Custom (OEM))
Power Scheme GUID: 8C5E7FDA-E8BF-4A96-9A85-A6E23A8C635C (Duplicate)
'@
$p=@(ConvertFrom-PowerPlanList $text)
Expect ($p.Count -eq 4) 'Installed/custom plans parsed; duplicate IDs ignored'
Expect ($p[0].Active -and !$p[1].Active) 'Active marker parsed'
Expect ($p[3].Name -eq 'Custom (OEM)') 'Nested parentheses preserved'
Expect ((Select-MaximumPowerPlan $p).Id -eq $p[2].Id) 'Ultimate plan preferred if installed'
Expect ((Select-MaximumPowerPlan @($p[0],$p[1])).Id -eq $p[1].Id) 'High performance fallback'
Expect (!(Select-MaximumPowerPlan @($p[0],$p[3]))) 'No guessed maximum profile or new plan'
Expect ((Get-PowerRestoreDecision 'b' 'a' 'b') -eq 'Restore') 'Restore only when owned selection active'
Expect ((Get-PowerRestoreDecision 'a' 'a' 'b') -eq 'AlreadyRestored') 'Already restored needs no write'
Expect ((Get-PowerRestoreDecision 'c' 'a' 'b') -eq 'ExternalChange') 'Manual external change protected'
Expect ((Get-PowerRestoreDecision '' 'a' 'b') -eq 'Unknown') 'Unknown current plan never overwritten'
$b=@([pscustomobject]@{Id='adapter1';IPs='192.168.1.10';Gateway='192.168.1.1'})
$c=@([pscustomobject]@{Id='adapter1';Name='Ethernet';IPs='192.168.1.20';Gateway='192.168.1.1';Dhcp=$true})
Expect (@(Compare-CompanionLanSnapshot $b $c).Count -eq 1) 'Known adapter changed IPv4'
Expect ((@(Compare-CompanionLanSnapshot $b $c)[0]).Old -eq '192.168.1.10') 'Prior address reported'
$c[0].IPs='192.168.1.10';Expect (@(Compare-CompanionLanSnapshot $b $c).Count -eq 0) 'Same address no warning'
$c[0].Gateway='192.168.1.254';Expect (@(Compare-CompanionLanSnapshot $b $c).Count -eq 1) 'Gateway change detected'
$c[0].Id='other';Expect (@(Compare-CompanionLanSnapshot $b $c).Count -eq 0) 'New adapter not confused with old'
Expect (@(Compare-CompanionLanSnapshot $b @()).Count -eq 0) 'Disconnected adapter not reported as address change'
Write-Host "Passed $script:passed checks. No power plan, network, or server settings changed."
