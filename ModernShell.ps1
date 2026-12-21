if(!(Get-Command Initialize-ContextTips -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
# Native WPF shell. Hidden legacy controls retain their engine bindings.
# All visible management pages use native WPF controls.
Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml
if([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'Launch Companion through the supplied STA batch file.'}
$script:modernPanels=@{}
$script:modernNav=@{}
$script:modernNodes=@{}
$script:modernPage=$null
$script:modernReady=$false
if(!(Get-Command New-CompanionAppearance -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Accessibility-Core.ps1')}
if(!(Get-Command Get-CompanionLocale -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Locale-Core.ps1')}
if(!$script:appearance){$script:appearance=New-CompanionAppearance}
$script:companionLocale=Get-CompanionLocale $script:appearance.Language
$script:modernRamHistory=New-Object 'System.Collections.Generic.List[double]'
$script:modernApp=New-Object System.Windows.Application
$script:modernApp.ShutdownMode=[System.Windows.ShutdownMode]::OnMainWindowClose
$reader=[System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModernShell.xaml'))
try{$script:modernWindow=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
foreach($id in @('BrandIcon','GameLibraryButton','EasyGameLibraryButton','ThemeToggle','HeaderSupport','TutorialButton','Navigation','PageTitle','PageSubtitle','StateDot','HeaderState','DashboardView','AdvancedView','NativeHost','CpuValue','MemValue','RamValue','CpuLine','RamLine','GuardianValue','AgentValue','BackupValue','SaveValue','StartServer','StopServer','BackupServer','LogServer','InviteServer','TrayServer','SetupServer','FolderServer','ActivityView','ReadinessValue','ReadinessOpen','StartupPanel','StartupTitle','StartupGauge','StartupDetail','StartupBody','StartupDismiss','StartupLog','RedditCommunity')){
    $node=$script:modernWindow.FindName($id)
    if($null -eq $node){throw "Missing WPF control: $id"}
    $script:modernNodes[$id]=$node
}
$script:modernWindow.Width=[Math]::Min($script:modernWindow.Width,[System.Windows.SystemParameters]::WorkArea.Width)
$script:modernWindow.Height=[Math]::Min($script:modernWindow.Height,[System.Windows.SystemParameters]::WorkArea.Height)
try{
    $uri=[Uri](Join-Path $PSScriptRoot 'Companion.ico')
    $decoder=[Windows.Media.Imaging.BitmapDecoder]::Create($uri,[Windows.Media.Imaging.BitmapCreateOptions]::None,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
    $img=$decoder.Frames|Sort-Object PixelWidth -Descending|Select-Object -First 1;$img.Freeze()
    $script:modernWindow.Icon=$img;$script:modernNodes.BrandIcon.Source=$img
}catch{}
# Shared native theme handling for the main window and our modal windows.
function Set-ModernTitleBar {Set-DediDeckWindowChrome $script:modernWindow}
# Write native WPF brushes inside CLR code. ResourceDictionary accepts object values;
# assigning a PowerShell-wrapped brush through its indexer can invalidate a DynamicResource.
# Resolve compiler references from the actual WPF assemblies loaded on this machine.
if (-not ('CompanionThemeResources' -as [type])) {
    $themeRefs = @(
        [System.Windows.ResourceDictionary].Assembly.Location
        [System.Windows.Media.SolidColorBrush].Assembly.Location
        [System.Windows.DependencyObject].Assembly.Location
        [System.Xaml.XamlReader].Assembly.Location
        [System.ComponentModel.TypeConverter].Assembly.Location
    ) | Select-Object -Unique
    Add-Type -ReferencedAssemblies $themeRefs -TypeDefinition @'
using System;
using System.Windows;
using System.Windows.Media;
public static class CompanionThemeResources {
    public static void SetBrush(ResourceDictionary resources, string key, string hex) {
        Color color = (Color)ColorConverter.ConvertFromString(hex);
        SolidColorBrush brush = new SolidColorBrush(color);
        brush.Freeze();
        resources[key] = brush;
    }
    public static void CopyScrollStyle(ResourceDictionary source, ResourceDictionary target) {
        Type key=typeof(System.Windows.Controls.Primitives.ScrollBar);
        if(source.Contains(key)) target[key]=source[key];
    }
}
'@
}
function Set-ModernTheme([string]$Theme){
    if(!$script:modernWindow){return}
    $colors=if($Theme -eq 'Light'){
        @{AppBg='#EDF2F6';SidebarBg='#E2EAF1';CardBg='#FFFFFF';BorderBrushSoft='#D0DCE5';TextBrush='#172839';MutedBrush='#52687B';GoldBrush='#8A5A16';AccentBrush='#006E75';ActiveNav='#C4E1E4';ButtonBg='#E2EBF2';HoverBg='#CFDFEA';StartBg='#19694F';StopBg='#983E47';ActionText='#FFFFFF';GridBrush='#CFDBE6';RamBrush='#6356A5';StatusGreen='#16734A';StatusYellow='#986100';StatusRed='#B32635';ScrollTrack='#DCE5EB';ScrollThumb='#7894A7'}
    }else{
        @{AppBg='#0C141D';SidebarBg='#111D29';CardBg='#172430';BorderBrushSoft='#263847';TextBrush='#E6EEF5';MutedBrush='#A7B7C7';GoldBrush='#E1B464';AccentBrush='#56DACC';ActiveNav='#1B424C';ButtonBg='#243A4A';HoverBg='#375268';StartBg='#1E6851';StopBg='#592D38';ActionText='#F0F8F7';GridBrush='#344657';RamBrush='#9CAAFB';StatusGreen='#42DF83';StatusYellow='#F9C744';StatusRed='#F05252';ScrollTrack='#1B2C39';ScrollThumb='#58798B'}
    }
    if($script:appearance.HighContrast){$colors.MutedBrush=$colors.TextBrush}
    foreach($key in $colors.Keys){[CompanionThemeResources]::SetBrush($script:modernWindow.Resources,[string]$key,[string]$colors[$key])}
    $script:modernNodes.ThemeToggle.Content=if($Theme -eq 'Dark'){Get-CompanionText 'Light theme'}else{Get-CompanionText 'Dark theme'}
    Set-ModernTitleBar
    if(Get-Command Sync-DediDeckFleetTheme -ErrorAction SilentlyContinue){try{Sync-DediDeckFleetTheme}catch{Log ('Fleet theme refresh: '+$_.Exception.Message)}}
    if($script:beginnerHelp){try{Initialize-BeginnerTips}catch{Log ('Help refresh: '+$_.Exception.Message)}}
}
# Compile typed view adapter using framework assemblies already present on Windows.
if (-not ('CompanionNativePage' -as [type])) {
    $nativeRefs=@(
        [System.Windows.ResourceDictionary].Assembly.Location
        [System.Windows.Media.SolidColorBrush].Assembly.Location
        [System.Windows.DependencyObject].Assembly.Location
        [System.Xaml.XamlReader].Assembly.Location
        [System.Windows.Forms.Control].Assembly.Location
        [System.Drawing.Color].Assembly.Location
        [System.Linq.Enumerable].Assembly.Location
        [System.ComponentModel.TypeConverter].Assembly.Location
        [System.Windows.Automation.AutomationProperties].Assembly.Location
    ) | Select-Object -Unique
    Add-Type -ReferencedAssemblies $nativeRefs -Path (Join-Path $PSScriptRoot 'NativePages.cs')
}
foreach($page in $tabs.TabPages){
    if($page -eq $dash){continue}
    $native=New-Object CompanionNativePage -ArgumentList $script:modernWindow,$page
    $script:modernPanels[$page.Text]=$native
    foreach($button in $native.Buttons){
        $button.Add_Click({param($sender,$eventArgs)
            try {
                $source=$sender.Tag
                if(!$source.Enabled){return}
                $action=$source.Tag
                if($action -isnot [scriptblock]){throw 'No action registered for this control.'}
                $script:autoActionBusy=$true; & $action
            }catch{Msg $_.Exception.Message}finally{$script:autoActionBusy=$false;Sync-NativePages;Sync-ModernActivity}
        })
    }
}
function Sync-NativePages {
    if($script:modernPanels.ContainsKey([string]$script:modernPage)){
        $script:modernPanels[$script:modernPage].Refresh()
        if(Get-Command Update-CompanionSettingsLabels -ErrorAction SilentlyContinue){Update-CompanionSettingsLabels}
    }
}
# Original simple 24x24 line icons; no external asset or icon-font dependency.
$icons=@{
    'Dashboard'='M 3,3 H 10 V 10 H 3 Z M 14,3 H 21 V 10 H 14 Z M 3,14 H 10 V 21 H 3 Z M 14,14 H 21 V 21 H 14 Z'
    'Install'='M 12,3 V 15 M 7,10 L 12,15 L 17,10 M 4,15 V 21 H 20 V 15'
    'Worlds'='M 12,2 A 10,10 0 1 1 11.99,2 M 2,12 H 22 M 12,2 C 5,7 5,17 12,22 C 19,17 19,7 12,2'
    'Settings'='M 4,6 H 20 M 4,12 H 20 M 4,18 H 20 M 8,3 V 9 M 16,9 V 15 M 10,15 V 21'
    'Network'='M 12,3 L 20,8 V 16 L 12,21 L 4,16 V 8 Z M 4,8 L 12,13 L 20,8 M 12,13 V 21'
    'Diagnostics'='M 2,12 H 6 L 9,5 L 13,19 L 16,12 H 22'
    'Playit'='M 3,9 Q 12,1 21,9 M 6,13 Q 12,7 18,13 M 9,17 Q 12,14 15,17 M 12,21 L 12.1,21'
    'Mods'='M 3,7 L 12,2 L 21,7 V 17 L 12,22 L 3,17 Z M 3,7 L 12,12 L 21,7 M 12,12 V 22 M 7.5,4.5 L 16.5,9.5'
    'Performance'='M 5,5 H 19 V 19 H 5 Z M 9,9 H 15 V 15 H 9 Z M 9,2 V 5 M 15,2 V 5 M 9,19 V 22 M 15,19 V 22 M 2,9 H 5 M 2,15 H 5 M 19,9 H 22 M 19,15 H 22'
    'Backups / Help'='M 12,2 L 21,6 V 12 Q 21,18 12,22 Q 3,18 3,12 V 6 Z M 8,12 L 11,15 L 16,9'
    'Live log'='M 3,4 H 21 V 20 H 3 Z M 7,8 L 11,12 L 7,16 M 13,16 H 17'
    'Administration'='M 4,5 H 20 V 19 H 4 Z M 8,9 H 16 M 8,13 H 13 M 16,16 L 18,18 L 22,14'
    'Community'='M 3,4 H 21 V 16 H 12 L 6,21 V 16 H 3 Z M 7,9 H 17 M 7,12 H 14'
    'Automation'='M 12,2 A 10,10 0 1 1 11.99,2 M 12,6 V 12 L 16,15'
    'Events'='M 5,17 H 19 L 17,14 V 9 A 5,5 0 0 0 7,9 V 14 Z M 10,20 Q 12,23 14,20'
}
$script:modernDescriptions=@{
    'Dashboard'='Live overview / server telemetry';'Install'='Server binaries, data paths and SteamCMD';'Worlds'='Compare, migrate and protect your prospects';'Settings'='Server name, passwords and session configuration';'Network'='Local access, ports and firewall assistance';'Diagnostics'='Read-only connectivity checks';'Playit'='Optional discovery tunnel';'Mods'='Mod Centre / install, enable and copy mods';'Performance'='Hardware readiness, CPU allocation, monitoring and Guardian';'Backups / Help'='Verified offline backups and recovery';'Live log'='Bounded read-only server log';'Events'='Recent Companion notifications';'Automation'='Session uptime, optional player monitoring, offline backups and reminders';'Administration'='Steam builds, advanced session policy and health advisories';'Community'='Private diagnostic summaries and feedback drafts'
}
function New-ModernNav([string]$Caption,$Page){
    $b=New-Object Windows.Controls.Button;$b.Style=$script:modernWindow.FindResource('NavButton');$b.Tag=$Page;$b.ToolTip=$Caption
    [Windows.Automation.AutomationProperties]::SetName($b,$Caption)
    $row=New-Object Windows.Controls.StackPanel;$row.Orientation='Horizontal'
    $path=New-Object Windows.Shapes.Path;$path.Data=[Windows.Media.Geometry]::Parse($icons[$Caption]);$path.Width=18;$path.Height=18;$path.Stretch='Uniform';$path.StrokeThickness=1.5;$path.StrokeLineJoin='Round';$path.StrokeStartLineCap='Round';$path.StrokeEndLineCap='Round';$path.Margin=New-Object Windows.Thickness(0,0,11,0)
    $path.SetResourceReference([Windows.Shapes.Shape]::StrokeProperty,'MutedBrush')
    $text=New-Object Windows.Controls.TextBlock;$text.Text=(Get-CompanionText $Caption);$text.TextWrapping='Wrap';$text.MaxWidth=125;$text.VerticalAlignment='Center';$text.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'MutedBrush')
    [void]$row.Children.Add($path);[void]$row.Children.Add($text);$b.Content=$row
    $b.Add_Click({param($sender,$eventArgs)try{$tabs.SelectedTab=$sender.Tag;Show-ModernPage $sender.Tag}catch{Msg $_.Exception.Message}})
    $script:modernNav[$Caption]=[pscustomobject]@{Button=$b;Icon=$path;Text=$text}
    [void]$script:modernNodes.Navigation.Children.Add($b)
}
foreach($page in $tabs.TabPages){
    $group=switch($page.Text){'Dashboard'{'OVERVIEW'};'Install'{'SERVER'};'Network'{'CONNECTIVITY'};'Mods'{'TOOLS'};'Live log'{'MONITORING'};default{$null}}
    if($group){$g=New-Object Windows.Controls.TextBlock;$g.Tag=$group;$g.Text=(Get-CompanionText $group);$g.Style=$script:modernWindow.FindResource('Eyebrow');$g.Margin=New-Object Windows.Thickness(10,8,0,3);[void]$script:modernNodes.Navigation.Children.Add($g)}
    New-ModernNav $page.Text $page
}
function Show-ModernPage($Page){
    if(!$Page -or !$script:modernWindow){return}
    $caption=[string]$Page.Text
    if($script:modernPage -ceq $caption){return}
    $script:modernNodes.NativeHost.Content=$null
    $isDash=$Page -eq $dash
    $isEasy=($isDash -and $script:companionMode -ceq 'Easy')
    $script:modernWindow.FindName('EasyView').Visibility=if($isEasy){'Visible'}else{'Collapsed'}
    $script:modernNodes.DashboardView.Visibility=if($isDash -and !$isEasy){'Visible'}else{'Collapsed'}
    $script:modernNodes.AdvancedView.Visibility=if($isDash){'Collapsed'}else{'Visible'}
    if(!$isDash){$script:modernPanels[$caption].Refresh();$script:modernPanels[$caption].Attach($script:modernNodes.NativeHost);$script:modernNodes.AdvancedView.ScrollToTop()}
    $script:modernNodes.PageTitle.Text=if($isEasy){'Easy Mode'}else{Get-CompanionText $caption};$script:modernNodes.PageSubtitle.Text=if($isEasy){'Guided setup and everyday tasks'}else{$script:modernDescriptions[$caption]}
    foreach($key in $script:modernNav.Keys){
        $entry=$script:modernNav[$key];$active=$key -ceq $caption
        if($active){$entry.Button.SetResourceReference([Windows.Controls.Control]::BackgroundProperty,'ActiveNav')}else{$entry.Button.Background=[Windows.Media.Brushes]::Transparent}
        $entry.Icon.SetResourceReference([Windows.Shapes.Shape]::StrokeProperty,$(if($active){'AccentBrush'}else{'MutedBrush'}))
        $entry.Text.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$(if($active){'AccentBrush'}else{'MutedBrush'}))
        $entry.Text.FontWeight=if($active){'SemiBold'}else{'Normal'}
    }
    $script:modernPage=$caption
    if($Page -eq $logTab){Refresh-DashboardLog -Force}elseif($Page -eq $eventsTab){Refresh-DashboardEvents -Force}
    Sync-NativePages
    if($isEasy){Update-EasyDashboard}
    if($isDash -and (Get-Command Update-IntelligenceDashboard -ErrorAction SilentlyContinue)){try{Update-IntelligenceDashboard}catch{Log 'Server health advice temporarily unavailable.'}}
}
function Get-ModernGraphGeometry($Samples){
    # 60 fixed slots, right aligned, missing observations break the line.
    $geo=New-Object Windows.Media.StreamGeometry
    $ctx=$geo.Open()
    try{
        $prev=$false
        for($i=0;$i -lt $Samples.Count;$i++){
            $v=[double]$Samples[$i]
            if([double]::IsNaN($v) -or [double]::IsInfinity($v)){$prev=$false;continue}
            $x=38+514*(60-$Samples.Count+$i)/59.0;$y=132-120*[Math]::Min(100,[Math]::Max(0,$v))/100.0
            $point=New-Object Windows.Point($x,$y)
            if($prev){$ctx.LineTo($point,$true,$false)}else{$ctx.BeginFigure($point,$false,$false);$ctx.LineTo((New-Object Windows.Point(($x+0.01),$y)),$true,$false)}
            $prev=$true
        }
    }finally{$ctx.Close()}
    $geo.Freeze();return $geo
}
function Update-StartupPanel {
    if(!$script:modernWindow){return}
    $n=$script:modernNodes;$state=$script:startupMilestones
    if(!$state -or $state.Dismissed -or $state.State -eq 'Cancelled' -or ($state.State -eq 'Ready' -and ((Get-Date)-$state.Changed).TotalSeconds -gt 12)){$n.StartupPanel.Visibility='Collapsed';return}
    $view=Get-StartupMilestoneText $state (Get-Date)
    $n.StartupPanel.Visibility='Visible';$n.StartupTitle.Text=$view.Title;$n.StartupBody.Text=$view.Body;$n.StartupDetail.Text=$view.Detail;$n.StartupGauge.Value=$view.Stage
    $brush=switch($view.State){'Ready'{'StatusGreen'} 'Exited'{'StatusRed'} 'Unconfirmed'{'StatusYellow'} default{'AccentBrush'}}
    $n.StartupGauge.SetResourceReference([Windows.Controls.Control]::ForegroundProperty,$brush)
    $n.StartupTitle.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$brush)
}
function Update-ModernDashboard {
    if(!$script:modernWindow){return}
    if($tabs.SelectedTab -and $tabs.SelectedTab.Text -cne $script:modernPage){Show-ModernPage $tabs.SelectedTab}
    $n=$script:modernNodes
    $n.CpuValue.Text=$dashCpu.Text;$n.MemValue.Text=$dashMem.Text;$n.RamValue.Text=$dashRam.Text
    $n.HeaderState.Text=(Get-CompanionText $status.Text)
    $stateBrush=switch($status.Text){'SERVER RUNNING'{'StatusGreen'} 'SERVER STOPPED'{'StatusRed'} default{'StatusYellow'}}
    $n.StateDot.SetResourceReference([Windows.Shapes.Shape]::FillProperty,$stateBrush)
    $n.HeaderState.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$stateBrush)
    $n.HeaderState.ToolTip=switch($status.Text){'SERVER RUNNING'{'Verified local ICARUS discovery response; gameplay and remote connectivity are not proven.'} 'SHUTTING DOWN'{'Stop requested; waiting for actual process exit. No forced termination.'} 'SERVER STOPPED'{'No dedicated server process detected.'} default{'Server readiness is not confirmed. Check the local log and network diagnostics.'}}
    $n.GuardianValue.Text=$dashSession.Text;$n.AgentValue.Text=$dashAgent.Text;$n.BackupValue.Text=$dashBackup.Text;$n.SaveValue.Text=$saveLabel.Text
    $n.StartServer.IsEnabled=$startBtn.Enabled;$n.StopServer.IsEnabled=$stopBtn.Enabled
    $n.BackupServer.IsEnabled=(!$script:worker -and $startBtn.Enabled)
    # System RAM is derived from the existing culture-formatted cached telemetry (rounded GB).
    $ratio=[double]::NaN;$used=0.0;$total=0.0
    if($dashRam.Text -match '^\s*([^/]+)/\s*(.*?)\s*GB\s*$'){
        if([double]::TryParse($Matches[1],[ref]$used) -and [double]::TryParse($Matches[2],[ref]$total) -and $total -gt 0){$ratio=100*$used/$total}
    }
    $script:modernRamHistory.Add($ratio);if($script:modernRamHistory.Count -gt 60){$script:modernRamHistory.RemoveAt(0)}
    if($script:modernPage -eq 'Dashboard' -and $script:modernWindow.IsVisible){
        $n.CpuLine.Data=Get-ModernGraphGeometry $script:dashHistory
        $n.RamLine.Data=Get-ModernGraphGeometry $script:modernRamHistory
    }
    Sync-NativePages
    Update-EasyDashboard
    try{Update-IntelligenceDashboard $ratio}catch{Log 'Server health advice temporarily unavailable.'}
    Update-StartupPanel
    if(Get-Command Update-DediDeckFleetSummary -ErrorAction SilentlyContinue){try{Update-DediDeckFleetSummary}catch{}}
    Sync-ModernActivity
}
function Sync-ModernActivity {
    if(!$script:modernWindow){return}
    $view=$script:modernNodes.ActivityView
    if($view.Text -cne $activity.Text){$view.Text=$activity.Text;$view.ScrollToEnd()}
}
# Bridge dashboard actions to the exact existing functions and safety gates.
$actions=@{
    StartServer={Start-Server};StopServer={Stop-Server};BackupServer={[void](Backup);$script:dashLastBackup=[datetime]::MinValue};
    LogServer={$tabs.SelectedTab=$logTab;Show-ModernPage $logTab;Refresh-DashboardLog -Force};
    InviteServer={$ep=ConvertTo-QueryEndpoint $endpointField.Text;[Windows.Forms.Clipboard]::SetText($ep.Address);Msg 'Address copied. Share the join password separately.'};
    TrayServer={Hide-DashboardToTray};SetupServer={Show-SetupChecklist};FolderServer={Open-Folder (Join-Path $script:data 'Saved\Logs')};
    ReadinessOpen={foreach($page in $tabs.TabPages){if($page.Text -eq 'Performance'){$tabs.SelectedTab=$page;Show-ModernPage $page;break}}};
    ThemeToggle={if($script:dashTheme -eq 'Dark'){Set-DashboardTheme 'Light'}else{Set-DashboardTheme 'Dark'}}
}
foreach($key in $actions.Keys){$b=$script:modernNodes[$key];$b.Tag=$actions[$key];$b.Add_Click({param($sender,$eventArgs)try{$script:autoActionBusy=$true;& $sender.Tag}catch{Msg $_.Exception.Message}finally{$script:autoActionBusy=$false;Sync-ModernActivity}})}
# Optional support is a user-initiated browser link, independent of all server actions.
function Test-ModernSupportUrl([string]$Url){return ($Url -cmatch '^https://ko-fi\.com/[A-Za-z0-9_-]{1,80}/?$')}
$script:modernNodes.HeaderSupport.IsEnabled=(Test-ModernSupportUrl $script:supportUrl)
$script:modernNodes.HeaderSupport.Add_Click({param($sender,$eventArgs)
    if(!$sender.IsEnabled -or !(Test-ModernSupportUrl $script:supportUrl)){return}
    try{Start-Process -FilePath $script:supportUrl}catch{Msg ('Could not open Ko-fi: '+$_.Exception.Message)}
})
$script:modernNodes.StartupDismiss.Add_Click({if($script:startupMilestones){$script:startupMilestones.Dismissed=$true};Update-StartupPanel})
$script:modernNodes.StartupLog.Add_Click({try{$tabs.SelectedTab=$logTab;Show-ModernPage $logTab;Refresh-DashboardLog -Force}catch{Msg $_.Exception.Message}})
$script:modernNodes.RedditCommunity.Add_Click({try{Start-Process -FilePath 'https://www.reddit.com/r/DediDeck/'}catch{Msg 'Could not open Reddit in your browser.'}})
$tabs.Add_SelectedIndexChanged({try{Show-ModernPage $tabs.SelectedTab}catch{Log ('Navigation: '+$_.Exception.Message)}})
# The catalogue is a read-only modal; opening or selecting a preview does not call any server action.
try{
    . (Join-Path $PSScriptRoot 'GameLibrary-UI.ps1')
    . (Join-Path $PSScriptRoot 'Valheim-UI.ps1')
    . (Join-Path $PSScriptRoot 'Windrose-UI.ps1')
    . (Join-Path $PSScriptRoot 'Minecraft-UI.ps1')
    . (Join-Path $PSScriptRoot 'Bedrock-UI.ps1')
    . (Join-Path $PSScriptRoot 'Fleet-UI.ps1')
    foreach($id in @('GameLibraryButton','EasyGameLibraryButton')){
        $script:modernNodes[$id].Add_Click({try{Show-GameLibrary}catch{Msg ('Game library unavailable: '+$_.Exception.Message)}})
    }
}catch{foreach($id in @('GameLibraryButton','EasyGameLibraryButton')){$script:modernNodes[$id].IsEnabled=$false};Log ('Game library unavailable: '+$_.Exception.Message)}
# Keep help independent of the backend and let the original shell run if optional help fails.
try{
    . (Join-Path $PSScriptRoot 'BeginnerHelp.ps1')
    $script:modernNodes.TutorialButton.Add_Click({try{Show-BeginnerTutorial}catch{Msg ('Tutorial unavailable: '+$_.Exception.Message)}})
}catch{$script:modernNodes.TutorialButton.IsEnabled=$false;Log ('Optional help unavailable: '+$_.Exception.Message)}
. (Join-Path $PSScriptRoot 'Accessibility-UI.ps1')
. (Join-Path $PSScriptRoot 'Easy-UI.ps1')
. (Join-Path $PSScriptRoot 'Intelligence-UI.ps1')
Set-ModernTheme $script:dashTheme
Set-CompanionMode $script:companionMode
Apply-CompanionAppearance
$scrollTop=$script:modernWindow.FindName('ScrollTop')
$scrollTop.Add_Click({if($script:modernPage -eq 'Dashboard'){if($script:companionMode -ceq 'Easy'){$script:easyNodes.EasyView.ScrollToTop()}else{$script:modernNodes.DashboardView.ScrollToTop()}}else{$script:modernNodes.AdvancedView.ScrollToTop()}})
Register-DediDeckWindowChrome $script:modernWindow
$script:modernWindow.Add_ContentRendered({
    if($script:modernReady){return};$script:modernReady=$true
    if(!$script:appearance.Chosen -and $script:appearancePath){try{Show-CompanionAppearance -FirstLaunch}catch{Log ('Appearance chooser: '+$_.Exception.Message)}}
    try{Show-FirstCompanionMode}catch{Log ('Mode chooser: '+$_.Exception.Message)}
    try{Initialize-Performance;if(Get-Command Initialize-QualityUI -ErrorAction SilentlyContinue){Initialize-QualityUI};Refresh-Net;Refresh-Status;Update-ModernDashboard}catch{Log ('Initial monitor: '+$_.Exception.Message)}
    Log 'Ready. WPF shell active. Existing server settings have not been changed.'
    if($script:companionMode -ceq 'Advanced' -and !(Test-Path -LiteralPath $script:exe)){$tabs.SelectedTab=$setup;Show-ModernPage $setup}
    Sync-ModernActivity;$timer.Start()
    if($script:beginnerHelp -and $script:companionMode -ceq 'Advanced'){try{Show-BeginnerOnFirstRun}catch{Log ('Optional tutorial: '+$_.Exception.Message)}}
})
$script:modernWindow.Add_Closing($closeGuard)
# WPF application dispatcher remains alive while the window is hidden in the tray.

$script:nativeRefreshTimer=New-Object Windows.Threading.DispatcherTimer
$script:nativeRefreshTimer.Interval=[TimeSpan]::FromMilliseconds(500)
$script:nativeRefreshTimer.Add_Tick({try{if($script:modernWindow.IsVisible){Sync-NativePages}}catch{Log ('Native page refresh: '+$_.Exception.Message);$script:nativeRefreshTimer.Stop()}})
$script:modernWindow.Add_Closed({$script:nativeRefreshTimer.Stop()})
$script:nativeRefreshTimer.Start()

# Themed modal notice/confirmation. If initialization fails, callers use the standard WPF dialog.
function Show-NativeDialog([string]$Message,[bool]$Confirm=$false,[string]$Heading='', [string]$AcceptLabel='Yes, continue', [string]$CancelLabel='No, cancel',$Owner=$script:modernWindow){
    $dialogReader=[System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModernDialog.xaml'))
    try{$dialog=[Windows.Markup.XamlReader]::Load($dialogReader)}finally{$dialogReader.Dispose()}
    $dialog.Owner=$Owner
    [CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$dialog.Resources)
    foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ButtonBg','HoverBg','BorderBrushSoft','ScrollTrack','ScrollThumb')){
        $hex=$Owner.Resources[$key].Color.ToString()
        [CompanionThemeResources]::SetBrush($dialog.Resources,$key,$hex)
    }
    Initialize-DediDeckWindowPresentation $dialog
    $dialog.FindName('DialogHeading').Text=if($Heading){$Heading}elseif($Confirm -and $Message.StartsWith('WARNING:')){'Players may be connected'}elseif($Confirm){'Confirm action'}else{'Notice'}
    $dialog.FindName('DialogBody').Text=$Message
    $yes=$dialog.FindName('AcceptAction');$no=$dialog.FindName('CancelAction')
    $yes.Content=$AcceptLabel;$no.Content=if($Confirm){$CancelLabel}else{'Close'}
    if(!$Confirm){$yes.Visibility='Collapsed'}
    $yes.Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$true})
    $no.Add_Click({param($sender,$e)[Windows.Window]::GetWindow($sender).DialogResult=$false})
    $dialog.Add_Loaded({param($sender,$e)[void]$sender.FindName('CancelAction').Focus()})
    return ($dialog.ShowDialog() -eq $true)
}
