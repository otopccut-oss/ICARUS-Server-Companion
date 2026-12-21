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
$nested=@'
Steam Console Client
"2089300"
{
  "common" { "name" "ICARUS Dedicated Server" "description" "braces { } inside text" }
  "depots"
  {
    "2089301" { "manifests" { "public" { "gid" "9999" } } }
    "branches"
    {
      "experimental" { "buildid" "99999" "nested" { "buildid" "666" } }
      "public" { "buildid" "123456" "meta" { "buildid" "000" } }
    }
  }
}
Steam>quit
'@
Expect ((Get-PublicBuild $nested) -eq '123456') 'Nested depot and branch scopes parsed'
Expect (!(Get-PublicBuild ($nested.Replace('"2089300"','"1149460"')))) 'Wrong app rejected'
Expect (!(Get-PublicBuild ($nested.Replace('"buildid" "123456"','"buildid" "123456" "buildid" "999"')))) 'Duplicate public build ID rejected'
Expect (!(Get-PublicBuild ($nested.Substring(0,$nested.LastIndexOf('}'))))) 'Incomplete root metadata rejected'
Expect ((Get-SteamMetadataDiagnostic '' '' 0 $true) -match '120 seconds') 'Timeout diagnostic'
Expect ((Get-SteamMetadataDiagnostic 'FAILED to connect' '' 1 $false) -match 'connectivity') 'Network diagnostic'
Expect ((Get-SteamMetadataDiagnostic 'Login failed' '' 1 $false) -match 'anonymous login') 'Login diagnostic'
Expect ((Get-SteamMetadataDiagnostic '' '' 7 $false) -match 'code 7') 'Exit code diagnostic'
Expect ((Get-SteamBuildSummary ([pscustomobject]@{Installed='123';Public=$null;Client=$null;Diagnostic='Steam unavailable.'})) -match 'Installed server: 123') 'Local installed build retained if remote check fails'
Expect (Test-SteamInstallSuccessLine "Success! App '2089300' fully installed.") 'Steam success for dedicated server'
Expect (Test-SteamInstallSuccessLine "Success! App '2089300' already up to date.") 'Steam up-to-date success'
Expect (Test-SteamInstallSuccessLine "Success! App '896660' fully installed." '896660') 'Valheim install success'
Expect (Test-SteamInstallSuccessLine "Success! App '4129620' fully installed." '4129620') 'Windrose install success'
Expect (!(Test-SteamInstallSuccessLine "Success! App '896660' fully installed." '4129620')) 'Valheim success cannot confirm Windrose'
Expect (!(Test-SteamInstallSuccessLine "Success! App '2089300' fully installed." '896660')) 'ICARUS success cannot confirm Valheim'
Expect (!(Test-SteamInstallSuccessLine "Success! App '1149460' fully installed.")) 'Wrong app success does not confirm server'
Expect (!(Test-SteamInstallSuccessLine "ERROR! Failed to install app '2089300'")) 'Failure is not success'
Expect (Test-SteamInstallRetry 7 $false 1) 'One retry after SteamCMD exit 7'
Expect (Test-SteamInstallRetry 8 $true 1) 'One retry after explicit missing configuration'
Expect (!(Test-SteamInstallRetry 7 $false 2)) 'Never retry more than once'
Expect (!(Test-SteamInstallRetry 5 $false 1)) 'Unrelated failure is reported'
Expect (!(Test-SteamInstallRetry 0 $false 1)) 'Exit zero alone does not justify retry or prove success' 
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
