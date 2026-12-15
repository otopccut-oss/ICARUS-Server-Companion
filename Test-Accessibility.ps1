# Isolated preferences/occupancy fixtures. No server queries or real profile changes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Accessibility-Core.ps1')
. (Join-Path $PSScriptRoot 'Locale-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$d=New-CompanionAppearance
Expect ($d.Language -eq 'en' -and $d.Scale -eq 100 -and !$d.Chosen -and !$d.HighContrast) 'Safe defaults'
$v=ConvertTo-CompanionAppearance ([pscustomobject]@{Language='../bad';Scale=999;HighContrast='true';Chosen=$true})
Expect ($v.Language -eq 'en' -and $v.Scale -eq 100 -and !$v.HighContrast -and !$v.Chosen) 'Reject unsafe preferences'
$v=ConvertTo-CompanionAppearance ([pscustomobject]@{Language='af';Scale=175;HighContrast=$true;Chosen=$true})
Expect ($v.Language -eq 'af' -and $v.Scale -eq 100 -and $v.HighContrast -and $v.Chosen) 'Legacy zoom ignored; language and contrast retained'
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusAppearanceTest_'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $root|Out-Null
try{
    $file=Join-Path $root 'appearance.json';Save-CompanionAppearance $file $v
    $got=Read-CompanionAppearance $file;Expect ($got.Language -eq 'af' -and $got.Scale -eq 100 -and $got.Chosen) 'Preference round trip'
    [IO.File]::WriteAllText($file,'{"Language":"de","Scale":150,"HighContrast":true,"Chosen":true}')
    $legacy=Read-CompanionAppearance $file;Expect ($legacy.Language -eq 'de' -and $legacy.Scale -eq 100 -and $legacy.HighContrast -and $legacy.Chosen) 'Existing zoom preference safely ignored'
    Save-CompanionAppearance $file $d;Expect ((Read-CompanionAppearance $file).Scale -eq 100) 'Atomic replacement'
    Set-Content -LiteralPath $file -Value 'bad json';Expect ((Read-CompanionAppearance $file).Language -eq 'en') 'Corrupt file fallback'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
foreach($code in @('af','de','es','fr')){$script:companionLocale=Get-CompanionLocale $code;Expect ((Get-CompanionText 'Settings') -ne 'Settings') ('Preview resource '+$code);Expect ((Get-CompanionText 'Fixture untranslated') -eq 'Fixture untranslated') 'English fallback'}
$script:companionLocale=Get-CompanionLocale 'en';Expect ((Get-CompanionText 'Settings') -eq 'Settings') 'English restored'
$now=Get-Date
Expect ((Get-StopOccupancyText $null $now) -match 'unavailable') 'Missing query warns'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=3;At=$now}) $now) -match '3 connected') 'Occupied server warns'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;At=$now}) $now) -match 'zero connected') 'Zero still cautions'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;At=$now.AddSeconds(-11)}) $now) -match 'unavailable') 'Stale zero not trusted'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=-1;At=$now}) $now) -match 'unavailable') 'Invalid count not trusted'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;PlayerCount=1;At=$now}) $now) -match '1 connected') 'Player-list count overrides zero info count'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=2;PlayerCount=0;At=$now}) $now) -match '2 connected') 'Positive info count retained despite zero player-list count'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;PlayerCount=0;At=$now}) $now) -match '^WARNING:.*players may still be connected') 'Both zero still warn'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;PlayerCount=$null;At=$now}) $now) -match '^WARNING:.*unavailable') 'Missing player-list warns'
Expect ((Get-StopOccupancyText ([pscustomobject]@{Count=0;PlayerCount=3;At=$now.AddSeconds(-11)}) $now) -match 'unavailable') 'Stale positive is not trusted'
$source=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Companion.ps1') -Raw -Encoding UTF8
Expect ($source.Contains('Get-AutoPlayerSample $script:install $script:savedPorts[1]') -and !$source.Contains('Get-AutoPlayerSample $script:install $script:savedPorts[1] -InfoOnly')) 'Stop requests both counts'
Write-Host "Passed $script:passed checks. No server actions or real preference writes."
