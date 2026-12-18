# Offline fixture tests: no server launch, socket, backup, config or process writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Startup-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$t=Get-Date;$path='C:\Fixture\Server';$port=27015
$s=New-StartupMilestones $t $path $port
Expect ($s.Stage -eq 2 -and $s.State -eq 'Waiting') 'Backup/preflight and launcher accepted, not a fixed load percentage'
$wrapper=[pscustomobject]@{Key='1:100';Start=$t;IsWorker=$false}
$worker=[pscustomobject]@{Key='2:100';Start=($t.AddSeconds(1));IsWorker=$true}
$oldWorker=[pscustomobject]@{Key='3:50';Start=$t.AddMinutes(-1);IsWorker=$true}
Update-StartupMilestones $s $wrapper $true $true $true $false ($t.AddSeconds(5)) $path $port
Expect ($s.Stage -eq 2 -and $s.State -eq 'Waiting') 'Wrapper alone or unrelated readiness cannot complete the gauge'
Update-StartupMilestones $s $oldWorker $true $true $true $false ($t.AddSeconds(6)) $path $port
Expect ($s.Stage -eq 2) 'Prior launch cannot advance milestones'
Update-StartupMilestones $s $worker $true $false $false $false ($t.AddSeconds(10)) $path $port
Expect ($s.Stage -eq 3 -and $s.State -eq 'Waiting') 'Current worker identified'
Update-StartupMilestones $s $worker $true $true $false $false ($t.AddSeconds(20)) $path $port
Expect ($s.Stage -eq 4 -and $s.State -eq 'Waiting') 'Owned local query port is not readiness'
Update-StartupMilestones $s $worker $true $false $false $false ($t.AddSeconds(181)) $path $port
Expect ($s.Stage -eq 4 -and $s.State -eq 'Unconfirmed') 'Slow server remains unverified; observed milestone retained'
Update-StartupMilestones $s $worker $true $true $true $false ($t.AddSeconds(190)) $path $port
Expect ($s.Stage -eq 5 -and $s.State -eq 'Ready') 'Late verified ICARUS discovery completes gauge'
Expect ((Get-StartupMilestoneText $s ($t.AddSeconds(190))).Title -match 'local discovery') 'Ready wording limits claim to discovery'
Update-StartupMilestones $s $null $false $false $false $false ($t.AddSeconds(195)) $path $port
Expect ($s.State -eq 'Cancelled') 'Completed panel is dismissed if the server exits'
$s=New-StartupMilestones $t $path $port
Update-StartupMilestones $s $null $false $false $false $false ($t.AddSeconds(29)) $path $port
Expect ($s.State -eq 'Waiting') 'Allows normal process startup window'
Update-StartupMilestones $s $null $false $false $false $false ($t.AddSeconds(31)) $path $port
Expect ($s.State -eq 'Exited' -and $s.Stage -lt 5) 'No process after startup window never reports ready'
$s=New-StartupMilestones $t $path $port
Update-StartupMilestones $s $worker $true $true $true $true ($t.AddSeconds(20)) $path $port
Expect ($s.State -eq 'Cancelled') 'Stop wins over readiness'
$s=New-StartupMilestones $t $path $port
Update-StartupMilestones $s $worker $true $true $true $false ($t.AddSeconds(20)) $path 27016
Expect ($s.State -eq 'Cancelled') 'Changed query context invalidates current launch'
$s=New-StartupMilestones $t $path $port
Update-StartupMilestones $s $worker $true $true $false $false ($t.AddSeconds(20)) $path $port
$replacement=[pscustomobject]@{Key='4:200';Start=($t.AddSeconds(21));IsWorker=$true}
Update-StartupMilestones $s $replacement $true $false $false $false ($t.AddSeconds(22)) $path $port
Expect ($s.Stage -eq 3 -and $s.Key -eq $replacement.Key) 'Replacement worker does not inherit prior socket milestone'
Write-Host "Passed $script:passed startup checks."
