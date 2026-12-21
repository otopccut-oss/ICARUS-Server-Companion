# One maintenance launcher on the existing Install page. The existing SteamCMD
# install/update/repair engine remains the only installer.
. (Join-Path $PSScriptRoot 'ServerMaintenance-Core.ps1')
if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}

function Get-MaintenanceAppliedPaths {
    # Reject edited-but-unapplied fields instead of acting on surprising paths.
    if((Normalize $installField.Text) -ne $script:install -or (Normalize $dataField.Text) -ne $script:data -or (Normalize $steamField.Text) -ne $script:steam){throw 'Apply or revert the edited installation paths before maintenance.'}
    if(!$script:profileReady -or $script:dedideckActiveGame.GameId -cne 'icarus'){throw 'No supported applied server context.'}
    $roots=@($PSScriptRoot,$env:windir,(Join-Path $env:LOCALAPPDATA 'Icarus'),(Join-Path $env:LOCALAPPDATA 'DediDeck\Games'))
    $roots+=@(Find-ClientInstall)
    if($clientInstallField -and $clientInstallField.Text.Trim()){$roots+=(Normalize ($clientInstallField.Text.Trim()))}
    $containers=@($homeDir,$env:USERPROFILE,$env:LOCALAPPDATA,$env:APPDATA,$env:ProgramData,$env:ProgramFiles,${env:ProgramFiles(x86)})
    @{Install=$script:install;Data=$script:data;Steam=$script:steam;ProtectedRoots=@($roots|Where-Object {$_}|Select-Object -Unique);ProtectedContainers=@($containers|Where-Object {$_}|Select-Object -Unique)}
}
function Assert-MaintenanceReady {
    if($script:stopPending -or $script:recoveryDue -or $script:recovering){throw 'Wait until shutdown or recovery has fully completed before maintenance.'}
    Assert-Idle;Assert-TransferOffline
    if($script:updateJob){throw 'Wait for the DediDeck updater to finish.'}
}
function Set-MaintenanceInvalid($Window){
    if(!$Window -or !$Window.Tag -or $Window.Tag.Busy){return}
    $state=$Window.Tag;$state.Plan=$null
    $Window.FindName('Confirmation').Clear();$Window.FindName('Confirmation').IsEnabled=$false
    $Window.FindName('Execute').IsEnabled=$false
    $Window.FindName('ConfirmationLabel').Text='Preview again to obtain the required confirmation phrase.'
    $Window.FindName('PlanSummary').Text='Options changed. Preview required.'
    $Window.FindName('PlanDetails').Text='No reviewed removal plan is active.'
    $Window.FindName('Status').Text='No files changed.'
}
function Update-MaintenanceChoices($Window){
    if(!$Window.Tag -or $Window.Tag.Busy -or $Window.Tag.Updating){return}
    $Window.Tag.Updating=$true
    try{
        $wipe=$Window.FindName('Wipe').IsChecked -eq $true
        foreach($id in @('RemoveSettings','RemoveWorlds','RemoveBackups','RemoveMods')){
            $c=$Window.FindName($id)
            if($wipe){$c.IsChecked=$true}elseif($Window.Tag.WasWipe){$c.IsChecked=$false}
            $c.IsEnabled=!$wipe
        }
        $Window.Tag.WasWipe=$wipe
        Set-MaintenanceInvalid $Window
    }finally{$Window.Tag.Updating=$false}
}
function Get-MaintenanceWindowOptions($Window){
    $mode=if($Window.FindName('Wipe').IsChecked){'Wipe'}elseif($Window.FindName('Reinstall').IsChecked){'Reinstall'}else{'Uninstall'}
    @{Mode=$mode;RemoveSettings=($Window.FindName('RemoveSettings').IsChecked -eq $true);RemoveWorlds=($Window.FindName('RemoveWorlds').IsChecked -eq $true);RemoveBackups=($Window.FindName('RemoveBackups').IsChecked -eq $true);RemoveMods=($Window.FindName('RemoveMods').IsChecked -eq $true)}
}
function Set-MaintenanceBusy($Window,[bool]$Busy){
    $Window.Tag.Busy=$Busy
    $Window.Cursor=if($Busy){[Windows.Input.Cursors]::Wait}else{[Windows.Input.Cursors]::Arrow}
    foreach($id in @('Uninstall','Reinstall','Wipe','Preview','CloseWindow')){$Window.FindName($id).IsEnabled=!$Busy}
    $wipe=$Window.FindName('Wipe').IsChecked -eq $true
    foreach($id in @('RemoveSettings','RemoveWorlds','RemoveBackups','RemoveMods')){$Window.FindName($id).IsEnabled=(!$Busy -and !$wipe)}
    $Window.FindName('Confirmation').IsEnabled=(!$Busy -and $null -ne $Window.Tag.Plan)
    $Window.FindName('Execute').IsEnabled=(!$Busy -and $null -ne $Window.Tag.Plan -and $Window.FindName('Confirmation').Text -ceq $Window.Tag.Plan.Phrase)
}
function Show-MaintenancePreview($Window){
    Set-MaintenanceInvalid $Window
    Set-MaintenanceBusy $Window $true
    try{
        Assert-MaintenanceReady
        $paths=Get-MaintenanceAppliedPaths;$opts=Get-MaintenanceWindowOptions $Window
        $plan=Get-DediDeckMaintenancePlan @paths @opts
        $Window.Tag.Plan=$plan
        $lines=New-Object 'System.Collections.Generic.List[string]'
        foreach($t in $plan.Targets){$lines.Add(('{0} | {1:N1} MiB | {2} file(s)' -f $t.Category,($t.Bytes/1MB),$t.Count));$lines.Add($t.Path);$lines.Add('')}
        if($plan.Notes.Count){$lines.Add('RETAINED / NOT CLASSIFIED:');foreach($note in $plan.Notes){$lines.Add($note)}}
        $lines.Add('');$lines.Add('Folder roots, shared SteamCMD, other games, main DediDeck profile and unknown data are not removed.')
        if($plan.Mode -eq 'Reinstall'){$lines.Add('After successful removal, SteamCMD Verify / Repair starts. Preserved worlds receive the usual pre-install backup, even if old backups were selected for removal.')}
        $lines.Add('File size is an estimate, not guaranteed free space (compression and filesystem allocation vary).')
        $Window.FindName('PlanDetails').Text=$lines -join "`r`n"
        $Window.FindName('PlanSummary').Text=('{0} target(s) • {1} files • {2:N2} GiB logical size' -f $plan.Targets.Count,$plan.Count,($plan.Bytes/1GB))
        $Window.FindName('ConfirmationLabel').Text='Permanent removal. Type exactly: '+$plan.Phrase
        $Window.FindName('Status').Text='Review the affected paths. Nothing has been removed.'
    }catch{$Window.FindName('PlanSummary').Text='Preview unavailable';$Window.FindName('PlanDetails').Text=$_.Exception.Message;$Window.FindName('Status').Text='No files changed.'}
    finally{Set-MaintenanceBusy $Window $false}
}
function Invoke-MaintenanceWindow($Window){
    $plan=$Window.Tag.Plan
    if(!$plan -or $Window.FindName('Confirmation').Text -cne $plan.Phrase){return}
    if([Windows.MessageBox]::Show($Window,"Permanently remove the reviewed $($plan.Count) file(s)?`r`n`r`nOnly the listed paths are targeted. This cannot be undone after deletion. Keep a separate backup of important saves.",'Confirm server removal','YesNo','Warning','No') -ne 'Yes'){return}
    Set-MaintenanceBusy $Window $true
    $completed=$false
    try{
        Assert-MaintenanceReady;$paths=Get-MaintenanceAppliedPaths
        $current=Get-MaintenanceWindowOptions $Window
        foreach($k in $current.Keys){if($current[$k] -cne $plan.$k){throw 'The operation options changed. Preview again.'}}
        $result=Invoke-DediDeckMaintenance -Reviewed $plan -Confirmation ($Window.FindName('Confirmation').Text) @paths
        $completed=$true
        $script:lastInstallResult='Reviewed server removal completed. Unclassified files were retained.'
        Log ('Server maintenance completed: '+$result.Mode+'; '+$result.Count+' files.')
        if($result.RemoveSettings){Load-Config}
        Refresh-Worlds;Refresh-Accounts;Reset-ModCentre
        if($result.Mode -eq 'Reinstall'){
            Start-Install $true -MaintenanceApproved
            $script:lastInstallResult='Removal completed; SteamCMD reinstall requested.'
        }
        $Window.Tag.Plan=$null
        $Window.FindName('PlanSummary').Text='Reviewed removal completed.'
        $Window.FindName('PlanDetails').Text=$script:lastInstallResult+"`r`n`r`n"+($result.Notes -join "`r`n")
        $Window.FindName('Status').Text=if($result.Mode -eq 'Reinstall'){'Check the existing Install page for SteamCMD progress.'}else{'Preserved and unclassified files remain on disk.'}
    }catch{
        $Window.Tag.Plan=$null
        $Window.FindName('PlanSummary').Text=if($completed){'Removal completed; follow-up failed.'}else{'Maintenance stopped. Review the result.'}
        $Window.FindName('PlanDetails').Text=$_.Exception.Message
        $Window.FindName('Status').Text='Do not assume removal or reinstall succeeded. Review the message and paths.'
        Log ('Server maintenance: '+$_.Exception.Message)
    }finally{
        $Window.Tag.Plan=$null;$Window.FindName('Confirmation').Clear()
        $Window.FindName('ConfirmationLabel').Text='Preview required for another operation.'
        Set-MaintenanceBusy $Window $false
    }
}
function New-ServerMaintenanceWindow($Owner){
    Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ServerMaintenanceDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){
        if($Owner.IsLoaded){$w.Owner=$Owner};$w.FontSize=$Owner.FontSize;$w.Icon=$Owner.Icon
        if('CompanionThemeResources' -as [type]){
            foreach($k in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','StatusRed','ScrollTrack','ScrollThumb')){
                $b=$Owner.Resources[$k];if($b){[CompanionThemeResources]::SetBrush($w.Resources,$k,$b.Color.ToString())}
            }
            [CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$w.Resources)
        }
    }else{$w.WindowStartupLocation='CenterScreen'}
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width)
    $w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    $w.Tag=@{Plan=$null;Busy=$false;Updating=$false;WasWipe=$false}
    foreach($id in @('Uninstall','Reinstall','Wipe')){
        $w.FindName($id).Add_Checked({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog){Update-MaintenanceChoices $dialog}})
    }
    foreach($id in @('RemoveSettings','RemoveWorlds','RemoveBackups','RemoveMods')){
        $c=$w.FindName($id)
        $c.Add_Checked({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog -and !$dialog.Tag.Updating){Set-MaintenanceInvalid $dialog}})
        $c.Add_Unchecked({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog -and !$dialog.Tag.Updating){Set-MaintenanceInvalid $dialog}})
    }
    $w.FindName('Confirmation').Add_TextChanged({param($sender,$e)$dialog=[Windows.Window]::GetWindow($sender);if($dialog -and $dialog.Tag){$dialog.FindName('Execute').IsEnabled=(!$dialog.Tag.Busy -and $null -ne $dialog.Tag.Plan -and $sender.Text -ceq $dialog.Tag.Plan.Phrase)}})
    $w.FindName('Preview').Add_Click({param($sender,$e)Show-MaintenancePreview ([Windows.Window]::GetWindow($sender))})
    $w.FindName('Execute').Add_Click({param($sender,$e)Invoke-MaintenanceWindow ([Windows.Window]::GetWindow($sender))})
    $w.FindName('CloseWindow').Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).Close()})
    $w.Add_Closing({param($sender,$e)if($sender.Tag.Busy){$e.Cancel=$true}})
    Initialize-DediDeckWindowPresentation $w
    return $w
}
function Show-ServerMaintenance {
    $w=New-ServerMaintenanceWindow $script:modernWindow
    [void]$w.ShowDialog()
}
