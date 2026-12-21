if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
# Optional read-only beginner assistance for the native WPF shell.
$script:beginnerHelp = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'BeginnerHelp.json') -Raw -Encoding UTF8 | ConvertFrom-Json
function Get-HelpEntry($Map,[string]$Key){
    $entry=$Map.PSObject.Properties[$Key]
    if($null -ne $entry){return [string]$entry.Value}
    return ''
}
function Set-CompanionTip($Element,[string]$Text){
    if($null -ne $Element -and $Text){[CompanionHelpTip]::Apply($script:modernWindow,$Element,$Text)}
}
function Initialize-BeginnerTips {
    $data=$script:beginnerHelp
    foreach($key in $script:modernNav.Keys){Set-CompanionTip $script:modernNav[$key].Button (Get-HelpEntry $data.navigation $key)}
    foreach($item in $data.dashboard.PSObject.Properties){
        $element=if($script:modernNodes.ContainsKey($item.Name)){$script:modernNodes[$item.Name]}else{$script:modernWindow.FindName($item.Name)}
        if($element){Set-CompanionTip $element ([string]$item.Value)}
    }
    # Match input controls by their original object identity, never by a password or value.
    $fieldMap=@{}
    foreach($item in $data.fields.PSObject.Properties){
        $var=Get-Variable -Scope Script -Name $item.Name -ErrorAction SilentlyContinue
        if($null -ne $var -and $null -ne $var.Value){$fieldMap[$var.Value]=[string]$item.Value}
    }
    foreach($key in $script:modernPanels.Keys){
        foreach($binding in $script:modernPanels[$key].Bindings){
            $source=$binding.Source;$tip=''
            if($source -is [Windows.Forms.Button] -or $source -is [Windows.Forms.CheckBox]){
                $tip=Get-HelpEntry $data.buttons (('{0}|{1}|{2}' -f $key,$source.Text,$source.Top))
                if(!$tip){$tip=Get-HelpEntry $data.buttons (('{0}|{1}' -f $key,$source.Text))}
                if(!$tip){$tip=Get-HelpEntry $data.buttons $source.Text}
            }elseif($fieldMap.ContainsKey($source)){$tip=$fieldMap[$source]}
            if($tip){
                Set-CompanionTip $binding.Editor $tip
                if($binding.SecretEditor){Set-CompanionTip $binding.SecretEditor $tip}
            }
        }
    }
}
function Update-BeginnerStep($Dialog){
    $state=$Dialog.Tag;$steps=$script:beginnerHelp.steps;$i=[int]$state.Index
    $step=$steps[$i]
    $Dialog.FindName('StepTitle').Text=[string]$step.title
    $Dialog.FindName('StepCounter').Text=('Step {0} of {1}  /  {2}' -f ($i+1),$steps.Count,$step.page)
    $Dialog.FindName('StepProgress').Maximum=$steps.Count
    $Dialog.FindName('StepProgress').Value=$i+1
    $body=[string]$step.body
    if($step.title -eq 'Check your PC before hosting' -and $script:readinessSummary){$body+="`r`n`r`nCurrent local assessment: $script:readinessSummary"}
    $Dialog.FindName('StepBody').Text=$body
    $Dialog.FindName('StepDetail').Text=[string]$step.detail
    $Dialog.FindName('OpenSection').Content=('Open '+$step.page)
    $Dialog.FindName('BackStep').IsEnabled=($i -gt 0)
    $Dialog.FindName('NextStep').Content=if($i -eq $steps.Count-1){'Finish'}else{'Next'}
    $Dialog.FindName('StepScroll').ScrollToTop()
}
function New-BeginnerWindow {
    $reader=[System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'BeginnerTutorial.xaml'))
    try{$dialog=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($script:modernWindow.IsLoaded){$dialog.Owner=$script:modernWindow}
    $dialog.Width=[Math]::Min($dialog.Width,[System.Windows.SystemParameters]::WorkArea.Width)
    $dialog.Height=[Math]::Min($dialog.Height,[System.Windows.SystemParameters]::WorkArea.Height)
    [CompanionThemeResources]::CopyScrollStyle($script:modernWindow.Resources,$dialog.Resources)
    foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ButtonBg','HoverBg','BorderBrushSoft','ScrollTrack','ScrollThumb')){
        [CompanionThemeResources]::SetBrush($dialog.Resources,$key,$script:modernWindow.Resources[$key].Color.ToString())
    }
    Initialize-DediDeckWindowPresentation $dialog
    $dialog.Tag=[pscustomobject]@{Index=0;GoPage=''}
    $dialog.FindName('BackStep').Add_Click({param($sender,$e)$w=[Windows.Window]::GetWindow($sender);if($w.Tag.Index -gt 0){$w.Tag.Index--;Update-BeginnerStep $w}})
    $dialog.FindName('NextStep').Add_Click({param($sender,$e)$w=[Windows.Window]::GetWindow($sender);if($w.Tag.Index -ge $script:beginnerHelp.steps.Count-1){$w.DialogResult=$true}else{$w.Tag.Index++;Update-BeginnerStep $w}})
    $dialog.FindName('SkipGuide').Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$false})
    $dialog.FindName('OpenSection').Add_Click({param($sender,$e)$w=[Windows.Window]::GetWindow($sender);$w.Tag.GoPage=[string]$script:beginnerHelp.steps[$w.Tag.Index].page;$w.DialogResult=$true})
    Update-BeginnerStep $dialog
    return $dialog
}
function Show-BeginnerTutorial {
    $dialog=New-BeginnerWindow
    [void]$dialog.ShowDialog()
    # The marker is independent of the server profile, and records only that the optional guide was offered.
    try{if($homeDir){[IO.File]::WriteAllText((Join-Path $homeDir 'beginner-guide-seen-v1.txt'),'seen')}}catch{Log ('Tutorial preference could not be saved: '+$_.Exception.Message)}
    if($dialog.Tag.GoPage){
        foreach($page in $tabs.TabPages){if($page.Text -ceq $dialog.Tag.GoPage){$tabs.SelectedTab=$page;Show-ModernPage $page;break}}
    }
}
function Show-BeginnerOnFirstRun {
    if($homeDir -and !(Test-Path -LiteralPath (Join-Path $homeDir 'beginner-guide-seen-v1.txt'))){Show-BeginnerTutorial}
}
