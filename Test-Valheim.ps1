# Disposable Windows-only fixtures. No live servers are launched, stopped or downloaded.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Native.ps1')
$script:passed=0;$script:fixtureOnline=$false
function Assert-ValheimOffline {if($script:fixtureOnline){throw 'Fixture server running.'}}
# Only this test process substitutes the normal-game process check.
function Get-Process {param($Name,$Id,$ErrorAction)if($Name -eq 'valheim'){return};throw 'Unexpected live process lookup in fixture.'}
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:passed++;Write-Host "PASS: $Message"}
function Expect-Throw([scriptblock]$Action,[string]$Message){$failed=$false;try{& $Action|Out-Null}catch{$failed=$true};Expect $failed $Message}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckValheimTest_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $layout=Get-ValheimLayout $root
    $legacy=Get-DediDeckGameContext -Id 'icarus' -LocalAppData $root
    [void][IO.Directory]::CreateDirectory($legacy.StorageRoot)
    [IO.File]::WriteAllText($legacy.ProfilePath,'legacy fixture')
    $original=(Get-FileHash -LiteralPath $legacy.ProfilePath).Hash
    Assert-ValheimLayout $layout @($legacy.StorageRoot)
    Expect (!(Test-Path -LiteralPath $layout.Root)) 'Context calculation is read-only'
    Expect-Throw {Assert-ValheimLayout $layout @($root)} 'Overlapping ICARUS/application roots refused'
    $forged=Get-ValheimLayout $root;$forged.Data=$legacy.StorageRoot
    Expect-Throw {Assert-ValheimLayout $forged} 'Forged data path refused'
    $s=New-ValheimSettings;$s.Name='Viking friends';$s.World='Test World';$s.Password='Secret_1234';$s.Port=2456
    $s=ConvertTo-ValheimSettings $s
    $saved=Save-ValheimProfile $layout $s
    Expect ((Get-Content -LiteralPath $layout.Profile -Raw) -notmatch 'Secret_1234') 'Saved password is not plaintext'
    $read=Read-ValheimProfile $layout
    Expect ($read.Name -ceq $s.Name -and $read.World -ceq $s.World -and $read.Password -ceq $s.Password -and $read.Port -eq 2456) 'Separate DPAPI settings roundtrip'
    $privateLog=Join-Path $layout.Logs 'fixture.log'
    $arg=@(Get-ValheimArguments $layout $read $privateLog)
    Expect ($arg[[array]::IndexOf($arg,'-savedir')+1] -ceq $layout.Data) 'Required isolated save argument'
    Expect ($arg[[array]::IndexOf($arg,'-public')+1] -ceq '0' -and '-crossplay' -notin $arg) 'Private and Steam-only by default'
    $read.Crossplay=$true;$read.Public=$true
    $arg=@(Get-ValheimArguments $layout $read $privateLog)
    Expect ('-crossplay' -in $arg -and $arg[[array]::IndexOf($arg,'-public')+1] -ceq '1') 'Explicit crossplay and public options'
    Expect-Throw {Get-ValheimArguments $layout $read (Join-Path $root 'outside.log')} 'Outside log path refused'
    foreach($bad in @('..','CON','C:\world','-port','world.json','../world')){
        $invalid=New-ValheimSettings;$invalid.World=$bad
        Expect-Throw {ConvertTo-ValheimSettings $invalid} "Unsafe world name refused: $bad"
    }
    $invalid=New-ValheimSettings;$invalid.Name='Server" -crossplay'
    Expect-Throw {ConvertTo-ValheimSettings $invalid} 'Quoted argument injection refused'
    $invalid=New-ValheimSettings;$invalid.Password='1234'
    Expect-Throw {ConvertTo-ValheimSettings $invalid} 'Short password refused'
    $invalid=New-ValheimSettings;$invalid.Port=65535
    Expect-Throw {ConvertTo-ValheimSettings $invalid} 'Port plus one must fit'
    $script:fixtureOnline=$true
    Expect-Throw {Save-ValheimProfile $layout $s} 'Online settings changes refused'
    Expect-Throw {New-ValheimBackup $layout} 'Online backup refused'
    $script:fixtureOnline=$false
    Expect (!(New-ValheimBackup $layout)) 'Empty data needs no backup'
    $source=Join-Path $root 'ClientWorlds';[void][IO.Directory]::CreateDirectory($source)
    $fwl=Join-Path $source 'FixtureWorld.fwl';$db=Join-Path $source 'FixtureWorld.db'
    [IO.File]::WriteAllText($fwl,'metadata fixture')
    Expect-Throw {Import-ValheimWorldPair $layout $fwl} 'Missing DB refused'
    [IO.File]::WriteAllText($db,'world fixture')
    $h1=(Get-FileHash -LiteralPath $fwl).Hash;$h2=(Get-FileHash -LiteralPath $db).Hash
    Expect ((Import-ValheimWorldPair $layout $fwl) -ceq 'FixtureWorld') 'Pair imports with no overwrite'
    Expect ('FixtureWorld' -in @(Get-ValheimWorldPairs $layout)) 'Existing complete world pair detected'
    $tf=Join-Path $layout.Data 'worlds_local\FixtureWorld.fwl';$td=Join-Path $layout.Data 'worlds_local\FixtureWorld.db'
    Expect ((Get-FileHash -LiteralPath $tf).Hash -eq $h1 -and (Get-FileHash -LiteralPath $td).Hash -eq $h2) 'Imported pair hash matches source'
    Expect-Throw {Import-ValheimWorldPair $layout $fwl} 'Existing world not overwritten'
    Expect ((Get-FileHash -LiteralPath $fwl).Hash -eq $h1 -and (Get-FileHash -LiteralPath $db).Hash -eq $h2) 'Client files unchanged'
    [IO.File]::WriteAllText((Join-Path $layout.Data 'adminlist.txt'),'test-admin')
    $backup=New-ValheimBackup $layout
    Expect (Test-Path -LiteralPath (Join-Path $backup '_manifest.json') -PathType Leaf) 'Backup includes completion manifest'
    $manifest=Get-Content -LiteralPath (Join-Path $backup '_manifest.json') -Raw|ConvertFrom-Json
    Expect ($manifest.Game -ceq 'valheim' -and @($manifest.Files).Count -eq 3) 'Backup includes both world files and permission list'
    foreach($entry in $manifest.Files){Expect ((Get-FileHash -LiteralPath (Join-Path $backup $entry.File)).Hash -eq $entry.SHA256) "Verified backup file: $($entry.File)"}
    Expect ((Get-FileHash -LiteralPath $legacy.ProfilePath).Hash -eq $original) 'ICARUS profile completely unchanged'
    Expect (Test-ValheimReadyLog '12/20/2026: Game server connected') 'Official readiness marker'
    Expect (!(Test-ValheimReadyLog 'Server process started')) 'Process existence is not readiness'
    $joinA='12/21/2026 10:10:01: Session "Fixture" with join code 001234 and IP 203.0.113.10:2456 is active with 0 player(s)'
    $joinB='Session "Fixture" with join code 987654 and IP 203.0.113.10:2456 is active with 1 player(s)'
    Expect ((Get-ValheimJoinCode $joinA) -ceq '001234') 'Native join code preserves leading zero'
    Expect ((Get-ValheimJoinCode ($joinA+"`r`n"+$joinB)) -ceq '987654') 'Latest native code wins'
    Expect ((Get-ValheimJoinCode 'Session "Fixture" registered with join code 765432') -ceq '765432') 'Registration message supported'
    Expect (!(Get-ValheimJoinCode 'Player chat: join code 123456')) 'Arbitrary chat is not an invite'
    Expect (!(Get-ValheimJoinCode 'Session "Fixture" with join code 1234567 and IP 203.0.113.10:2456')) 'Reject seven-digit codes'
    Expect (!(Get-ValheimJoinCode 'Session "Fixture" with join code 12345 and IP 203.0.113.10:2456')) 'Reject short codes'
    [void][IO.Directory]::CreateDirectory($layout.Logs)
    [IO.File]::WriteAllText($privateLog,'Game server connected')
    Expect ((Read-ValheimLogTail $privateLog).Contains('Game server connected')) 'Read bounded session log'
    Initialize-ValheimNative
    Expect ([DediDeckValheimNative]::Quote('a b') -ceq '"a b"') 'Native quoting preserves spaces'
    Expect ([DediDeckValheimNative]::Quote('C:\folder\') -ceq '"C:\folder\\"') 'Native quoting preserves trailing backslashes'
    Expect ([DediDeckValheimNative]::Quote('a"b') -ceq '"a\"b"') 'Native quoting escapes quotes'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host "PASS: $script:passed Valheim fixture checks."
