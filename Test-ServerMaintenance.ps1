# Only disposable files under a random temp directory. No real process or server access.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
. (Join-Path $PSScriptRoot 'ServerMaintenance-Core.ps1')
# The production core uses the real offline gate. Override only in this fixture process.
function Assert-TransferOffline {if($script:fixtureOnline){throw 'Fixture server running.'}}
$script:fixtureOnline=$false;$script:passed=0
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:passed++;Write-Host "PASS: $Message"}
function Expect-Throw([scriptblock]$Action,[string]$Message){$failed=$false;try{& $Action|Out-Null}catch{$failed=$true};Expect $failed $Message}
function Write-Fixture([string]$Path,[string]$Value='fixture'){
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path));[IO.File]::WriteAllText($Path,$Value)
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckRemovalTest_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $i=Join-Path $root 'Dedicated';$d=Join-Path $i 'Icarus';$s=Join-Path $root 'SteamCMD';$client=Join-Path $root 'NormalGame'
    $exe=Join-Path $i 'IcarusServer.exe';$ship=Join-Path $i 'Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe'
    $basePak=Join-Path $i 'Icarus\Content\Paks\pakchunk0-WindowsServer.pak'
    $active=Join-Path $i 'Icarus\Content\Paks\mods\Mod.pak';$disabled=Join-Path $d 'CompanionDisabledMods\Off.pak'
    $custom=Join-Path $i 'Icarus\Content\Paks\UnknownCustom.pak';$unknown=Join-Path $i 'personal.txt'
    $config=Join-Path $d 'Saved\Config\WindowsServer\ServerSettings.ini';$world=Join-Path $d 'Saved\PlayerData\DedicatedServer\Prospects\World.json'
    $log=Join-Path $d 'Saved\Logs\Server.log'
    $back=Join-Path $d 'CompanionBackups\Worlds_20261220_120000_000_abcd12'
    $backFile=Join-Path $back 'World.json';$unverified=Join-Path $d 'CompanionBackups\Unknown\do_not_remove.txt'
    $foreign=Join-Path $d 'CompanionBackups\Transfers\Mods_20261220_120000_000_abcdef12\transfer.json'
    $serverTransfer=Join-Path $d 'CompanionBackups\Transfers\Mods_20261220_120000_000_abcdef13'
    $clientFile=Join-Path $client 'client.pak';$steamFile=Join-Path $s 'steamcmd.exe'
    foreach($f in @($exe,$ship,$basePak,$active,$disabled,$custom,$unknown,$config,$world,$log,$backFile,$unverified,$clientFile,$steamFile)){Write-Fixture $f}
    $h=(Get-FileHash -LiteralPath $backFile -Algorithm SHA256).Hash
    Write-Fixture (Join-Path $back '_manifest.json') (ConvertTo-Json -InputObject @(@{file='World.json';sha256=$h}))
    Write-Fixture $foreign (@{Schema=1;Kind='Mods';Destination=$client;Files=@(@{Name='client.pak';Before=$h;After=$null})}|ConvertTo-Json -Depth 5)
    Write-Fixture (Join-Path $serverTransfer 'before\Mod.pak')
    $modHash=(Get-FileHash -LiteralPath (Join-Path $serverTransfer 'before\Mod.pak')).Hash
    Write-Fixture (Join-Path $serverTransfer 'transfer.json') (@{Schema=1;Kind='Mods';Destination=(Split-Path -Parent $active);Files=@(@{Name='Mod.pak';Before=$modHash;After=$null})}|ConvertTo-Json -Depth 5)
    $paths=@{Install=$i;Data=$d;Steam=$s;ProtectedRoots=@($client);ProtectedContainers=@($root)}
    $keep=@($active,$disabled,$custom,$unknown,$config,$world,$log,$backFile,$unverified,$foreign,$clientFile,$steamFile)
    $plan=Get-DediDeckMaintenancePlan @paths
    Expect ($plan.Phrase -ceq 'UNINSTALL ICARUS') 'Default uninstall typed confirmation'
    Expect (@($plan.Targets|Where-Object {$_.Category -ne 'Server binaries'}).Count -eq 0) 'Default preserves all data categories'
    foreach($f in $keep){Expect (Test-Path -LiteralPath $f) "Preview never changes $f"}
    Expect-Throw {Invoke-DediDeckMaintenance -Reviewed $plan -Confirmation 'wrong' @paths} 'Wrong confirmation refused'
    $script:fixtureOnline=$true
    Expect-Throw {Invoke-DediDeckMaintenance -Reviewed $plan -Confirmation $plan.Phrase @paths} 'Running server blocks removal'
    $script:fixtureOnline=$false
    [IO.File]::AppendAllText($basePak,'changed')
    Expect-Throw {Invoke-DediDeckMaintenance -Reviewed $plan -Confirmation $plan.Phrase @paths} 'Stale plan refused before staging'
    Expect (Test-Path -LiteralPath $exe) 'Stale plan did not delete executable'
    $plan=Get-DediDeckMaintenancePlan @paths
    $forged=Get-DediDeckMaintenancePlan @paths;$forged.Targets[0].Path=$clientFile
    Expect-Throw {Invoke-DediDeckMaintenance -Reviewed $forged -Confirmation $forged.Phrase @paths} 'Injected target refused by reconstructed plan'
    Expect-Throw {Get-DediDeckMaintenancePlan -Install $client -Data $d -Steam $s -ProtectedRoots @($client)} 'Normal game root refused'
    Expect-Throw {Get-DediDeckMaintenancePlan -Install $i -Data (Join-Path $i 'Engine') -Steam $s} 'Unusual nested data root refused'
    Expect-Throw {Get-DediDeckMaintenancePlan -Install ([IO.Path]::GetPathRoot($root)) -Data $d -Steam $s} 'Drive root refused'
    $result=Invoke-DediDeckMaintenance -Reviewed $plan -Confirmation $plan.Phrase @paths
    Expect (!(Test-Path -LiteralPath $exe) -and !(Test-Path -LiteralPath $ship) -and !(Test-Path -LiteralPath $basePak)) 'Recognized binaries removed'
    foreach($f in $keep){Expect (Test-Path -LiteralPath $f) "Default uninstall preserved $f"}
    $wipe=Get-DediDeckMaintenancePlan @paths -Mode Wipe
    Expect ($wipe.Phrase -ceq 'DELETE ICARUS' -and $wipe.RemoveWorlds -and $wipe.RemoveBackups -and $wipe.RemoveMods -and $wipe.RemoveSettings) 'Wipe explicitly selects data categories'
    Expect (@($wipe.Targets|Where-Object {$_.Path -eq $back}).Count -eq 1) 'Verified server world backup included'
    Expect (@($wipe.Targets|Where-Object {$_.Path -eq $serverTransfer}).Count -eq 1) 'Verified server transfer included'
    Expect (@($wipe.Targets|Where-Object {$_.Path -eq (Split-Path -Parent $foreign)}).Count -eq 0) 'Client transfer excluded'
    [void](Invoke-DediDeckMaintenance -Reviewed $wipe -Confirmation $wipe.Phrase @paths)
    foreach($f in @($active,$disabled,$config,$world,$log,$backFile,(Join-Path $serverTransfer 'transfer.json'))){Expect (!(Test-Path -LiteralPath $f)) "Wipe removed identified $f"}
    foreach($f in @($custom,$unknown,$unverified,$foreign,$clientFile,$steamFile)){Expect (Test-Path -LiteralPath $f) "Wipe preserved unclassified/protected $f"}
    Expect (!(Get-ChildItem -LiteralPath $root -Recurse -Force|Where-Object Name -like '*.dedideck-removal-*')) 'Successful removal leaves no staging files'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host "PASS: $script:passed maintenance fixture checks."
