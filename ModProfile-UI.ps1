if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
# Shared by the main Mod Centre and the client-only launcher.
. (Join-Path $PSScriptRoot 'ModProfile-Core.ps1')
$script:modProfileUi=$null
$script:modProfileHome=Join-Path $env:LOCALAPPDATA 'DediDeckModProfiles'
$script:modProfileStaging=Join-Path $script:modProfileHome 'Downloads'
$script:modProfileBackups=Join-Path $script:modProfileHome 'ClientTransfers'
function Get-ModProfileReceipts {
    Get-LocalStagedPackages $script:modProfileStaging 'icarus'
    if($homeDir){$legacy=Join-Path $homeDir 'NexusDownloads';Get-LocalStagedPackages $legacy 'icarus'}
}
function Assert-ModProfileUiOffline {
    if($script:modProfileUi.HostMode){Transfer-Ready}else{Assert-TransferOffline}
}
function Set-ModProfileControls {
    $u=$script:modProfileUi;if(!$u){return}
    $idle=!$u.Busy
    foreach($k in @('CloseWindow','ExportProfile','OpenProfile','ClientRoot','DetectClient','BrowseClient','SourceFolder','BrowseSource','StageFile','Results','ExactMirror','Restore','BackupFolder')){$u[$k].IsEnabled=$idle}
    $u.CopyList.IsEnabled=$idle -and $null -ne $u.Profile
    $u.Compare.IsEnabled=$idle -and $null -ne $u.Profile -and ![string]::IsNullOrWhiteSpace($u.ClientRoot.Text)
    $u.Apply.IsEnabled=$idle -and $null -ne $u.Plan -and $u.Plan.CanApply
    $row=$u.Results.SelectedItem.Tag
    $u.OpenNexus.IsEnabled=$idle -and $null -ne $row -and $row.NexusModId -gt 0
}
function Reset-ModProfilePlan {
    $u=$script:modProfileUi;if(!$u){return}
    $u.Plan=$null;$u.Results.Items.Clear();$u.SelectedDetails.Text=''
    $u.Summary.Text='Compare again to review the current profile, sources and game files.'
    Set-ModProfileControls
}
function Invoke-ModProfileUiAction([string]$Message,[scriptblock]$Action){
    $u=$script:modProfileUi;if(!$u -or $u.Busy){return}
    $u.Busy=$true;$u.Status.Text=$Message;$u.Window.Cursor=[Windows.Input.Cursors]::Wait
    Set-ModProfileControls
    try{& $Action}catch{$u.Status.Text=$_.Exception.Message}
    finally{$u.Busy=$false;$u.Window.Cursor=[Windows.Input.Cursors]::Arrow;Set-ModProfileControls}
}
function Set-ModProfileLoaded($Profile,[string]$Filename){
    $u=$script:modProfileUi;$u.Profile=$Profile
    $linked=@($Profile.Mods|Where-Object {$_.NexusModId}).Count
    $u.ProfileInfo.Text="$Filename  |  $($Profile.Mods.Count) required PAK(s)  |  $linked Nexus reference(s)"
    $u.ExactMirror.IsChecked=$false;Reset-ModProfilePlan
}
function Update-ModProfileComparison {
    $u=$script:modProfileUi
    Assert-ModProfileUiOffline
    if(!$u.Profile){throw 'Open a mod profile first.'}
    Reset-ModProfilePlan
    $plan=New-ModProfilePlan $u.Profile $u.ClientRoot.Text.Trim() $u.SourceFolder.Text.Trim() @(Get-ModProfileReceipts) ([bool]$u.ExactMirror.IsChecked)
    $u.Plan=$plan
    foreach($r in $plan.Rows){
        $item=New-Object Windows.Controls.ListBoxItem;$item.Tag=$r
        $panel=New-Object Windows.Controls.StackPanel
        $name=New-Object Windows.Controls.TextBlock;$name.Text=$r.Name;$name.TextWrapping='Wrap';$name.FontWeight='SemiBold'
        $st=New-Object Windows.Controls.TextBlock;$st.Text=$r.State;$st.TextWrapping='Wrap'
        $brush=if($r.State -eq 'Match'){'StatusGreen'}elseif($r.State -like '*needs file'){'StatusRed'}else{'StatusYellow'}
        $st.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$brush)
        [void]$panel.Children.Add($name);[void]$panel.Children.Add($st);$item.Content=$panel
        [void]$u.Results.Items.Add($item)
    }
    if($u.Results.Items.Count){$u.Results.SelectedIndex=0}
    $u.Summary.Text=if($plan.AllMatch){'Exact match - all profiled PAKs match and no extras were found.'}else{"$($plan.Matches) / $($plan.Required) required match | $($plan.MissingSources) need source files | $($plan.Changes) changes ready | $($plan.Extras) extra"}
    $u.Status.Text=if($plan.AllMatch){'Nothing to change. Hashes match; gameplay compatibility is not verified.'}elseif($plan.MissingSources){'Get every missing or different-version PAK before applying. Select a row to see details.'}elseif($plan.CanApply){'Review the plan, then apply verified changes. Original client files will be backed up.'}else{'Required files match. Extra PAKs are kept; this is not an exact match.'}
    Set-ModProfileControls
}
function Try-ModProfileAutoCompare {
    $u=$script:modProfileUi
    if(!$u.Profile -or [string]::IsNullOrWhiteSpace($u.ClientRoot.Text)){return}
    try{Update-ModProfileComparison}catch{$u.Status.Text='Profile or package is ready. Close the game/server and select Compare my game. '+$_.Exception.Message}
}
function Detect-ModProfileClient {
    $u=$script:modProfileUi
    $matches=@(Find-ClientInstall|Where-Object {try{[void](Get-ModProfileClientFolder $_);$true}catch{$false}})
    if($matches.Count -eq 1){$u.ClientRoot.Text=$matches[0];$u.Status.Text='ICARUS detected. Open a profile and compare.'}
    elseif($matches.Count -gt 1){$u.Status.Text='Multiple ICARUS installs detected. Browse to the one you play.'}
    else{$u.Status.Text='Game not found automatically. In Steam: ICARUS > Properties > Installed Files > Browse. Select that folder.'}
}
function Select-ModProfileFolder($Field){
    $d=New-Object Windows.Forms.FolderBrowserDialog;$d.ShowNewFolderButton=$false
    try{if(Test-Path -LiteralPath $Field.Text -PathType Container){$d.SelectedPath=$Field.Text};if($d.ShowDialog() -eq 'OK'){$Field.Text=$d.SelectedPath}}finally{$d.Dispose()}
}
function Confirm-ModProfile([string]$Text){
    return ([Windows.MessageBox]::Show($script:modProfileUi.Window,$Text,'DediDeck | Confirm','YesNo','Warning','No') -eq 'Yes')
}
function Show-ModProfile([bool]$HostMode=$false){
    Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml,System.Windows.Forms
    if($script:modProfileUi){return}
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModProfileDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($HostMode -and $script:modernWindow -and $script:modernWindow.IsVisible){
        $w.Owner=$script:modernWindow;$w.WindowStartupLocation='CenterOwner';$w.FontSize=$script:modernWindow.FontSize;$w.Icon=$script:modernWindow.Icon
        foreach($key in @('AppBg','SidebarBg','CardBg','BorderBrushSoft','TextBrush','MutedBrush','GoldBrush','AccentBrush','ActiveNav','ButtonBg','HoverBg','StartBg','StopBg','ActionText','GridBrush','RamBrush','StatusGreen','StatusYellow','StatusRed','ScrollTrack','ScrollThumb')){
            $b=$script:modernWindow.Resources[$key];if($b){[CompanionThemeResources]::SetBrush($w.Resources,$key,$b.Color.ToString())}
        }
    }
    Initialize-DediDeckWindowPresentation $w
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width);$w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    $u=@{Window=$w;HostMode=$HostMode;Busy=$false;Profile=$null;Plan=$null}
    foreach($id in @('HostCard','ExportProfile','OpenProfile','CopyList','ProfileInfo','ClientRoot','DetectClient','BrowseClient','SourceFolder','BrowseSource','StageFile','Compare','Summary','Results','SelectedDetails','OpenNexus','ExactMirror','Apply','Restore','BackupFolder','Status','CloseWindow')){
        $u[$id]=$w.FindName($id);if(!$u[$id]){throw "Mod Profiles UI is missing $id."}
    }
    $script:modProfileUi=$u
    if(!$HostMode){$u.HostCard.Visibility='Collapsed'}
    $u.CloseWindow.Add_Click({$script:modProfileUi.Window.Close()})
    $w.Add_Closing({param($sender,$e)if($script:modProfileUi.Busy){$e.Cancel=$true}})
    $u.ClientRoot.Add_TextChanged({Reset-ModProfilePlan});$u.SourceFolder.Add_TextChanged({Reset-ModProfilePlan})
    $u.ExactMirror.Add_Checked({Reset-ModProfilePlan});$u.ExactMirror.Add_Unchecked({Reset-ModProfilePlan})
    $u.Results.Add_SelectionChanged({
        $x=$script:modProfileUi;$r=$x.Results.SelectedItem.Tag
        $x.SelectedDetails.Text=if($r -and $r.Expected){$ref=if($r.NexusModId){" | Nexus mod $($r.NexusModId), file $($r.NexusFileId)"}else{' | No Nexus reference; ask the host where to obtain this PAK.'};"$($r.Name) | $([Math]::Round($r.Bytes/1MB,2)) MiB$ref`nSHA-256: $($r.Expected)"}elseif($r){'Extra local PAK. Not part of this profile.'}else{''}
        Set-ModProfileControls
    })
    $u.DetectClient.Add_Click({Invoke-ModProfileUiAction 'Detecting ICARUS...' {Detect-ModProfileClient}})
    $u.BrowseClient.Add_Click({Invoke-ModProfileUiAction 'Select your game folder.' {Select-ModProfileFolder $script:modProfileUi.ClientRoot;$script:modProfileUi.Status.Text='Compare to review your game.'}})
    $u.BrowseSource.Add_Click({Invoke-ModProfileUiAction 'Select source PAK folder.' {Select-ModProfileFolder $script:modProfileUi.SourceFolder;$script:modProfileUi.Status.Text='Compare to check exact source fingerprints.'}})
    $u.OpenProfile.Add_Click({Invoke-ModProfileUiAction 'Open a profile JSON.' {
        $x=$script:modProfileUi;$d=New-Object Microsoft.Win32.OpenFileDialog;$d.Filter='DediDeck mod profile (*.json)|*.json';$d.CheckFileExists=$true
        if($d.ShowDialog($x.Window)){Set-ModProfileLoaded (Read-ModProfile $d.FileName) ([IO.Path]::GetFileName($d.FileName));$x.Status.Text='Profile loaded. Compare your game.';Try-ModProfileAutoCompare}else{$x.Status.Text='No profile selected.'}
    }})
    $u.ExportProfile.Add_Click({Invoke-ModProfileUiAction 'Reading server mod fingerprints...' {
        $x=$script:modProfileUi;Assert-ModProfileUiOffline;$src=Get-ServerMods
        $profile=New-ModProfile $src @(Get-ModProfileReceipts)
        $d=New-Object Microsoft.Win32.SaveFileDialog;$d.Filter='DediDeck mod profile (*.json)|*.json';$d.FileName='DediDeck_ICARUS_ModProfile_'+(Get-Date -Format 'yyyyMMdd_HHmmss')+'.json';$d.OverwritePrompt=$true
        if($d.ShowDialog($x.Window)){
            Assert-ModProfileUiOffline
            $fresh=New-ModProfile $src @(Get-ModProfileReceipts)
            if(($fresh|ConvertTo-Json -Depth 5 -Compress) -cne ($profile|ConvertTo-Json -Depth 5 -Compress)){throw 'Server mod inventory changed. Export again.'}
            $path=Save-ModProfile $profile $d.FileName
            Set-ModProfileLoaded $profile ([IO.Path]::GetFileName($path))
            if(Test-Path -LiteralPath $src -PathType Container){$x.SourceFolder.Text=$src}
            $x.Status.Text='Profile saved. Send the JSON to friends; no mod packages or server settings are included.'
        }else{$x.Status.Text='Export cancelled.'}
    }})
    $u.CopyList.Add_Click({Invoke-ModProfileUiAction 'Copying mod checklist...' {
        $x=$script:modProfileUi;$lines=@('ICARUS mod profile - obtain the exact PAK versions from trusted sources.','')
        foreach($m in $x.Profile.Mods){$lines+="$($m.Name) | SHA-256: $($m.SHA256)";if($m.NexusModId){$lines+="https://www.nexusmods.com/icarus/mods/$($m.NexusModId)?tab=files&file_id=$($m.NexusFileId)"}}
        [Windows.Clipboard]::SetText(($lines -join [Environment]::NewLine));$x.Status.Text='Mod checklist copied. Share the JSON for automatic comparison.'
    }})
    $u.StageFile.Add_Click({Invoke-ModProfileUiAction 'Choose a downloaded package.' {
        $x=$script:modProfileUi;$d=New-Object Microsoft.Win32.OpenFileDialog;$d.Filter='Supported package (*.zip;*.pak)|*.zip;*.pak';$d.CheckFileExists=$true
        if($d.ShowDialog($x.Window)){
            Reset-ModProfilePlan
            $state=[hashtable]::Synchronized(@{Cancel=$false;Bytes=0L;Total=0L;Message=''})
            $saved=Import-LocalModArchive $d.FileName $script:modProfileStaging 'icarus' $state
            $x.Status.Text="Staged $($saved.Count) PAK(s). No game files changed. Compare again to verify them against the profile."
            Try-ModProfileAutoCompare
        }else{$x.Status.Text='No package selected.'}
    }})
    $u.Compare.Add_Click({Invoke-ModProfileUiAction 'Comparing SHA-256 fingerprints...' {Update-ModProfileComparison}})
    $u.OpenNexus.Add_Click({Invoke-ModProfileUiAction 'Opening the selected reference in your browser...' {
        $r=$script:modProfileUi.Results.SelectedItem.Tag
        if(!$r -or !$r.NexusModId){throw 'No Nexus reference supplied.'}
        Start-Process ("https://www.nexusmods.com/icarus/mods/{0}?tab=files&file_id={1}" -f [long]$r.NexusModId,[long]$r.NexusFileId)
        $script:modProfileUi.Status.Text='Check the author instructions and download the exact version. Add the resulting ZIP or PAK here.'
    }})
    $u.Apply.Add_Click({Invoke-ModProfileUiAction 'Preparing verified client changes...' {
        $x=$script:modProfileUi;Assert-ModProfileUiOffline
        $preview=$x.Plan;if(!$preview -or !$preview.CanApply){throw 'Compare first and obtain all required files.'}
        $changes=@($preview.Entries|Where-Object {$_.Old -ne $_.New})
        $lines=@($changes|Select-Object -First 14|ForEach-Object {"$($_.Action): $($_.Name)"})
        $extra=if($changes.Count -gt 14){"`n... plus $($changes.Count-14) more (see full comparison)."}else{''}
        if(!(Confirm-ModProfile ("Apply $($changes.Count) change(s) to your NORMAL GAME, not your dedicated server?`n`n"+($lines -join "`n")+$extra+"`n`nOriginal client files are backed up. Keep game/server closed. Back up important worlds independently. Proceed?"))){$x.Status.Text='No files changed.';return}
        Assert-ModProfileUiOffline
        Reset-ModProfilePlan
        $backup=Invoke-ModProfilePlan $x.Profile $x.ClientRoot.Text.Trim() $x.SourceFolder.Text.Trim() @(Get-ModProfileReceipts) ([bool]$x.ExactMirror.IsChecked) $preview $script:modProfileBackups
        Reset-ModProfilePlan;Update-ModProfileComparison
        $x.Status.Text="Client changes applied and verified. Backup: $backup"
    }})
    $u.Restore.Add_Click({Invoke-ModProfileUiAction 'Select a previous client backup.' {
        $x=$script:modProfileUi;Assert-ModProfileUiOffline
        $d=New-Object Microsoft.Win32.OpenFileDialog;$d.Filter='Client transfer backup (transfer.json)|transfer.json';$d.CheckFileExists=$true
        if(Test-Path -LiteralPath $script:modProfileBackups){$d.InitialDirectory=$script:modProfileBackups}
        if(!$d.ShowDialog($x.Window)){$x.Status.Text='Restore cancelled.';return}
        $dst=Get-ModProfileClientFolder $x.ClientRoot.Text.Trim();Assert-ModCentreSeparate $dst $script:modProfileBackups
        $plan=@(New-ModProfileRestorePlan $d.FileName $x.ClientRoot.Text.Trim() $script:modProfileBackups)
        $changes=@($plan|Where-Object {$_.Old -ne $_.New})
        if(!$changes.Count){$x.Status.Text='No restore changes needed.';return}
        $lines=@($changes|Select-Object -First 14|ForEach-Object {"$($_.Action): $($_.Name)"})
        $more=if($changes.Count -gt 14){"`n... plus $($changes.Count-14) more."}else{''}
        if(!(Confirm-ModProfile ("Restore $($changes.Count) previous client mod file(s)?`n"+($lines -join "`n")+$more+"`nA fresh backup will be created first."))){$x.Status.Text='No files changed.';return}
        Assert-ModProfileUiOffline
        $fresh=@(New-ModProfileRestorePlan $d.FileName $x.ClientRoot.Text.Trim() $script:modProfileBackups)
        if(($fresh|ConvertTo-Json -Depth 5 -Compress) -cne ($plan|ConvertTo-Json -Depth 5 -Compress)){throw 'Restore files changed since review.'}
        $backup=Invoke-Transfer $plan $dst $script:modProfileBackups 'Mods';Reset-ModProfilePlan;$x.Status.Text="Client restore verified. New backup: $backup"
    }})
    $u.BackupFolder.Add_Click({Invoke-ModProfileUiAction 'Opening local client backups...' {
        $p=Get-SafeTransferPath $script:modProfileBackups;[void][IO.Directory]::CreateDirectory($p);Start-Process explorer.exe -ArgumentList ('"'+$p+'"');$script:modProfileUi.Status.Text='Client transfer backups opened.'
    }})
    try{
        if($HostMode -and $clientInstallField -and $clientInstallField.Text){$u.ClientRoot.Text=$clientInstallField.Text}else{Invoke-ModProfileUiAction 'Detecting ICARUS...' {Detect-ModProfileClient}}
        Set-ModProfileControls;[void]$w.ShowDialog()
    }finally{$script:modProfileUi=$null}
}
