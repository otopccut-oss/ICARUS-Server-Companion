# Isolated catalogue/context tests. No Steam, real server, live paths or networking.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){
    if(!$condition){throw "FAIL: $message"}
    $script:passed++;Write-Host "PASS: $message"
}
function Expect-Throw([scriptblock]$action,[string]$message){
    $failed=$false;try{& $action | Out-Null}catch{$failed=$true};Expect $failed $message
}

# Exact Windows path round trip, including spaces, separate drives, singleton and empty lists.
$pathFixtures=@('C:\Icarus Server','D:\My Saves','C:\Users\Fixture\SteamCMD')
$roundTrip=@(ConvertFrom-DediDeckProtectedPathJson (ConvertTo-DediDeckProtectedPathJson $pathFixtures))
Expect ($roundTrip.Count -eq 3 -and ($roundTrip -join '|') -ceq ($pathFixtures -join '|')) 'Protected paths survive JSON handoff separately'
Expect (@(ConvertFrom-DediDeckProtectedPathJson (ConvertTo-DediDeckProtectedPathJson @())).Count -eq 0) 'Empty protected-path list'
Expect (@(ConvertFrom-DediDeckProtectedPathJson (ConvertTo-DediDeckProtectedPathJson @($pathFixtures[0]))).Count -eq 1) 'Singleton protected-path list'
Expect-Throw {ConvertFrom-DediDeckProtectedPathJson '{"Paths":[12]}'} 'Invalid protected-path element fails closed'
$games=@(Get-DediDeckGameCatalog)
Expect ($games.Count -eq 5) 'Five built-in games'
Expect (@($games.Id | Select-Object -Unique).Count -eq 5) 'Stable, unique game IDs'
Expect (@($games | Where-Object {$_.CanManage}).Count -eq 5) 'Five implemented game contexts'
Expect ((Get-DediDeckGame 'icarus').SteamAppId -eq 2089300) 'ICARUS server app ID unchanged'
Expect ((Get-DediDeckGame 'valheim').SteamAppId -eq 896660) 'Valheim dedicated server metadata'
Expect ((Get-DediDeckGame 'windrose').SteamAppId -eq 5129620) 'Windrose dedicated server metadata'
Expect ((Get-DediDeckGame 'valheim').CanManage -and (Get-DediDeckGame 'windrose').CanManage) 'Both experimental adapters available'
$edited=Get-DediDeckGame 'windrose';$edited.CanManage=$false
Expect (((Get-DediDeckGame 'windrose').CanManage)) 'UI-mutated descriptor cannot change built-in availability'
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckGameCatalog_'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $root)
try{
    $legacy=Join-Path $root 'IcarusServerCompanion'
    [void](New-Item -ItemType Directory -Path $legacy)
    $profile=Join-Path $legacy 'profile.json'
    $fixture='{"Install":"C:\\fixture-server","Data":"D:\\fixture-data","Steam":"C:\\fixture-steam"}'
    [IO.File]::WriteAllText($profile,$fixture)
    $before=(Get-FileHash -LiteralPath $profile).Hash
    $a=Get-DediDeckManageableContext -Id 'icarus' -LocalAppData $root
    $b=Get-DediDeckManageableContext -Id 'valheim' -LocalAppData $root
    $c=Get-DediDeckManageableContext -Id 'windrose' -LocalAppData $root
    $d=Get-DediDeckManageableContext -Id 'minecraft-java' -LocalAppData $root
    $e=Get-DediDeckManageableContext -Id 'minecraft-bedrock' -LocalAppData $root
    Expect ($e.StorageRoot -ceq (Join-Path $root 'DediDeck\Games\minecraft-bedrock') -and $e.SteamAppId -eq 0) 'Bedrock is separate from Java and Steam'
    Expect ($d.StorageRoot -ceq (Join-Path $root 'DediDeck\Games\minecraft-java') -and $d.SteamAppId -eq 0) 'Minecraft uses its own directory without Steam'
    Expect ($a.GameId -ceq 'icarus' -and $a.Adapter -ceq 'icarus-legacy' -and $a.CanManage) 'Legacy adapter is reachable only via supported ID'
    Expect ($a.StorageRoot -ceq $legacy -and $a.ProfilePath -ceq $profile) 'Exact legacy profile location retained'
    Expect ($a.DefaultInstall -ceq (Join-Path $legacy 'Server') -and $a.DefaultData -ceq (Join-Path $legacy 'ServerData') -and $a.DefaultSteam -ceq (Join-Path $legacy 'SteamCMD')) 'Exact legacy defaults retained'
    Expect ($b.StorageRoot -ceq (Join-Path $root 'DediDeck\Games\valheim')) 'Valheim active context path isolated'
    Expect ($c.StorageRoot -ceq (Join-Path $root 'DediDeck\Games\windrose')) 'Windrose active path isolated'
    Expect (@(@($a,$b,$c,$d,$e).ProfilePath | Select-Object -Unique).Count -eq 5) 'Profiles do not collide'
    Expect (@(@($a,$b,$c,$d,$e).DefaultData | Select-Object -Unique).Count -eq 5) 'Data paths do not collide'
    Expect (@(@($a,$b,$c,$d,$e).DefaultInstall | Select-Object -Unique).Count -eq 5) 'Install paths do not collide'
    foreach($id in @('unknown','..','../icarus','ICARUS','valheim/../icarus')){
        Expect-Throw {Get-DediDeckManageableContext -Id $id -LocalAppData $root} "Blocked inactive or invalid game: $id"
    }
    Expect-Throw {Get-DediDeckGameContext -Id 'icarus' -LocalAppData 'relative-path'} 'Relative application data path refused'
    Expect (!(Test-Path -LiteralPath (Join-Path $root 'DediDeck'))) 'Context calculation creates no future game folders'
    Expect (!(Test-Path -LiteralPath $a.DefaultData) -and !(Test-Path -LiteralPath $a.DefaultInstall)) 'Context calculation creates no legacy server folders'
    Expect ((Get-FileHash -LiteralPath $profile).Hash -eq $before) 'Existing custom ICARUS profile untouched'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host "PASS: $script:passed game catalogue and context checks."
