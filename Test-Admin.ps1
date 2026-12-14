# Windows PowerShell 5.1; fixtures only, no network or live server writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Admin-Core.ps1')
$script:passed=0
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:passed++;Write-Host "PASS: $Message"}
foreach($f in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){$tokens=$null;$errors=$null;[void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tokens,[ref]$errors);Expect ($errors.Count -eq 0) ('Parse '+$f.Name+': '+($errors.Message -join '; '))}
$sample=@'
"2089300"
{
 "depots"
 {
  "branches"
  {
   "experimental" { "buildid" "888" }
   "public" { "buildid" "12345" "timeupdated" "100" }
  }
 }
}
'@
Expect ((Get-PublicBuild $sample) -eq '12345') 'Public branch selected, not experimental'
Expect (!(Get-PublicBuild '"branches" { "experimental" { "buildid" "888" } }')) 'Missing public metadata is unknown'
Expect ((Get-BuildStatus '12345' '12345') -like 'Matches*') 'Equal public and installed IDs'
Expect ((Get-BuildStatus '12345' '12346') -like 'Different*') 'Different IDs reported without assuming update direction'
Expect ((Get-BuildStatus $null '12346') -like 'Unknown*') 'Missing manifest is unknown'
$p=New-AdminPolicy -1 300 $false
Expect ($p.ShutdownIfNotJoinedFor -eq '-1.000000' -and $p.ShutdownIfEmptyFor -eq '300.000000') 'Independent timers use invariant formatting'
Expect ($p.AllowNonAdminsToDeleteProspects -eq 'False') 'Deletion remains admin-only'
foreach($bad in @('NaN','Infinity','-2','604801','2.5','abc')){$threw=$false;try{[void](Convert-AdminSeconds $bad)}catch{$threw=$true};Expect $threw ('Reject '+$bad)}
$cfg=@{ShutdownIfNotJoinedFor='120.000000';ShutdownIfEmptyFor='600.000000';AllowNonAdminsToLaunchProspects='True'}
$q=Get-SavedAdminPolicy $cfg $false;Expect ($q.ShutdownIfNotJoinedFor -eq '120.000000' -and $q.ShutdownIfEmptyFor -eq '600.000000' -and $q.AllowNonAdminsToLaunchProspects -eq 'True') 'Basic save preserves advanced timers and permissions'
$q=Get-SavedAdminPolicy $cfg $true;Expect ($q.ShutdownIfNotJoinedFor -eq '-1.000000' -and $q.ShutdownIfEmptyFor -eq '-1.000000') 'Changing basic keep-world toggle resets both timers'
$profile=[pscustomobject]@{schema=1;kind='IcarusCompanionPolicy';notJoined='-1';empty='120';allowLaunch=$true;JoinPassword='not copied'}
$q=Read-AdminPolicy $profile;Expect (!$q.ContainsKey('JoinPassword') -and $q.AllowNonAdminsToLaunchProspects -eq 'True') 'Import allowlist excludes secrets'
$profile.allowLaunch='False';$threw=$false;try{[void](Read-AdminPolicy $profile)}catch{$threw=$true};Expect $threw 'Reject string instead of Boolean'
Expect (@(Get-AdminHealthFlags $true 59 2 50 0).Count -eq 0) 'Transient CPU spike no warning'
Expect (@(Get-AdminHealthFlags $true 60 12 4 5).Count -eq 4) 'Four advisory thresholds'
Expect (@(Get-AdminHealthFlags $false 0 0 -1 -1).Count -eq 0) 'Unknown metrics do not generate false warning'
$report=New-CommunityReport $true 28 $true 'secret-value' $false 0 1
Expect ($report -notmatch 'secret-value' -and $report -match 'Installed server build: Unknown') 'Non-numeric build rejected from report'
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('IcarusAdminTest_'+[guid]::NewGuid().ToString('N'))
try{
    New-Item -ItemType Directory -Path (Join-Path $tmp 'steamapps') -Force|Out-Null
    $manifest=Join-Path $tmp 'steamapps\appmanifest_2089300.acf'
    [IO.File]::WriteAllText($manifest,"`"AppState`"`n{`n`"appid`" `"2089300`"`n`"StateFlags`" `"4`"`n`"buildid`" `"12345`"`n}")
    Expect ((Get-InstalledBuild $tmp '2089300') -eq '12345') 'Installed build fixture'
    Expect (!(Get-InstalledBuild $tmp '1149460')) 'No guessed client manifest'
    $good=@{SessionName='Fixture';JoinPassword='join1';AdminPassword='admin2';MaxPlayers='8';ShutdownIfEmptyFor='-1';LoadProspect='';ResumeProspect='True'}
    Expect (@(Get-AdminValidation $good $tmp @(17777,27015)).Count -eq 0) 'Valid configuration fixture'
    $good.AdminPassword='join1';$good.LoadProspect='missing';$bad=@(Get-AdminValidation $good $tmp @(17777,17777));Expect ($bad.Count -eq 3 -and ($bad -join ' ') -notmatch 'join1') 'Validation catches issues without echoing credentials'
}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Recurse -Force}}
Write-Host "Passed $script:passed checks."
