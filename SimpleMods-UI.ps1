if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
. (Join-Path $PSScriptRoot 'SimpleMods-Core.ps1')
$script:simpleModsUi=$null
$script:simpleModDrafts=@{}
$script:simpleModImportRoot=$script:modProfileStaging
function Get-SimpleDraftKey([string]$Active,[string]$Disabled){return ($Active+'|'+$Disabled)}
function Get-SimpleDraftRequests($u){
    $key=Get-SimpleDraftKey $u.Active $u.Disabled
    if($script:simpleModDrafts.ContainsKey($key)){return @($script:simpleModDrafts[$key].Values|Sort-Object Name)}
}
function Set-SimpleModsControls {
    $u=$script:simpleModsUi;if(!$u){return}
    $idle=!$u.Busy
    foreach($k in @('CloseWindow','Target','BrowsePackages','InstallStaged','ClientRoot','DetectGame','BrowseGame','Refresh','Filter','ServerList','GameToServer','ServerToGame','Worlds','OpenBackups','OpenDisabled')){$u[$k].IsEnabled=$idle}
    $u.ApplyToggles.IsEnabled=$idle -and $u.InventoryKnown -and @(Get-SimpleDraftRequests $u).Count -gt 0
    $u.Discard.IsEnabled=$u.ApplyToggles.IsEnabled
    $u.Remove.IsEnabled=$idle -and $null -ne $u.ServerList.SelectedItem
    $u.DropZone.AllowDrop=$idle
}
function Update-SimpleModSummary {
    $u=$script:simpleModsUi
    if(!$u.InventoryKnown){$u.Summary.Text='Server inventory unavailable';$u.NextSummary.Text='Unknown - refresh server mods.';$u.NextList.Text='';$u.DraftText.Text='';Set-SimpleModsControls;return}
    $rows=@($u.Rows);$drafts=@(Get-SimpleDraftRequests $u)
    $active=@($rows|Where-Object Enabled)
    $disabled=@($rows|Where-Object {!$_.Enabled})
    $u.Summary.Text="$($active.Count) enabled  |  $($disabled.Count) disabled"
    $u.NextSummary.Text="$($active.Count) active PAK(s) are configured for the next startup."
    $u.NextList.Text=if($active.Count){($active|ForEach-Object Name) -join [Environment]::NewLine}else{'No active top-level PAK mods.'}
    $u.DraftText.Text=if($drafts.Count){"$($drafts.Count) unsaved changes. Stop game/server and save them before starting. Drafts remain in memory until applied/discarded or DediDeck exits."}else{'No pending changes.'}
    Set-SimpleModsControls
}
function Set-SimpleModDraft($Row,[bool]$Enabled){
    $u=$script:simpleModsUi;if(!$u -or $u.Rendering){return}
    $key=Get-SimpleDraftKey $u.Active $u.Disabled
    if(!$script:simpleModDrafts.ContainsKey($key)){$script:simpleModDrafts[$key]=@{}}
    $map=$script:simpleModDrafts[$key]
    if($Enabled -eq $Row.Enabled){[void]$map.Remove($Row.Name)}
    else{$map[$Row.Name]=[pscustomobject]@{Name=$Row.Name;Hash=$Row.Hash;State=$Row.State;Enabled=$Enabled}}
    Update-SimpleModSummary
}
function Render-SimpleModRows {
    $u=$script:simpleModsUi;if(!$u){return}
    $u.Rendering=$true
    try{
        $u.ServerList.Items.Clear()
        $q=$u.Filter.Text.Trim();$key=Get-SimpleDraftKey $u.Active $u.Disabled
        $map=$script:simpleModDrafts[$key]
        foreach($r in @($u.Rows|Sort-Object Name)){
            if($q -and $r.Name.IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
            $item=New-Object Windows.Controls.ListBoxItem;$item.Tag=$r
            $panel=New-Object Windows.Controls.StackPanel
            $cb=New-Object Windows.Controls.CheckBox;$cb.Tag=$r;$cb.Content=$r.Name;$cb.FontWeight='SemiBold';$cb.Padding=[Windows.Thickness]::new(5,2,0,2)
            Set-DediDeckContextTip $u.Window $cb 'Tick to enable this mod at the next server start, or untick to disable it. This is only a draft until you save changes while the server and game are stopped; disabling does not delete the file.'
            $cb.SetResourceReference([Windows.Controls.Control]::ForegroundProperty,'TextBrush')
            $cb.IsChecked=if($map -and $map.ContainsKey($r.Name)){[bool]$map[$r.Name].Enabled}else{[bool]$r.Enabled}
            $cb.Add_Checked({param($sender,$e)Set-SimpleModDraft $sender.Tag $true})
            $cb.Add_Unchecked({param($sender,$e)Set-SimpleModDraft $sender.Tag $false})
            $detail=New-Object Windows.Controls.TextBlock;$detail.Text=("$($r.State) on disk  |  {0:N1} MiB" -f ($r.Length/1MB));$detail.Margin=[Windows.Thickness]::new(20,2,0,2)
            $detail.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$(if($r.Enabled){'AccentBrush'}else{'MutedBrush'}))
            [void]$panel.Children.Add($cb);[void]$panel.Children.Add($detail);$item.Content=$panel;[void]$u.ServerList.Items.Add($item)
        }
        if($u.ServerList.Items.Count){$u.ServerList.SelectedIndex=0}
    }finally{$u.Rendering=$false}
    Update-SimpleModSummary
}
function Refresh-SimpleModRows {
    $u=$script:simpleModsUi
    # Never show an old inventory as current after a failed scan.
    $u.InventoryKnown=$false;$u.Rows=@();$u.Active='';$u.Disabled='';$u.ServerList.Items.Clear()
    $u.Summary.Text='Server mod inventory unavailable';$u.NextSummary.Text='Unknown - refresh after fixing the server path.';$u.NextList.Text='';$u.DraftText.Text=''
    $u.Active=Get-ServerMods;$u.Disabled=Get-DisabledModsFolder
    $u.Rows=@(Get-SimpleServerRows $u.Active $u.Disabled);$u.InventoryKnown=$true
    $key=Get-SimpleDraftKey $u.Active $u.Disabled
    $map=$script:simpleModDrafts[$key]
    $stale=0
    if($map){
        foreach($name in @($map.Keys)){
            $request=$map[$name];$actual=@($u.Rows|Where-Object Name -eq $name)
            if($actual.Count -ne 1 -or $actual[0].Hash -ne $request.Hash -or $actual[0].State -ne $request.State){[void]$map.Remove($name);$stale++}
        }
    }
    Render-SimpleModRows
    $u.Status.Text=if($stale){"$stale stale draft(s) discarded because files changed. Review selections again."}else{'Server inventory refreshed. No files changed.'}
    Refresh-ModCentre
}
function Invoke-SimpleModsAction([string]$Text,[scriptblock]$Action){
    $u=$script:simpleModsUi;if(!$u -or $u.Busy){return}
    $u.Busy=$true;$u.Status.Text=$Text;$u.Window.Cursor=[Windows.Input.Cursors]::Wait;Set-SimpleModsControls
    try{& $Action}catch{$u.Status.Text=$_.Exception.Message}
    finally{$u.Busy=$false;$u.Window.Cursor=[Windows.Input.Cursors]::Arrow;Set-SimpleModsControls}
}
function Confirm-SimpleMods([string]$Text){
    if($script:simpleModsUi){
        $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModernDialog.xaml'))
        try{$d=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
        $d.Owner=$script:simpleModsUi.Window;$d.FontSize=$d.Owner.FontSize
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ButtonBg','HoverBg','BorderBrushSoft')){
            $brush=$d.Owner.Resources[$key];if($brush){$d.Resources[$key]=$brush}
        }
        Initialize-DediDeckWindowPresentation $d
        $d.FindName('DialogHeading').Text='Review mod changes';$d.FindName('DialogBody').Text=$Text
        $yes=$d.FindName('AcceptAction');$no=$d.FindName('CancelAction');$yes.Content='Apply';$no.Content='Cancel'
        $yes.Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$true})
        $no.Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$false})
        $d.Add_Loaded({param($sender,$e)[void]$sender.FindName('CancelAction').Focus()})
        return ($d.ShowDialog() -eq $true)
    }
    return (Ask $Text)
}
function Get-SimpleClientFolder {
    $u=$script:simpleModsUi
    $root=if($u){$u.ClientRoot.Text.Trim()}else{$clientInstallField.Text.Trim()}
    $client=Get-ModProfileClientFolder $root
    if($u){$clientInstallField.Text=$root}
    return $client
}
function Detect-SimpleGame {
    $u=$script:simpleModsUi
    $matches=@(Find-ClientInstall|Where-Object {try{[void](Get-ModProfileClientFolder $_);$true}catch{$false}})
    if($matches.Count -eq 1){$u.ClientRoot.Text=$matches[0];$clientInstallField.Text=$matches[0];$u.Status.Text='Normal ICARUS game detected.'}
    elseif($matches.Count -gt 1){$u.Status.Text='Multiple installations detected. Browse to your normal game folder.'}
    else{$u.Status.Text='Game not detected. In Steam: ICARUS > Properties > Installed Files > Browse.'}
}
function Get-SimpleCopyPreviewText($Plan){
    $lines=@($Plan.Rows|ForEach-Object {"$($_.Location): $($_.Action) - $($_.Name)"})
    return ($lines -join [Environment]::NewLine)
}
function Invoke-SimpleCopyUI($Sources,[string]$Target,[bool]$SkipDisabled,[bool]$Apply=$true){
    Transfer-Ready
    $active='';$disabled='';$client=''
    if($Target -in @('Server','Both')){$active=Get-ServerMods;$disabled=Get-DisabledModsFolder}
    elseif($Target -eq 'Game'){try{$active=Get-ServerMods;$disabled=Get-DisabledModsFolder}catch{}}
    if($Target -in @('Game','Both')){$client=Get-SimpleClientFolder;if($active){Assert-ModCentreSeparate $active $client}}
    $plan=New-SimpleModCopyPlan $Sources $active $disabled $client $Target $SkipDisabled
    $report=Get-SimpleCopyPreviewText $plan
    if($modReport){$modReport.Text=$report}
    if(!$Apply){return}
    if(!$plan.Changes){if($script:simpleModsUi){$script:simpleModsUi.Status.Text='No file changes needed. Disabled server mods and extra destination mods were retained.'}else{Msg 'No file changes needed.'};return}
    # All changes are non-deleting copies; replacing existing bytes always requires review.
    if(!(Confirm-SimpleMods ("Copy $($plan.Changes) PAK file(s)?`n`n"+$report+"`n`nExisting mod versions are backed up. Destination-only mods stay; disabled server mods stay disabled. Back up local worlds independently before changing the game. Keep game and server closed. Proceed?"))){return}
    Transfer-Ready
    if($Target -in @('Server','Both')){[void](Backup)}
    $backups=@(Invoke-SimpleModCopyPlan $Sources $active $disabled $client $Target $SkipDisabled $plan (Transfer-Backups))
    Log ('Verified mod copy: '+$Target+' | '+($backups -join '; '))
    if($script:simpleModsUi){try{Refresh-SimpleModRows}catch{};$script:simpleModsUi.Status.Text="Completed and verified. $($backups.Count) recovery manifest(s). Destination-only mods were retained."}
    else{Refresh-ModCentre;Msg "Verified mod copy. Backups: $($backups -join '; ')"}
}
function Invoke-SimpleDirectionalCopy([bool]$ToServer,[bool]$Apply=$true){
    Transfer-Ready
    $client=Get-SimpleClientFolder;$server=Get-ServerMods
    Assert-ModCentreSeparate $client $server
    Assert-ModCentreSeparate $client (Get-DisabledModsFolder)
    $source=if($ToServer){$client}else{$server}
    $target=if($ToServer){'Server'}else{'Game'}
    $sources=@(Get-ModInventory $source)
    Invoke-SimpleCopyUI $sources $target $ToServer $Apply
}
function Import-SimplePackages([string[]]$Paths){
    Transfer-Ready
    if(!$Paths.Count -or $Paths.Count -gt 20){throw 'Select up to 20 ZIP or PAK files.'}
    foreach($path in $Paths){
        $p=Get-SafeTransferPath $path;Assert-LocalModFilename ([IO.Path]::GetFileName($p))
        if([IO.Path]::GetExtension($p) -notin @('.zip','.pak') -or !(Test-Path -LiteralPath $p -PathType Leaf)){throw 'Select regular ZIP or PAK files only.'}
    }
    $sources=@()
    foreach($path in $Paths){
        # Verified local archive staging, bounded ZIP extraction and traversal protection.
        $state=[hashtable]::Synchronized(@{Cancel=$false;Bytes=0L;Total=0L;Message=''})
        $stored=Import-LocalModArchive $path $script:simpleModImportRoot 'icarus' $state
        $sources+=@(Get-ModInventory (Join-Path $stored.Folder 'packages'))
    }
    $target=@('Server','Game','Both')[[Math]::Max(0,$script:simpleModsUi.Target.SelectedIndex)]
    Invoke-SimpleCopyUI $sources $target $false
}
function Show-SimpleModCentre([string]$StagedSource,[string]$StagedHash){
    Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml,System.Windows.Forms
    if($script:simpleModsUi){return}
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'SimpleModsDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($script:modernWindow -and $script:modernWindow.IsVisible){
        $w.Owner=$script:modernWindow;$w.WindowStartupLocation='CenterOwner';$w.FontSize=$script:modernWindow.FontSize;$w.Icon=$script:modernWindow.Icon
        foreach($key in @('AppBg','SidebarBg','CardBg','BorderBrushSoft','TextBrush','MutedBrush','GoldBrush','AccentBrush','ActiveNav','ButtonBg','HoverBg','StartBg','StopBg','ActionText','GridBrush','RamBrush','StatusGreen','StatusYellow','StatusRed','ScrollTrack','ScrollThumb')){
            $b=$script:modernWindow.Resources[$key];if($b){[CompanionThemeResources]::SetBrush($w.Resources,$key,$b.Color.ToString())}
        }
    }
    Initialize-DediDeckWindowPresentation $w
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width);$w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    $u=@{Window=$w;Busy=$false;Rendering=$false;InventoryKnown=$false;Rows=@();Active='';Disabled='';Initial=$StagedSource;InitialHash=$StagedHash;GoWorlds=$false}
    foreach($id in @('CloseWindow','Target','DropZone','BrowsePackages','InstallStaged','InitialInfo','ClientRoot','DetectGame','BrowseGame','Refresh','Summary','Filter','ServerList','DraftText','ApplyToggles','Discard','Remove','NextSummary','NextList','GameToServer','ServerToGame','Worlds','OpenBackups','OpenDisabled','Status')){
        $u[$id]=$w.FindName($id);if(!$u[$id]){throw "Mod Centre missing $id."}
    }
    $script:simpleModsUi=$u
    if($u.Target.SelectedIndex -lt 0){$u.Target.SelectedIndex=0}
    if($StagedSource){$u.InstallStaged.Visibility='Visible';$u.InitialInfo.Text="Ready to install: $([IO.Path]::GetFileName($StagedSource)). Choose the destination above."}
    $u.CloseWindow.Add_Click({$script:simpleModsUi.Window.Close()})
    $w.Add_Closing({param($sender,$e)if($script:simpleModsUi.Busy){$e.Cancel=$true}})
    $u.Refresh.Add_Click({Invoke-SimpleModsAction 'Scanning server mod files...' {Refresh-SimpleModRows}})
    $u.Filter.Add_TextChanged({if($script:simpleModsUi -and !$script:simpleModsUi.Rendering){Render-SimpleModRows}})
    $u.ServerList.Add_SelectionChanged({Set-SimpleModsControls})
    $u.DetectGame.Add_Click({Invoke-SimpleModsAction 'Detecting game...' {Detect-SimpleGame}})
    $u.BrowseGame.Add_Click({Invoke-SimpleModsAction 'Choose your normal game installation.' {Select-ModProfileFolder $script:simpleModsUi.ClientRoot;$clientInstallField.Text=$script:simpleModsUi.ClientRoot.Text;$script:simpleModsUi.Status.Text='Game path selected. It will be validated before copying.'}})
    $u.ClientRoot.Add_TextChanged({$clientInstallField.Text=$script:simpleModsUi.ClientRoot.Text})
    $u.BrowsePackages.Add_Click({Invoke-SimpleModsAction 'Select local files...' {
        $x=$script:simpleModsUi;$d=New-Object Microsoft.Win32.OpenFileDialog;$d.Filter='ICARUS mod files (*.zip;*.pak)|*.zip;*.pak';$d.Multiselect=$true;$d.CheckFileExists=$true
        if($d.ShowDialog($x.Window)){Import-SimplePackages $d.FileNames}else{$x.Status.Text='Import cancelled.'}
    }})
    $u.DropZone.Add_DragOver({param($sender,$e)$e.Effects=if($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop) -and !$script:simpleModsUi.Busy){[Windows.DragDropEffects]::Copy}else{[Windows.DragDropEffects]::None};$e.Handled=$true})
    $u.DropZone.Add_Drop({param($sender,$e)
        $e.Handled=$true
        if($e.Data.GetDataPresent([Windows.DataFormats]::FileDrop)){
            $paths=[string[]]$e.Data.GetData([Windows.DataFormats]::FileDrop)
            Invoke-SimpleModsAction 'Staging dropped files...' {Import-SimplePackages $paths}
        }
    })
    $u.InstallStaged.Add_Click({Invoke-SimpleModsAction 'Reviewing staged local file...' {
        $x=$script:simpleModsUi;$p=Get-SafeTransferPath $x.Initial
        if(!$x.InitialHash -or (Get-TransferHash $p) -ne $x.InitialHash){throw 'Staged package changed. Re-download it.'}
        $target=@('Server','Game','Both')[[Math]::Max(0,$x.Target.SelectedIndex)]
        Invoke-SimpleCopyUI @([pscustomobject]@{Name=[IO.Path]::GetFileName($p);Path=$p;Hash=$x.InitialHash}) $target $false
    }})
    $u.Discard.Add_Click({$x=$script:simpleModsUi;[void]$script:simpleModDrafts.Remove((Get-SimpleDraftKey $x.Active $x.Disabled));Render-SimpleModRows;$x.Status.Text='Draft discarded. No files changed.'})
    $u.ApplyToggles.Add_Click({Invoke-SimpleModsAction 'Reviewing enable/disable requests...' {
        $x=$script:simpleModsUi;Transfer-Ready;$active=Get-ServerMods;$disabled=Get-DisabledModsFolder
        if($active -ne $x.Active -or $disabled -ne $x.Disabled){throw 'Server path changed. Refresh.'}
        $requests=@(Get-SimpleDraftRequests $x);$plans=@(New-SimpleTogglePlan $requests $active $disabled)
        if(!$plans.Count){$x.Status.Text='No changes required.';return}
        $preview=($plans|ForEach-Object {"$($_.Action): $($_.Name)"}) -join [Environment]::NewLine
        if(!(Confirm-SimpleMods ("Save these changes?`n"+$preview+"`n`nDisabled files stay in the disabled library. World and file backups precede the changes."))){$x.Status.Text='Changes not applied.';return}
        Transfer-Ready;[void](Backup)
        [void]@(Invoke-SimpleTogglePlan $requests $active $disabled $plans (Transfer-Backups))
        [void]$script:simpleModDrafts.Remove((Get-SimpleDraftKey $active $disabled));Refresh-SimpleModRows;$x.Status.Text='Enable/disable changes verified. The next startup list has been updated.'
    }})
    $u.Remove.Add_Click({Invoke-SimpleModsAction 'Reviewing mod removal...' {
        $x=$script:simpleModsUi;Transfer-Ready;$r=$x.ServerList.SelectedItem.Tag;if(!$r){throw 'Select a mod first.'}
        if($x.Active -ne (Get-ServerMods) -or $x.Disabled -ne (Get-DisabledModsFolder)){throw 'Server path changed. Refresh first.'}
        $p=New-ModCentrePlan 'Remove' $r.Name $r.Path $x.Active $x.Disabled $r.Hash
        if(!(Confirm-SimpleMods "Remove $($r.Name) from the server library? A verified backup is kept. This may affect mod-dependent worlds.")){return}
        Transfer-Ready;[void](Backup);[void]@(Invoke-ModCentrePlan $p (Transfer-Backups));Refresh-SimpleModRows;$x.Status.Text='Removed with verified backup.'
    }})
    $u.GameToServer.Add_Click({Invoke-SimpleModsAction 'Comparing game mods to server...' {Invoke-SimpleDirectionalCopy $true}})
    $u.ServerToGame.Add_Click({Invoke-SimpleModsAction 'Comparing server mods to game...' {Invoke-SimpleDirectionalCopy $false}})
    $u.Worlds.Add_Click({$x=$script:simpleModsUi;$x.GoWorlds=$true;$x.Window.Close()})
    $u.OpenBackups.Add_Click({Invoke-SimpleModsAction 'Opening backups...' {Open-Folder (Transfer-Backups);$script:simpleModsUi.Status.Text='Transfer backups opened.'}})
    $u.OpenDisabled.Add_Click({Invoke-SimpleModsAction 'Opening disabled library...' {Transfer-Ready;Open-Folder (Get-DisabledModsFolder);$script:simpleModsUi.Status.Text='Disabled library opened.'}})
    try{
        if($clientInstallField.Text){$u.ClientRoot.Text=$clientInstallField.Text}else{Invoke-SimpleModsAction 'Detecting game...' {Detect-SimpleGame}}
        Invoke-SimpleModsAction 'Scanning server mods...' {Refresh-SimpleModRows}
        Set-SimpleModsControls;[void]$w.ShowDialog()
    }finally{$script:simpleModsUi=$null}
    if($u.GoWorlds){$tabs.SelectedTab=$worldTab;if($script:modernWindow){Show-ModernPage $worldTab}}
}
# Manual starts refuse an unapplied draft; automatic recovery uses saved files only.
function Assert-SimpleModsReadyForStart {
    if(!$script:simpleModDrafts.Count -or $script:recovering){return}
    try{$key=Get-SimpleDraftKey (Get-ServerMods) (Get-DisabledModsFolder)}catch{return}
    if($script:simpleModDrafts.ContainsKey($key) -and $script:simpleModDrafts[$key].Count){throw 'Mod Centre has unsaved enable/disable changes. Open Mod Centre, save or discard the draft, then start the server.'}
}
# Read-only names at server launch; no claim of engine acceptance or compatibility.
function Write-SimpleModStartupPreview {
    try{
        $active=Get-ServerMods
        $files=@();if(Test-Path -LiteralPath $active -PathType Container){$files=@(Get-ChildItem -LiteralPath $active -File -Force -ErrorAction Stop|Where-Object {$_.Extension -eq '.pak' -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint)}|Sort-Object Name)}
        $names=@($files|Select-Object -First 40|ForEach-Object Name)
        $tail=if($files.Count -gt 40){" (+$($files.Count-40) more)"}else{''}
        Log ("Next startup configured PAKs ($($files.Count)): "+($names -join ', ')+$tail)
        $key=Get-SimpleDraftKey $active (Get-DisabledModsFolder)
        if($script:simpleModDrafts.ContainsKey($key) -and $script:simpleModDrafts[$key].Count){Log 'Unapplied Mod Centre drafts exist; starting with saved files only.'}
    }catch{Log 'Configured mod list unavailable; check Mod Centre.'}
}
