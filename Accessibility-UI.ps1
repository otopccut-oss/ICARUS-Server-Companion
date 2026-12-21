if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
# WPF appearance and preview languages; custom zoom intentionally deferred.
function Update-CompanionSettingsLabels {
    if($script:modernPage -ne 'Settings'){return}
    foreach($binding in $script:modernPanels['Settings'].Bindings){
        if($binding.Source.Text -cin @('Appearance and language settings','APPEARANCE & ACCESSIBILITY')){
            $translated=Get-CompanionText $binding.Source.Text
            if($binding.Editor -is [Windows.Controls.Button]){$binding.Editor.Content.Text=$translated}
            elseif($binding.Element -is [Windows.Controls.TextBlock]){$binding.Element.Text=$translated}
        }
    }
}
function Apply-CompanionAppearance {
    $script:companionLocale=Get-CompanionLocale $script:appearance.Language
    Set-ModernTheme $script:dashTheme
    foreach($key in $script:modernNav.Keys){
        $item=$script:modernNav[$key];$item.Text.Text=(Get-CompanionText $key)
        [Windows.Automation.AutomationProperties]::SetName($item.Button,$item.Text.Text)
    }
    foreach($child in $script:modernNodes.Navigation.Children){if($child -is [Windows.Controls.TextBlock] -and $child.Tag){$child.Text=(Get-CompanionText $child.Tag)}}
    foreach($key in @('TutorialButton','StartServer','StopServer','BackupServer','LogServer','InviteServer','TrayServer','SetupServer','FolderServer','ReadinessOpen')){
        $button=$script:modernNodes[$key]
        if($null -eq $button){continue}
        if(!$script:appearanceLabels){$script:appearanceLabels=@{}}
        if(!$script:appearanceLabels.ContainsKey($key)){$script:appearanceLabels[$key]=[string]$button.Content}
        $button.Content=(Get-CompanionText $script:appearanceLabels[$key])
    }
    if($script:modernPage){$script:modernNodes.PageTitle.Text=if($script:modernPage -ceq 'Dashboard' -and $script:companionMode -ceq 'Easy'){'Easy Mode'}else{Get-CompanionText $script:modernPage}}
    $script:modernNodes.HeaderState.Text=(Get-CompanionText $status.Text)
    Sync-NativePages
}
function Show-CompanionAppearance([switch]$FirstLaunch){
    $reader=[System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'AppearanceDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    $w.Owner=$script:modernWindow
    foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','GoldBrush','ButtonBg','BorderBrushSoft','ScrollTrack','ScrollThumb','AccentBrush','HoverBg','ActiveNav')){[CompanionThemeResources]::SetBrush($w.Resources,$key,$script:modernWindow.Resources[$key].Color.ToString())}
    [CompanionThemeResources]::CopyScrollStyle($script:modernWindow.Resources,$w.Resources)
    Initialize-DediDeckWindowPresentation $w
    $codes=@('en','af','de','es','fr')
    $lang=$w.FindName('LanguageChoice');$contrast=$w.FindName('ContrastChoice')
    $lang.SelectedIndex=[array]::IndexOf($codes,$script:appearance.Language);$contrast.IsChecked=$script:appearance.HighContrast
    $w.Tag=[pscustomobject]@{Codes=$codes}
    $w.FindName('FirstHint').Visibility=if($FirstLaunch){'Visible'}else{'Collapsed'}
    $lang.Add_SelectionChanged({param($sender,$e)
        $d=[Windows.Window]::GetWindow($sender);if(!$d -or $sender.SelectedIndex -lt 0){return}
        $dict=Get-CompanionLocale $d.Tag.Codes[$sender.SelectedIndex]
        foreach($pair in @(@('AppearanceTitle','Choose your language'),@('LanguageLabel','Language (preview)'),@('ContrastChoice','High contrast text'),@('PreviewNote','English remains available for untranslated text. Technical messages and tutorial are currently English.'),@('SaveAppearance','Save preferences'),@('CancelAppearance','Cancel'))){
            $control=$d.FindName($pair[0]);$v=if($dict.ContainsKey($pair[1])){$dict[$pair[1]]}else{$pair[1]}
            if($control -is [Windows.Controls.TextBlock]){$control.Text=$v}else{$control.Content=$v}
        }
    })
    # Raise selection change after window is loaded so an existing preview language is shown.
    $w.Add_Loaded({param($sender,$e)$l=$sender.FindName('LanguageChoice');$i=$l.SelectedIndex;$l.SelectedIndex=-1;$l.SelectedIndex=$i;[void]$l.Focus()})
    $w.FindName('SaveAppearance').Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$true})
    $w.FindName('CancelAppearance').Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$false})
    if($w.ShowDialog() -eq $true){
        if($lang.SelectedIndex -lt 0){return}
        $value=[pscustomobject]@{Language=$codes[$lang.SelectedIndex];Scale=100;HighContrast=($contrast.IsChecked -eq $true);Chosen=$true}
        Save-CompanionAppearance $script:appearancePath $value
        $script:appearance=$value;Apply-CompanionAppearance
    }
}
