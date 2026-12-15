# Local synthetic advisory fixtures. No writes, network requests, server actions, or disk filling.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Intelligence-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$setup=[pscustomobject]@{Installed=$true;Configured=$true;WorldValid=$true}
$disk=[pscustomobject]@{Volumes=@([pscustomobject]@{Drive='C:\';FreeGiB=30.0});Complete=$true}
$backup='Backup manifest found: 12-15 12:00'
$r=Get-IntelligenceReport $setup 'SERVER STOPPED' $disk $backup $false $false 0 @() 40 0
Expect ($r.Severity -eq 'OK' -and $r.Body -match 'normal when you are not playing') 'Stopped is not an error'
Expect ($r.Body -match 'not been reverified' -and $r.Body -match 'do not guarantee') 'Backup presence and storage limitations stated'
Expect ($r.Body -match 'not armed') 'Schedule disabled correctly described'
$r=Get-IntelligenceReport $setup 'SERVER RUNNING' $disk $backup $true $false 0 @() 40 0
Expect ($r.Body -match 'another PC still needs a real test' -and $r.Body -match 'wait until the server is offline') 'Local readiness is not external connectivity; schedule is offline only'
$r=Get-IntelligenceReport $setup 'SERVER STARTING' $disk $backup $false $true 0 @() 40 0
Expect ($r.Severity -eq 'Unknown' -and $r.Body -match 'One offline backup is queued') 'Starting not ready; one-shot accurately described'
$r=Get-IntelligenceReport $null 'STATE UNVERIFIED' $null '' $false $false -1 @() ([double]::NaN) 0
Expect ($r.Severity -eq 'Unknown' -and $r.Unknown.Count -ge 5) 'Missing observations never all-clear'
$disk.Volumes[0].FreeGiB=2.0;$disk.Complete=$false
$r=Get-IntelligenceReport $setup 'SERVER STOPPED' $disk 'No completed offline backup found' $false $false 0 @() 95 0
Expect ($r.Severity -eq 'Warning' -and $r.Body -match 'low on space' -and $r.Body -match 'not known for all' -and $r.Body -match 'No completed offline backup' -and $r.Body -match 'nearly full') 'Known warnings survive partial observations'
$disk.Volumes[0].FreeGiB=[double]::PositiveInfinity;$disk.Complete=$true
$r=Get-IntelligenceReport $setup 'SERVER STOPPED' $disk $backup $false $false 0 @() 50 0
Expect ($r.Severity -eq 'Unknown' -and $r.Body -match 'storage reading is unavailable') 'Invalid disk reading not rated OK'
$setup.Installed=$false;$setup.Configured=$false;$setup.WorldValid=$false
$r=Get-IntelligenceReport $setup 'SERVER STOPPED' $null '' $false $false
Expect ($r.Issues.Count -eq 3) 'Missing installation, settings and world identified'
$setup.Installed=$true;$setup.Configured=$true;$setup.WorldValid=$true
$tail="LogNet: Error: failed to bind: secret-address`nLogPak: Error: failed to mount example.pak`nLogCore: Fatal error: out of memory`nLogFile: Error: permission denied secret-path`nLogFile: Error: disk full"
$h=@(Get-IntelligenceLogHints $tail)
Expect ($h.Count -eq 5) 'Five conservative error categories'
Expect (($h -join ' ') -notmatch 'secret-address|secret-path|example\.pak') 'No raw log data in guidance'
Expect (@(Get-IntelligenceLogHints 'Log: Info: failed to bind while simulating').Count -eq 0) 'Informational lines ignored'
$r=Get-IntelligenceReport $setup 'SERVER RUNNING' $null $backup $false $false 5 $h 50 70
Expect ($r.Severity -eq 'Warning' -and $r.Body -match 'may be old or repeated' -and $r.Body -match 'high for at least a minute') 'Historical errors and sustained CPU described cautiously'
$d=Get-IntelligenceDiskSnapshot @('','not a path')
Expect (!$d.Complete -and $d.Unknown -eq 2) 'Invalid drive paths do not probe network or report healthy'
Write-Host "Intelligence tests passed: $script:passed"
