# Temporary fixtures only; no actual server paths, credentials, or game state.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Dashboard-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
foreach($f in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){$tokens=$null;$errors=$null;[void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors);Expect ($errors.Count -eq 0) ('Parse '+$f.Name+': '+($errors.Message -join '; '))}
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusDashTest_'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
try{
    $log=Join-Path $root 'sample.log'
    [IO.File]::WriteAllText($log,"first`nsecond`nthird",(New-Object Text.UTF8Encoding($false)))
    Expect ((Get-BoundedLogTail $log 1024 2) -eq "second`r`nthird") 'Last two lines, not full log'
    $text=('x'*2000)+"`nalpha`nbeta";[IO.File]::WriteAllText($log,$text)
    Expect ((Get-BoundedLogTail $log 1024 250) -eq "alpha`r`nbeta") 'Large file reads bounded tail; partial first line omitted'
    [IO.File]::WriteAllText($log,('x'*3000));Expect ((Get-BoundedLogTail $log 1024 250) -eq '') 'No complete line within preview window'
    [IO.File]::WriteAllText($log,'');Expect ((Get-BoundedLogTail $log) -eq '') 'Empty log'
    $failed=$false;try{Get-BoundedLogTail $log 1 10|Out-Null}catch{$failed=$true};Expect $failed 'Reject invalid read limit'
    Expect ($null -eq (Get-DashboardBackupInfo $root)) 'No backup is not verified'
    $partial=Join-Path $root 'Worlds_test.partial';New-Item -ItemType Directory -Path $partial|Out-Null;[IO.File]::WriteAllText((Join-Path $partial '_manifest.json'),'[]')
    Expect ($null -eq (Get-DashboardBackupInfo $root)) 'Partial backup ignored'
    $complete=Join-Path $root 'Worlds_complete';New-Item -ItemType Directory -Path $complete|Out-Null
    Expect ($null -eq (Get-DashboardBackupInfo $root)) 'Directory without manifest ignored'
    [IO.File]::WriteAllText((Join-Path $complete '_manifest.json'),'[]');Expect ($null -ne (Get-DashboardBackupInfo $root)) 'Completed manifest presence detected, not reverified'
    $exe=Join-Path $root 'server.exe';$cfg=Join-Path $root 'settings.ini'
    $checks=Get-SetupChecks $exe $cfg $root '' '' '' ''
    Expect (!$checks.Installed -and !$checks.Configured -and $checks.WorldValid) 'Missing install/settings; lobby allowed'
    [IO.File]::WriteAllText($exe,'');[IO.File]::WriteAllText($cfg,'');$checks=Get-SetupChecks $exe $cfg $root 'Test' 'join' 'admin' 'missing'
    Expect ($checks.Installed -and $checks.Configured -and !$checks.WorldValid) 'Basic configuration, missing world'
    [IO.File]::WriteAllText((Join-Path $root 'world.json'),'{}');$checks=Get-SetupChecks $exe $cfg $root 'Test' 'join' 'admin' 'world'
    Expect ($checks.Installed -and $checks.Configured -and $checks.WorldValid) 'World exists'
    $checks=Get-SetupChecks $exe $cfg $root 'Test' 'same' 'same' '..\outside'
    Expect (!$checks.Configured -and !$checks.WorldValid) 'Reject identical passwords and path-like prospect'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host "Dashboard tests passed: $script:passed"
