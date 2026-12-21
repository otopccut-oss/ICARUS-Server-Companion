# Loaded from Transfer-UI, using the same classic and native WPF adapter.
. (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
. (Join-Path $PSScriptRoot 'LocalModArchive-Core.ps1')
. (Join-Path $PSScriptRoot 'ModProfile-UI.ps1')
. (Join-Path $PSScriptRoot 'SimpleMods-UI.ps1')
function Get-DisabledModsFolder {
    $active=Get-ServerMods
    $disabled=Get-SafeTransferPath (Join-Path $script:data 'CompanionDisabledMods')
    Assert-ModCentreSeparate (Join-Path $script:install 'Icarus\Content\Paks') $disabled
    Assert-ModCentreSeparate $active $disabled
    Assert-ModCentreSeparate (Transfer-Backups) $disabled
    return $disabled
}
function Reset-ModCentre {
    if($modCentreStatus){$modCentreStatus.Text='Open Mod Centre to review the current enabled and disabled files.'}
}
function Refresh-ModCentre {
    if($modCentreStatus){
        try{
            $active=Get-ServerMods
            $count=@(Get-ChildItem -LiteralPath $active -File -ErrorAction SilentlyContinue|Where-Object Extension -eq '.pak').Count
            $modCentreStatus.Text="$count active top-level server PAK(s). Open Mod Centre for details."
        }catch{Reset-ModCentre}
    }
}
# Offline staged-file handoff (server, game or both).
function Invoke-ModCentreUI([string]$Action,[string]$StagedSource,[string]$StagedHash){
    if($Action -ne 'Import'){throw 'Open Mod Centre for individual mod actions.'}
    Show-SimpleModCentre $StagedSource $StagedHash
}
foreach($control in @($mods.Controls)){$control.Top+=240}
[void](Label $mods 'MOD CENTRE / ICARUS' 18 12 812 32 15 $gold)
[void](Label $mods 'Import ZIP or PAK, enable or disable mods, and copy them between your game and server.' 18 52 812 36 10 $muted)
[void](Button $mods 'Open Mod Centre - manage installed mods' 18 94 812 {Show-SimpleModCentre})
[void](Button $mods 'Browse ICARUS mods (website)' 18 150 398 {Start-Process 'https://www.nexusmods.com/icarus/mods/'})
[void](Button $mods 'Share / match mod profiles' 432 150 398 {Show-ModProfile $true})
$modCentreStatus=Label $mods 'Open Mod Centre to review the current enabled and disabled files.' 18 197 812 29 10 $muted
$mods.AutoScrollMinSize=New-Object Drawing.Size(842,750)
