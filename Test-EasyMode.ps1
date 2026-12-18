# Disposable local preference fixtures and read-only guide checks; no game/server/network actions.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Easy-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusEasyTest_'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try{
    $file=Join-Path $root 'ui-mode.json'
    Expect ((Read-CompanionMode $file) -ceq 'Advanced') 'Missing preference keeps Advanced Mode'
    Expect (!(Test-Path -LiteralPath $file)) 'Reading missing preference makes no file'
    Save-CompanionMode $file 'Easy'
    Expect ((Read-CompanionMode $file) -ceq 'Easy') 'Easy preference round trip'
    Save-CompanionMode $file 'Advanced'
    Expect ((Read-CompanionMode $file) -ceq 'Advanced') 'Advanced preference round trip'
    $failed=$false;try{Save-CompanionMode $file 'unexpected'}catch{$failed=$true}
    Expect ($failed -and (Read-CompanionMode $file) -ceq 'Advanced') 'Invalid preference rejected without overwrite'
    Set-Content -LiteralPath $file -Value '{invalid'
    Expect ((Read-CompanionMode $file) -ceq 'Advanced') 'Malformed preference falls back safely'
    Set-Content -LiteralPath $file -Value '{"Mode":"easy"}'
    Expect ((Read-CompanionMode $file) -ceq 'Advanced') 'Noncanonical preference rejected'
    $steps=@(Get-EasySetupSteps)
    Expect ($steps.Count -eq 8) 'Eight guide steps, including optional mods'
    Expect (($steps.Page -join '|') -ceq 'Performance|Install|Worlds|Settings|Backups / Help|Playit|Mods|Dashboard') 'All guide destinations defined'
    Expect ((Get-EasyRecommendedStep $null) -eq 1) 'Unavailable checks suggest installation review'
    $check=[pscustomobject]@{Installed=$false;Configured=$false;WorldValid=$true}
    Expect ((Get-EasyRecommendedStep $check) -eq 1) 'Missing install first'
    $check.Installed=$true;$check.WorldValid=$false
    Expect ((Get-EasyRecommendedStep $check) -eq 2) 'Missing selected world next'
    $check.WorldValid=$true
    Expect ((Get-EasyRecommendedStep $check) -eq 3) 'Missing settings next'
    $check.Configured=$true
    Expect ((Get-EasyRecommendedStep $check) -eq 7) 'Basic checks suggest start, not a remote-ready claim'
    Expect ((Get-EasyReadinessText $check 'SERVER STOPPED') -match 'still need verification') 'Basic checks never claim remote readiness'
    Expect ((Get-EasyReadinessText $null 'SERVER STOPPED') -match 'unavailable') 'Unknown checks explicitly labelled'
    Expect ((Get-EasyReadinessText $check 'SERVER RUNNING') -match 'real player join') 'Green still requires gameplay test'
    Expect ((Get-EasyReadinessText $check 'SHUTTING DOWN') -match 'changing or unverified') 'Transitional status not ready'
    $i=[pscustomobject]@{Cpu='Test hybrid';Physical=20;Logical=28;InstalledGiB=32}
    $t=[pscustomobject]@{Hybrid=$true;Physical=20;Logical=28;FastCores=8;EfficientCores=12}
    $support=[pscustomobject]@{Supported=$true}
    $h=Get-EasyHardware $i $t $support 100
    Expect ($h.Cores -eq '20' -and $h.Threads -eq '28' -and $h.CoreTypes -match '8 performance cores.*12 efficiency cores') 'Verified hybrid split and inventory'
    Expect ($h.ServerOnly.Complete -and $h.Combined.Complete -and $h.Combined.Severity -eq 0) 'Independent assessments for both uses'
    Expect ((Get-EasySuggestedPlayers $h Combined) -eq 4) 'Conservative starting player suggestion'
    $support.Supported=$false;$h=Get-EasyHardware $i $t $support -1
    Expect ($h.CoreTypes -match 'could not be verified') 'Unsupported hybrid does not invent P/E split'
    $i.Physical=4;$i.Logical=8;$i.InstalledGiB=8;$t.Hybrid=$false;$t.Physical=4
    $h=Get-EasyHardware $i $t $support 2
    Expect ($h.ServerOnly.Severity -eq 1 -and $h.Combined.Severity -eq 2) 'Weak PC assessed differently for server-only and gaming'
    Expect ($h.CoreTypes -match 'No separate') 'Conventional processor not labelled as deficient'
    Expect ($h.Disk -match 'Very little') 'Low disk warning'
    Expect ((Get-EasySuggestedPlayers $h Combined) -eq 2) 'Caution suggests a smaller starting group'
    $h=Get-EasyHardware $null $null $null -1
    Expect (!$h.Combined.Complete -and $h.Combined.Label -eq 'Not enough information' -and $h.Cores -eq 'Unknown') 'Missing inventory not rated healthy'
    $i.InstalledGiB=[double]::PositiveInfinity;$h=Get-EasyHardware $i $null $null ([double]::NaN)
    Expect ($h.Ram -eq 'Unknown' -and $h.Disk -match 'not checked') 'Invalid memory and storage stay unknown'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host "Easy Mode tests passed: $script:passed"
