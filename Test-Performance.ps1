# Safe tests: synthetic masks, recovery policy, read-only hardware enumeration. No server launches or affinity writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Performance-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
function Expect-Error([scriptblock]$action,[string]$message){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Expect $caught $message}
foreach($f in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){$tokens=$null;$errors=$null;[void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors);Expect ($errors.Count -eq 0) ('Parse '+$f.Name+': '+($errors.Message -join '; '))}
# Interleaved logical IDs, so no reliance on P-core-first ordering.
$cores=@(
    [pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]1},
    [pscustomobject]@{Group=0;EfficiencyClass=2;Mask=[long]10},
    [pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]4},
    [pscustomobject]@{Group=0;EfficiencyClass=2;Mask=[long]48}
)
$t=Get-CpuProfiles $cores
Expect ($t.All -eq 63 -and $t.Physical -eq 4 -and $t.Logical -eq 6) 'Total physical/logical inventory'
Expect ($t.Fast -eq 58 -and $t.Efficient -eq 5) 'Efficiency class classification independent of logical ID order'
Expect ($t.Balanced -eq 15 -and $t.Gaming -eq 5) 'Balanced uses full core sibling masks; Gaming only efficient cores'
Expect ((Get-ProfileMask $t 'Balanced' 63) -eq 15) 'Balanced selection'
Expect ((Get-ProfileMask $t 'Gaming Priority' 63) -eq 5) 'Gaming selection'
Expect ((Get-ProfileMask $t 'Default' 10) -eq 10) 'Default preserves original restriction'
Expect-Error {Get-ProfileMask $t 'Balanced' 5} 'Never expand external affinity restriction'
Expect-Error {Get-ProfileMask $t 'Unknown' 63} 'Unknown profile rejected'
Expect ((Get-BitCount ([long]::MinValue)) -eq 1) 'High bit count'
Expect ((Get-BitCount ([long]-1)) -eq 64) '64-bit count'
$uniform=Get-CpuProfiles @([pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]3})
Expect (!$uniform.Hybrid -and $uniform.Gaming -eq 0) 'Homogeneous CPU has no hybrid profiles'
Expect-Error {Get-ProfileMask $uniform 'Gaming Priority' 3} 'Homogeneous profile fails safely'
Expect ((Get-CpuSchedulingSupport $t @('GenuineIntel')).Supported) 'Supported Intel hybrid enables optional optimization'
Expect (!(Get-CpuSchedulingSupport $uniform @('GenuineIntel')).Supported) 'Conventional Intel disables optimization'
Expect (!(Get-CpuSchedulingSupport $uniform @('AuthenticAMD')).Supported) 'Conventional AMD disables optimization'
Expect (!(Get-CpuSchedulingSupport $t @('AuthenticAMD')).Supported) 'Unvalidated AMD hybrid remains on default'
Expect (!(Get-CpuSchedulingSupport $t @()).Supported) 'Unknown manufacturer disables optimization'
Expect (!(Get-CpuSchedulingSupport $t @('GenuineIntel','AuthenticAMD')).Supported) 'Ambiguous manufacturer disables optimization'
Expect (!(Get-CpuSchedulingSupport $null @('GenuineIntel')).Supported) 'Unknown topology disables optimization'
$small=Get-CpuProfiles @($cores[0],$cores[1])
Expect (!(Get-CpuSchedulingSupport $small @('GenuineIntel')).Supported) 'Too few cores for safe profiles disables optimization'
Expect-Error {Get-CpuProfiles @([pscustomobject]@{Group=1;EfficiencyClass=0;Mask=[long]1})} 'Unsupported group rejected'
Expect-Error {Get-CpuProfiles @($cores[0],$cores[0])} 'Overlapping masks rejected'
Expect-Error {Get-CpuProfiles @()} 'Empty topology rejected'
Expect ((Get-RecoveryDecision $true $false $true $true 1 0 $true) -eq 'Schedule') 'Verified abnormal exit schedules'
Expect ((Get-RecoveryDecision $true $false $true $true -1 1 $true) -eq 'Schedule') 'Second attempt allowed'
Expect ((Get-RecoveryDecision $true $false $true $true 1 2 $true) -eq 'Limit') 'Restart cap enforced'
Expect ((Get-RecoveryDecision $true $false $true $true 0 0 $true) -eq 'NoRestart') 'Normal exit never restarted'
Expect ((Get-RecoveryDecision $true $true $true $true 1 0 $true) -eq 'NoRestart') 'Intentional stop never restarted'
Expect ((Get-RecoveryDecision $false $false $true $true 1 0 $true) -eq 'NoRestart') 'Opt-in required'
Expect ((Get-RecoveryDecision $true $false $false $true 1 0 $true) -eq 'NoRestart') 'Unverified process never restarted'
Expect ((Get-RecoveryDecision $true $false $true $false 1 0 $true) -eq 'NoRestart') 'Unknown exit code never restarted'
Expect ((Get-RecoveryDecision $true $false $true $true 1 0 $false) -eq 'NoRestart') 'Changed configuration never restarted'
try{$native=Get-CpuProfiles @(Get-CompanionTopology);Write-Host "Native topology: $($native.Physical) cores, $($native.Logical) logical, hybrid=$($native.Hybrid)"}catch{Write-Warning ('Native topology unavailable (profiles disabled): '+$_.Exception.Message)}
Write-Host "$script:passed assertions passed. No process affinity or server state changed." -ForegroundColor Green
