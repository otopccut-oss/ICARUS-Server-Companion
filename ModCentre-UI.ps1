# Loaded from Transfer-UI, using the same classic and native WPF adapter.
. (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
function Get-DisabledModsFolder {
    $active=Get-ServerMods
    $disabled=Get-SafeTransferPath (Join-Path $script:data 'CompanionDisabledMods')
    Assert-ModCentreSeparate (Join-Path $script:install 'Icarus\Content\Paks') $disabled
    Assert-ModCentreSeparate $active $disabled
    Assert-ModCentreSeparate (Transfer-Backups) $disabled
    return $disabled
}
function Reset-ModCentre {
    $script:modCentreRows=@()
    if($modCentreList){$modCentreList.Items.Clear()}
    if($modCentreStatus){$modCentreStatus.Text='Click Refresh installed mods to scan the server library.'}
}
function Refresh-ModCentre {
    Reset-ModCentre
    $active=Get-ServerMods;$disabled=Get-DisabledModsFolder
    $script:modCentreRows=@(With-TransferCursor {Get-ModCentreInventory $active $disabled})
    foreach($m in $script:modCentreRows){
        [void]$modCentreList.Items.Add(('{0,-9} | {1} | {2:N1} MiB' -f $m.State,$m.Name,($m.Length/1MB)))
    }
    $enabled=@($script:modCentreRows|Where-Object State -eq 'Enabled').Count
    $inactive=@($script:modCentreRows|Where-Object State -eq 'Disabled').Count
    $modCentreStatus.Text="$enabled enabled, $inactive disabled. Select a mod or import a trusted local .pak."
    if($script:modCentreRows.Count -gt 0){$modCentreList.SelectedIndex=0}
}
function Invoke-ModCentreUI([string]$Action){
    Transfer-Ready
    $active=Get-ServerMods;$disabled=Get-DisabledModsFolder
    if($Action -eq 'Import'){
        $pick=New-Object Windows.Forms.OpenFileDialog;$pick.Filter='ICARUS mod package (*.pak)|*.pak';$pick.Multiselect=$false
        try{if($pick.ShowDialog() -ne 'OK'){return};$source=Get-SafeTransferPath $pick.FileName;$name=[IO.Path]::GetFileName($source);$expected=Get-TransferHash $source}finally{$pick.Dispose()}
    }else{
        $idx=$modCentreList.SelectedIndex
        if($idx -lt 0 -or $idx -ge $script:modCentreRows.Count){throw 'Refresh installed mods and select a mod first.'}
        $row=$script:modCentreRows[$idx];$source=$row.Path;$name=$row.Name;$expected=$row.Hash
    }
    $plan=New-ModCentrePlan $Action $name $source $active $disabled $expected
    $target=if($plan.Destination){$plan.Destination}else{$plan.RemoveFrom}
    if(!(Ask "$Action mod: $name ?`r`n`r`nFolder: $target`r`n`r`nThe game and server must stay closed. DediDeck backs up existing worlds and changed mod files. Mod-dependent worlds can be damaged by removing or changing mods. Only use packages you trust; compatibility is not checked. Proceed?")){return}
    Transfer-Ready
    [void](Backup)
    $backups=@(With-TransferCursor {Invoke-ModCentrePlan $plan (Transfer-Backups)})
    Log ('Mod Centre: '+$Action+' '+$name)
    Refresh-ModCentre
    Msg ("Mod action completed and verified. Recovery manifests are in the transfer backup folder.`r`n"+($backups -join "`r`n"))
}
# Shift the existing synchronization controls below the new local library.
foreach($control in @($mods.Controls)){$control.Top+=390}
[void](Label $mods 'MOD CENTRE / ICARUS' 18 12 812 32 15 $gold)
[void](Label $mods 'Manage installed server mods directly. Import local .pak files only; online browsing is not available yet.' 18 52 812 36 10 $muted)
[void](Button $mods 'Refresh installed mods' 18 100 258 {Refresh-ModCentre})
[void](Button $mods 'Import local .pak' 292 100 258 {Invoke-ModCentreUI 'Import'})
[void](Button $mods 'Open disabled library' 566 100 264 {Transfer-Ready;Open-Folder (Get-DisabledModsFolder)})
$modCentreStatus=Label $mods 'Click Refresh installed mods to scan the server library.' 18 147 812 29 10 $muted
$modCentreList=New-Object Windows.Forms.ListBox;$modCentreList.SetBounds(18,180,812,110);$modCentreList.BackColor=$panel;$modCentreList.ForeColor=$ink;$modCentreList.HorizontalScrollbar=$true;$mods.Controls.Add($modCentreList)
$script:modCentreRows=@()
[void](Button $mods 'Enable selected' 18 300 258 {Invoke-ModCentreUI 'Enable'})
[void](Button $mods 'Disable selected' 292 300 258 {Invoke-ModCentreUI 'Disable'})
[void](Button $mods 'Remove (backup first)' 566 300 264 {Invoke-ModCentreUI 'Remove'})
[void](Button $mods 'Restore disabled backup' 18 345 398 {Restore-Transfer 'Mods' (Get-DisabledModsFolder);Refresh-ModCentre})
[void](Button $mods 'Open transfer backups' 432 345 398 {Open-Folder (Transfer-Backups)})
$mods.AutoScrollMinSize=New-Object Drawing.Size(842,840)
