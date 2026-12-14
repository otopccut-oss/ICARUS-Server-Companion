# Windows PowerShell 5.1; fixtures only. Never queries a real server or touches real worlds.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Automation-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
function Expect-Throw([scriptblock]$Action,[string]$Message){$failed=$false;try{& $Action|Out-Null}catch{$failed=$true};Expect $failed $Message}
foreach($f in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){$tokens=$null;$errors=$null;[void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors);Expect ($errors.Count -eq 0) ('Parse '+$f.Name+': '+($errors.Message -join '; '))}
$now=Get-Date
Expect ((Get-AutoBackupDecision $false $now $now $false $false) -eq 'Disabled') 'Opt-in required'
Expect ((Get-AutoBackupDecision $true $now $now.AddMinutes(1) $false $false) -eq 'Waiting') 'Not before due'
Expect ((Get-AutoBackupDecision $true $now $now $true $false) -eq 'Deferred') 'Busy defers'
Expect ((Get-AutoBackupDecision $true $now $now $false $true) -eq 'Deferred') 'Running server always defers'
Expect ((Get-AutoBackupDecision $true $now $now $false $false) -eq 'Ready') 'Offline and due'
[byte[]]$info=@(255,255,255,255,73,17)+[Text.Encoding]::UTF8.GetBytes("Fixture`0Map`0icarus`0ICARUS`0")+@(0,0,2,8,0,100,119,0,1)+[Text.Encoding]::ASCII.GetBytes("1`0")
$i=Read-AutoQuery $info 'Info';Expect ($i.Count -eq 2 -and $i.Max -eq 8 -and $i.Game -eq 'ICARUS') 'Steam info count parsed'
[byte[]]$players=@(255,255,255,255,68,2,0)+[Text.Encoding]::UTF8.GetBytes("Alice`0")+@(0,0,0,0,0,0,0,0,1)+[Text.Encoding]::UTF8.GetBytes("Bob`0")+@(0,0,0,0,0,0,0,0)
$p=Read-AutoQuery $players 'Players';Expect ($p.Count -eq 2 -and $p.Names[0] -eq 'Alice' -and $p.Names[1] -eq 'Bob') 'Steam player names parsed'
Expect-Throw {Read-AutoQuery ([byte[]]@(255,255,255,255,73)) 'Info'} 'Truncated info rejected'
Expect-Throw {Read-AutoQuery ([byte[]]@(254,255,255,255,73,0)) 'Info'} 'Unsupported split response rejected'
Expect-Throw {Read-AutoQuery ([byte[]]@(255,255,255,255,68,1,0,65)) 'Players'} 'Truncated names rejected'
$script:fixtureOnline=$false
function Get-ServerProcesses {if($script:fixtureOnline){return 'fixture running'}}
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusAutoTest_'+[guid]::NewGuid().ToString('N'))
try{
    $worlds=Join-Path $root 'Prospects';$backups=Join-Path $root 'Backups';New-Item -ItemType Directory -Path $worlds -Force|Out-Null
    $file=Join-Path $worlds 'Fixture.json';[IO.File]::WriteAllText($file,'{"fixture":1}')
    $hash=(Get-FileHash -LiteralPath $file).Hash
    $script:fixtureOnline=$true
    Expect-Throw {New-CappedAutoBackup $worlds $backups 2 1MB} 'Worker refuses online backup'
    Expect (!(Test-Path -LiteralPath $backups)) 'No backup destination created while online'
    $script:fixtureOnline=$false
    Expect-Throw {New-CappedAutoBackup $worlds $backups 2 1} 'Storage cap enforced'
    $dest=New-CappedAutoBackup $worlds $backups 1 1MB
    Expect ((Get-FileHash -LiteralPath (Join-Path $dest 'Fixture.json')).Hash -eq $hash) 'Copied bytes verified'
    $manifest=Get-Content -LiteralPath (Join-Path $dest '_manifest.json') -Raw|ConvertFrom-Json
    Expect ($manifest.sha256 -eq $hash) 'Compatible manifest'
    Expect-Throw {New-CappedAutoBackup $worlds $backups 1 1MB} 'Copy cap pauses rather than deleting'
    Expect (Test-Path -LiteralPath $dest) 'Previous backup retained'
    Expect ((Get-FileHash -LiteralPath $file).Hash -eq $hash) 'World never modified'
    Expect-Throw {New-CappedAutoBackup $worlds (Join-Path $worlds 'Nested') 1 1MB} 'Nested backup destination rejected'
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
Write-Host "Passed $script:passed assertions."
