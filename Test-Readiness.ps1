# Pure functions; safe to run without ICARUS, no CIM queries or state changes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Readiness-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
foreach($case in @(
 @{C=4;R=32;M='Combined';S=2},@{C=6;R=16;M='Combined';S=1},@{C=8;R=32;M='Combined';S=0},
 @{C=20;R=32;M='Combined';S=0},@{C=8;R=8;M='Combined';S=2},@{C=8;R=16;M='Combined';S=1},
 @{C=7;R=64;M='Combined';S=1},@{C=8;R=31.9;M='Combined';S=1},
 @{C=4;R=16;M='ServerOnly';S=1},@{C=6;R=16;M='ServerOnly';S=0},@{C=2;R=16;M='ServerOnly';S=2},@{C=8;R=4;M='ServerOnly';S=2}
)){
 $r=Get-HardwareReadiness $case.C $case.R $case.M
 Expect ($r.Complete -and $r.Severity -eq $case.S) ("{0} cores / {1} GiB / {2}" -f $case.C,$case.R,$case.M)
}
$r=Get-HardwareReadiness 0 0;Expect (!$r.Complete -and $r.Status -eq 'Assessment incomplete') 'Unknown inventory is not a pass or high-risk guess'
$r=Get-HardwareReadiness 4 0;Expect (!$r.Complete -and $r.Severity -eq 2) 'Known CPU warning survives missing RAM'
$r=Get-HardwareReadiness 8 ([double]::NaN);Expect (!$r.Complete) 'NaN memory unknown'
$r=Get-HardwareReadiness 8 ([double]::PositiveInfinity);Expect (!$r.Complete) 'Infinite memory unknown'
$r=Get-HardwareReadiness 8 32 'ServerOnly';Expect ($r.Status -eq 'Monitor under real server load') 'No invented server minimum pass'
$t=Get-ReadinessLiveAdvice 1 16 60 4 'Combined';Expect ($t -match 'Low available memory' -and $t -match 'Sustained high server CPU' -and $t -match 'Less than 5 GiB' -and $t -match 'FPS cap') 'Resource warnings and combined guidance'
$t=Get-ReadinessLiveAdvice -1 -1 0 -1 'ServerOnly';Expect ($t -match 'unknown' -and $t -notmatch 'Low available memory|Sustained high server CPU|Less than 5 GiB|GPU-bound') 'Unknown readings no false warnings'
$t=Get-ReadinessLiveAdvice 6 32 59 50 'Combined';Expect ($t -notmatch 'Low available memory|Sustained high server CPU|Less than 5 GiB') 'Normal sample no pressure warnings'
$t=Get-ReadinessLiveAdvice 3 64 0 50 'ServerOnly';Expect ($t -match 'Low available memory') 'Relative memory pressure'
$t=Get-ReadinessLiveAdvice 5 4 0 50 'ServerOnly';Expect ($t -match 'unknown') 'Invalid available reading unknown'
Write-Host "$script:passed readiness assertions passed." -ForegroundColor Green
