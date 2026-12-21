# Windows-only, isolated WPF smoke test. No real server paths, saves or profiles are read/written.
# Run: powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\Test-ModernShell.ps1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Startup-Core.ps1')
. (Join-Path $PSScriptRoot 'Core.ps1')
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
foreach($file in Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File){
    $source=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    Expect ($source -notmatch '[\u2018-\u201F]') ('No smart quotes in '+$file.Name)
    $tokens=$null;$errors=$null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    Expect ($errors.Count -eq 0) ('Parse '+$file.Name+': '+($errors.Message -join '; '))
}
$form=New-Object Windows.Forms.Form
$tabs=New-Object Windows.Forms.TabControl;$form.Controls.Add($tabs)
$pages=@{}
foreach($name in @('Dashboard','Install','Worlds','Settings','Network','Diagnostics','Playit','Mods','Performance','Backups / Help','Live log','Events','Automation','Administration','Community')){
    $page=New-Object Windows.Forms.TabPage;$page.Text=$name;$page.AutoScroll=$true;$page.AutoScrollMinSize=New-Object Drawing.Size(842,446);$tabs.TabPages.Add($page);$pages[$name]=$page
}
$dash=$pages.Dashboard;$setup=$pages.Install;$logTab=$pages['Live log'];$eventsTab=$pages.Events
$fixture=New-Object Windows.Forms.TextBox;$fixture.SetBounds(18,18,180,30);$fixture.Text='fixture';$setup.Controls.Add($fixture)
$installField=$fixture
$testButton=New-Object Windows.Forms.Button;$testButton.SetBounds(20,65,150,38);$testButton.Text='Apply paths';$testButton.Tag={$script:fixtureAction++};$setup.Controls.Add($testButton)
$password=New-Object Windows.Forms.TextBox;$password.SetBounds(18,112,180,30);$password.UseSystemPasswordChar=$true;$password.Text='fixture secret';$setup.Controls.Add($password)
$joinField=$password
$revealFixture=New-Object Windows.Forms.CheckBox;$revealFixture.SetBounds(18,150,200,28);$revealFixture.Text='Reveal';$setup.Controls.Add($revealFixture);$revealFixture.Add_CheckedChanged({$password.UseSystemPasswordChar=!$revealFixture.Checked})
$listFixture=New-Object Windows.Forms.ListBox;$listFixture.SetBounds(18,190,350,100);[void]$listFixture.Items.Add('first');[void]$listFixture.Items.Add('second');$setup.Controls.Add($listFixture)
$comboFixture=New-Object Windows.Forms.ComboBox;$comboFixture.DropDownStyle='DropDownList';$comboFixture.SetBounds(18,305,180,29);[void]$comboFixture.Items.Add('Default');[void]$comboFixture.Items.Add('Balanced');$comboFixture.SelectedIndex=0;$setup.Controls.Add($comboFixture)
$script:bg=[Drawing.Color]::FromArgb(12,20,29);$script:ink=[Drawing.Color]::White;$script:dashTheme='Dark';$script:dashHistory=New-Object 'System.Collections.Generic.List[double]'
$activity=New-Object Windows.Forms.TextBox;$activity.Multiline=$true;$activity.Text='fixture log';$form.Controls.Add($activity)
$dashCpu=New-Object Windows.Forms.Label;$dashCpu.Text='12.5%';$dashMem=New-Object Windows.Forms.Label;$dashMem.Text='2 GB';$dashRam=New-Object Windows.Forms.Label;$dashRam.Text=('{0:N1}/{1:N1} GB' -f 8,32)
$status=New-Object Windows.Forms.Label;$status.Text='SERVER STOPPED';$dashSession=New-Object Windows.Forms.Label;$dashAgent=New-Object Windows.Forms.Label;$dashBackup=New-Object Windows.Forms.Label;$saveLabel=New-Object Windows.Forms.Label
$startBtn=New-Object Windows.Forms.Button;$stopBtn=New-Object Windows.Forms.Button;$stopBtn.Enabled=$false
$timer=New-Object Windows.Forms.Timer;$closeGuard={}
$script:fixtureAction=0
$script:supportUrl='https://ko-fi.com/otopccut'
$script:fixtureSupportOpens=0;$script:fixtureSupportTarget=''
function Start-Process([string]$FilePath){$script:fixtureSupportOpens++;$script:fixtureSupportTarget=$FilePath}
function Start-Server {$script:fixtureAction++}
function Stop-Server {$script:fixtureAction--}
function Refresh-DashboardLog([switch]$Force){}
function Refresh-DashboardEvents([switch]$Force){}
function Log([string]$s){$activity.AppendText("`r`n$s")}
function Msg([string]$s){throw $s}
try{
    . (Join-Path $PSScriptRoot 'ModernShell.ps1')
    $script:appearance=ConvertTo-CompanionAppearance ([pscustomobject]@{Language='af';Scale=150;HighContrast=$true;Chosen=$true});Apply-CompanionAppearance
    Expect ($script:appearance.Scale -eq 100) 'Legacy zoom ignored'
    Expect ($script:modernNav.Settings.Text.Text -eq (Get-CompanionText 'Settings') -and $script:modernNav.ContainsKey('Settings')) 'Localized labels preserve navigation ID'
    Expect ($script:modernWindow.Resources['MutedBrush'].Color -eq $script:modernWindow.Resources['TextBrush'].Color) 'High contrast text resource'
    $script:appearance=New-CompanionAppearance;Apply-CompanionAppearance
    $root=$script:modernWindow.FindName('MainRoot')
    Expect ([object]::ReferenceEquals($script:modernWindow.Content,$root)) 'Main layout is direct window content'
    Expect ([double]::IsNaN($root.Width) -and $root.HorizontalAlignment -eq 'Stretch') 'Main layout uses automatic stretching width'
    foreach($w in @(1000.0,1600.0,1100.0)){
        $root.Measure([Windows.Size]::new($w,760.0))
        $root.Arrange([Windows.Rect]::new(0.0,0.0,$w,760.0))
        Expect ([Math]::Abs($root.ActualWidth-($w-28.0)) -lt 2.0) ("Main layout fills available width $w")
    }
    Expect ($script:modernNodes.Count -eq 40) 'Every named WPF control resolves'
    Expect ($script:modernNodes.StateDot.Width -eq 16 -and $script:modernNodes.StateDot.Height -eq 16) 'Larger state indicator'
    Expect ($null -ne $script:modernWindow.FindName('ScrollTop')) 'Scroll to top action present'
    $scrollStyle=$script:modernWindow.FindResource([Windows.Controls.Primitives.ScrollBar])
    Expect ($scrollStyle -is [Windows.Style]) 'Themed scrollbar style resolves'
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        foreach($k in @('StatusGreen','StatusYellow','StatusRed','ScrollTrack','ScrollThumb')){Expect ($script:modernWindow.Resources[$k] -is [Windows.Media.SolidColorBrush]) ($theme+' brush: '+$k)}
        foreach($state in @('SERVER RUNNING','SHUTTING DOWN','SERVER STOPPED')){
            $status.Text=$state;Update-ModernDashboard
            $key=switch($state){'SERVER RUNNING'{'StatusGreen'} 'SERVER STOPPED'{'StatusRed'} default{'StatusYellow'}}
            Expect ($script:modernNodes.StateDot.Fill.Color -eq $script:modernWindow.Resources[$key].Color) ($theme+' status color '+$state)
        }
    }
    Set-ModernTheme 'Dark'
    $status.Text='SERVER STOPPED'
    $headerSupport=$script:modernNodes.HeaderSupport
    Expect ($headerSupport.IsEnabled) 'Header support enabled for valid configured URL'
    Expect ([object]::ReferenceEquals($headerSupport.Parent,$script:modernNodes.ThemeToggle.Parent) -and ($headerSupport.Parent.Children.IndexOf($headerSupport) -eq ($headerSupport.Parent.Children.IndexOf($script:modernNodes.ThemeToggle)+1))) 'Header support follows theme button'
    Expect ($null -ne $headerSupport.ToolTip) 'Header support explains optional donation'
    Expect ($script:modernWindow.FindName('HeaderCoffeeLabel').Text -ceq 'Buy me a coffee') 'Header uses full coffee label'
    Expect ($script:fixtureSupportOpens -eq 0) 'No browser opens at startup'
    $headerSupport.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureSupportOpens -eq 1 -and $script:fixtureSupportTarget -ceq 'https://ko-fi.com/otopccut') 'Header opens only configured public Ko-fi URL'
    foreach($invalid in @('', 'http://ko-fi.com/otopccut','https://ko-fi.com.evil.example/otopccut','https://ko-fi.com/otopccut?x=1')){
        $script:supportUrl=$invalid
        Expect (!(Test-ModernSupportUrl $invalid)) 'Invalid or missing support URL rejected'
        $headerSupport.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    }
    Expect ($script:fixtureSupportOpens -eq 1) 'Invalid URLs never open a browser'
    $script:supportUrl='https://ko-fi.com/otopccut';$headerSupport.IsEnabled=$false
    $headerSupport.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureSupportOpens -eq 1) 'Disabled support button cannot open browser even if event is raised'
    $headerSupport.IsEnabled=$true
    Expect ($script:fixtureAction -eq 0) 'Support does not run server actions'
    $script:modernNodes.RedditCommunity.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureSupportOpens -eq 2 -and $script:fixtureSupportTarget -ceq 'https://www.reddit.com/r/DediDeck/') 'Reddit only opens the fixed community URL'
    Expect ($script:modernNodes.StartupPanel.Visibility -eq 'Collapsed') 'Startup panel hidden until launch'
    $script:startupMilestones=New-StartupMilestones (Get-Date) 'C:\Fixture\Server' 27015
    Update-StartupPanel
    Expect ($script:modernNodes.StartupPanel.Visibility -eq 'Visible' -and $script:modernNodes.StartupGauge.Value -eq 2) 'Observed startup gauge appears'
    $script:startupMilestones.Stage=4;Update-StartupPanel
    Expect ($script:modernNodes.StartupGauge.Value -eq 4 -and $script:modernNodes.StartupBody.Text -match 'query port') 'Gauge renders actual milestones'
    $script:modernNodes.StartupDismiss.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:modernNodes.StartupPanel.Visibility -eq 'Collapsed' -and $script:startupMilestones.Dismissed -and $script:fixtureAction -eq 0) 'Hide is display-only, not shutdown'
    $script:startupMilestones=$null
    Expect ($script:modernNav.Count -eq 15) 'All 15 navigation destinations created'
    Expect ($null -ne $script:modernNodes.TutorialButton.ToolTip) 'Tutorial button has contextual tooltip'
    Expect ($script:modernNodes.GameLibraryButton.IsEnabled -and $script:modernNodes.GameLibraryButton.ToolTip.Content.Text -match 'planned games') 'Game library launcher is available with contextual help'
    function Test-LogicalAncestor($Element,$Expected){
        while($Element){if([object]::ReferenceEquals($Element,$Expected)){return $true};$Element=[Windows.LogicalTreeHelper]::GetParent($Element)}
        return $false
    }
    Expect ($null -ne $script:modernWindow.FindName('FleetSummary')) 'Advanced fleet overview exists'
    Expect ($null -ne $script:modernWindow.FindName('EasyFleetSummary')) 'Easy fleet overview exists'
    Expect (Test-LogicalAncestor $script:modernNodes.GameLibraryButton $script:modernNodes.DashboardView) 'Advanced game selector belongs to Dashboard'
    Expect (Test-LogicalAncestor $script:modernNodes.EasyGameLibraryButton $script:easyNodes.EasyView) 'Easy game selector belongs to Easy Dashboard'
    Expect (!(Test-LogicalAncestor $script:easyNodes.ModeSwitch $script:modernNodes.DashboardView) -and !(Test-LogicalAncestor $script:easyNodes.ModeSwitch $script:easyNodes.EasyView)) 'Mode switch stays outside both dashboards'
    Expect ($script:modernNodes.EasyGameLibraryButton.IsEnabled -and $script:modernNodes.EasyGameLibraryButton.ToolTip.Content.Text.Length -gt 20) 'Easy game selector has contextual help'
    Expect ((ConvertTo-DediDeckColorRef ([Windows.Media.Color]::FromRgb(12,20,29))) -eq 0x1D140C) 'Caption colours convert to native COLORREF byte order'

    $pageBefore=$script:modernPage;$modeBefore=$script:companionMode;$actionsBefore=$script:fixtureAction
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $library=New-GameLibraryWindow -Owner $script:modernWindow -ActiveGameId 'icarus'
        try{
            $games=$library.FindName('GameList');$continue=$library.FindName('ContinueGame')
            Expect ($games.Items.Count -eq 5) "Five game catalogue entries ($theme)"
            foreach($item in $games.Items){Expect ($null -ne $item.Content.Children[0].Source) "Bundled artwork for $($item.Tag)"}
            Expect ($null -ne $library.FindName('DetailArtwork').Source) 'Selected game artwork decoded' 
            Expect ($games.SelectedItem.Tag -ceq 'icarus' -and $continue.IsEnabled) 'ICARUS opens as current game'
            Expect ($library.Resources['TextBrush'].Color -eq $script:modernWindow.Resources['TextBrush'].Color) 'Library follows main theme'
            $mainChrome=Get-DediDeckChromePalette $script:modernWindow
            $libraryChrome=Get-DediDeckChromePalette $library
            Expect ($mainChrome.Dark -eq ($theme -eq 'Dark') -and $libraryChrome.Dark -eq $mainChrome.Dark) "Title-bar mode follows applied palette ($theme)"
            Expect ($libraryChrome.Caption -eq $mainChrome.Caption -and $libraryChrome.Text -eq $mainChrome.Text) 'Library caption and text use the main theme colours'

            $games.SelectedItem=@($games.Items | Where-Object {$_.Tag -ceq 'valheim'})[0]
            Update-GameLibraryDetails $library
            Expect ($continue.IsEnabled -and $continue.Content -eq 'Continue with Valheim') 'Valheim private workspace selectable'
            $games.SelectedItem=@($games.Items | Where-Object {$_.Tag -ceq 'windrose'})[0]
            Update-GameLibraryDetails $library
            Expect ($continue.IsEnabled -and $continue.Content -eq 'Continue with Windrose') 'Windrose private workspace selectable'
            $games.SelectedItem=@($games.Items | Where-Object {$_.Tag -ceq 'minecraft-java'})[0]
            Update-GameLibraryDetails $library
            Expect ($continue.IsEnabled -and $continue.Content -eq 'Continue with Minecraft Java Edition') 'Minecraft Java private workspace selectable'
            $games.SelectedItem=@($games.Items | Where-Object {$_.Tag -ceq 'minecraft-bedrock'})[0]
            Update-GameLibraryDetails $library
            Expect ($continue.IsEnabled -and $continue.Content -eq 'Continue with Minecraft Bedrock Edition') 'Bedrock private workspace selectable'
            $library.FindName('GameSearch').Text='Viking';Update-GameLibraryFilter $library
            Expect (@($games.Items|Where-Object {$_.Visibility -eq 'Visible'}).Count -eq 1 -and $games.SelectedItem.Tag -ceq 'valheim') 'Genre search selects visible game'
            $library.FindName('GameSearch').Text='unmatchedfixture';Update-GameLibraryFilter $library
            Expect (!$continue.IsEnabled -and !$games.SelectedItem) 'No results cannot activate a game'
            $library.FindName('GameSearch').Text='';Update-GameLibraryFilter $library
            Expect ($library.Tag -ceq 'icarus') 'Filtering and selecting never change current game'
            $games.SelectedIndex=0;Update-GameLibraryDetails $library
            Expect ($continue.IsEnabled -and $continue.Content -eq 'Continue with ICARUS') 'Can return to active ICARUS'
            Switch-GameResearchView $library
            Expect (!$continue.IsEnabled -and $library.FindName('ResearchList').Items.Count -eq 66) 'Research catalogue is read-only and complete'
            $library.FindName('ResearchSearch').Text='7 Days to Die';Update-GameResearchList $library
            Expect ($library.FindName('ResearchList').Items.Count -eq 1) 'Research name filter'
            Switch-GameResearchView $library
            Expect ($continue.IsEnabled -and $games.SelectedItem.Tag -ceq 'icarus') 'Research view does not change current selection'
        }finally{$library.Close()}
    }
    . (Join-Path $PSScriptRoot 'Valheim-UI.ps1')
    $valheimFixture=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckValheimUi_'+[guid]::NewGuid().ToString('N'))
    $valheimLayout=Get-ValheimLayout $valheimFixture
    $valheimSettings=New-ValheimSettings
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $valheim=New-ValheimWorkspace $script:modernWindow $valheimLayout $valheimSettings
        try{
            Expect ($valheim.FindName('ServerName').Text -eq $valheimSettings.Name -and $valheim.FindName('Port').Text -eq '2456') 'Valheim settings rendered'
            Expect (!$valheim.FindName('Start').IsEnabled -and !$valheim.FindName('Stop').IsEnabled) 'Valheim initial actions are locked'
            Expect (!$valheim.FindName('CopyInvite').IsEnabled -and !$valheim.FindName('CopyLocal').IsEnabled -and !$valheim.FindName('CopyConnection').IsEnabled) 'Copy controls initially locked until a verified session'
            $combo=$valheim.FindName('WorldName');[void]$combo.ApplyTemplate()
            $editor=$combo.Template.FindName('PART_EditableTextBox',$combo)
            $popup=$combo.Template.FindName('PART_Popup',$combo)
            Expect ($editor -is [Windows.Controls.TextBox] -and $popup -is [Windows.Controls.Primitives.Popup]) 'Editable combo has native WPF template parts'
            Expect ($editor.Background.Color -eq $valheim.Resources['AppBg'].Color -and $editor.Foreground.Color -eq $valheim.Resources['TextBrush'].Color) "Editable combo uses $theme palette"
            $combo.Text='FixtureWorld'
            Expect ($combo.Text -ceq 'FixtureWorld') 'Editable combo accepts new world name'
            Expect ($valheim.FindName('GameArt').Source -ne $null) 'Valheim workspace artwork present'
            Expect ((Get-DediDeckChromePalette $valheim).Caption -eq (Get-DediDeckChromePalette $script:modernWindow).Caption) "Valheim follows current theme ($theme)"
            Expect (!(Test-Path -LiteralPath $valheimFixture)) 'Opening Valheim workspace creates no files'
        }finally{$valheim.Close()}
    }
    . (Join-Path $PSScriptRoot 'Windrose-UI.ps1')
    $windroseFixture=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckWindroseUi_'+[guid]::NewGuid().ToString('N'))
    $windroseLayout=Get-WindroseLayout $windroseFixture
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $windrose=New-WindroseWorkspace $script:modernWindow $windroseLayout
        try{
            Expect (!$windrose.FindName('Start').IsEnabled -and !$windrose.FindName('Stop').IsEnabled) 'Windrose initial server actions locked'
            Expect ($windrose.FindName('ConfigNote').Text -match 'First launch') 'Windrose first-run instructions'
            Expect ($windrose.Tag.DraftMode -and $windrose.FindName('ServerName').IsEnabled -and !$windrose.FindName('Save').IsEnabled) 'Fresh Windrose draft editable; native save locked'
            $windrose.FindName('ServerName').Text='Crew fixture'
            Reload-WindroseSettings $windrose
            Expect ($windrose.FindName('ServerName').Text -ceq 'Crew fixture') 'Draft retained during reload without native configuration'
            Expect ($windrose.FindName('GameArt').Source -ne $null) 'Windrose art present'
            Expect ((Get-DediDeckChromePalette $windrose).Caption -eq (Get-DediDeckChromePalette $script:modernWindow).Caption) "Windrose follows current theme ($theme)"
            Expect (!(Test-Path -LiteralPath $windroseFixture)) 'Opening Windrose workspace creates no files'
        }finally{$windrose.Close()}
    }
    $mcFixture=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckMinecraftUi_'+[guid]::NewGuid().ToString('N'))
    $mcLayout=Get-MinecraftLayout $mcFixture
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $mc=New-MinecraftWorkspace $script:modernWindow $mcLayout (New-MinecraftSettings)
        try{
            Expect ($mc.FindName('Port').Text -eq '25565' -and $mc.FindName('RAM').Text -eq '2') 'Minecraft beginner defaults visible'
            Expect (!$mc.FindName('EulaAccepted').IsChecked -and !$mc.FindName('Start').IsEnabled -and !$mc.FindName('Stop').IsEnabled) 'No implicit EULA or startup'
            Expect ($mc.FindName('GameArt').Source -ne $null) 'Minecraft original artwork available'
            Expect ($mc.Resources['TextBrush'].Color -eq $script:modernWindow.Resources['TextBrush'].Color) ('Minecraft follows '+$theme+' palette')
            Expect (!(Test-Path -LiteralPath $mcFixture)) 'Opening Minecraft creates no files'
        }finally{$mc.Close()}
    }
    $bedFixture=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckBedrockUi_'+[guid]::NewGuid().ToString('N'))
    $bedLayout=Get-BedrockLayout $bedFixture
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $bed=New-BedrockWorkspace $script:modernWindow $bedLayout (New-BedrockSettings)
        try{
            Expect ($bed.FindName('Port').Text -eq '19132' -and $bed.FindName('PortV6').Text -eq '19133') 'Bedrock native default ports'
            Expect (!$bed.FindName('TermsAccepted').IsChecked -and !$bed.FindName('Start').IsEnabled -and !$bed.FindName('Stop').IsEnabled) 'No implicit terms acceptance or startup'
            Expect ($bed.FindName('GameArt').Source -ne $null) 'Bedrock thumbnail available'
            Expect ($bed.Resources['TextBrush'].Color -eq $script:modernWindow.Resources['TextBrush'].Color) ('Bedrock follows '+$theme+' palette')
            Expect (!(Test-Path -LiteralPath $bedFixture)) 'Opening Bedrock creates no files'
        }finally{$bed.Close()}
    }
    $artFixture=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckArtworkUi_'+[guid]::NewGuid().ToString('N'))
    $previousArtBase=$script:gameLibraryArtworkBase
    try{
        $script:gameLibraryArtworkBase=$artFixture;$script:gameLibraryArt=@{}
        [void][IO.Directory]::CreateDirectory($artFixture)
        $fixturePng=Join-Path $artFixture 'fixture.png';[IO.File]::WriteAllBytes($fixturePng,[byte[]](Get-BundledGameArtworkBytes 'minecraft-bedrock'))
        Set-GameLibraryLocalArtwork 'windrose' $fixturePng
        $artPath=Get-GameLibraryArtPath 'windrose'
        Expect (Test-Path -LiteralPath $artPath -PathType Leaf) 'Local image saved as isolated normalized PNG'
        $img=Get-GameLibraryArtwork 'windrose'
        Expect ($img.PixelWidth -le 640 -and $img.PixelHeight -le 640) 'Local thumbnail dimensions bounded'
        [IO.File]::Delete($artPath);$script:gameLibraryArt=@{}
        Expect ($null -ne (Get-GameLibraryArtwork 'windrose')) 'Original artwork remains available after removal'
    }finally{
        $script:gameLibraryArtworkBase=$previousArtBase;$script:gameLibraryArt=@{}
        if(Test-Path -LiteralPath $artFixture){Remove-Item -LiteralPath $artFixture -Recurse -Force}
    }

    . (Join-Path $PSScriptRoot 'ServerMaintenance-UI.ps1')
    $maintenance=New-ServerMaintenanceWindow $script:modernWindow
    try{
        $opts=Get-MaintenanceWindowOptions $maintenance
        Expect ($opts.Mode -eq 'Uninstall' -and !$opts.RemoveSettings -and !$opts.RemoveWorlds -and !$opts.RemoveBackups -and !$opts.RemoveMods) 'Maintenance preserves data by default'
        Expect (!$maintenance.FindName('Execute').IsEnabled) 'Maintenance cannot execute without reviewed plan'
        $maintenance.FindName('Wipe').IsChecked=$true;Update-MaintenanceChoices $maintenance
        $opts=Get-MaintenanceWindowOptions $maintenance
        Expect ($opts.Mode -eq 'Wipe' -and $opts.RemoveWorlds -and $opts.RemoveBackups -and $opts.RemoveMods -and $opts.RemoveSettings) 'Wipe visibly selects data categories'
        $maintenance.FindName('Uninstall').IsChecked=$true;Update-MaintenanceChoices $maintenance
        $opts=Get-MaintenanceWindowOptions $maintenance
        Expect (!$opts.RemoveWorlds -and !$opts.RemoveBackups -and !$opts.RemoveMods -and !$opts.RemoveSettings) 'Changing from wipe resets destructive options'
        Expect (!$maintenance.FindName('Execute').IsEnabled) 'Changed maintenance options invalidate preview'
    }finally{$maintenance.Close()}
    Set-ModernTheme 'Dark'
    Expect ($script:modernPage -ceq $pageBefore -and $script:companionMode -ceq $modeBefore -and $script:fixtureAction -eq $actionsBefore) 'Browsing games never changes navigation, mode or server state'
    Expect ([Windows.Controls.ToolTipService]::GetShowOnDisabled($script:modernNodes.StopServer)) 'Disabled stop button still has help'
    Expect ($script:beginnerHelp.steps.Count -eq 15) 'All tutorial steps loaded'
    Expect ($null -ne $script:modernNodes.ReadinessOpen.ToolTip) 'Readiness shortcut has help'
    foreach($id in @('EasyMods','EasyUpdate','EasyNext','EasyRecommend','EasyHealthDiagnostics','StartupLog','ModeSwitch')){
        $element=$script:modernWindow.FindName($id)
        Expect ($element.ToolTip -is [Windows.Controls.ToolTip] -and $element.ToolTip.Content.Text.Length -gt 20) "$id has contextual help"
        Expect ([Windows.Controls.ToolTipService]::GetShowOnDisabled($element)) "$id has disabled-control help"
    }
    Expect ($script:fixtureAction -eq 0) 'Help setup does not run server actions'
    $script:modernNodes.ReadinessOpen.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:modernPage -eq 'Performance') 'Readiness shortcut opens Performance'
    Expect ($script:fixtureAction -eq 0) 'Readiness navigation does not run server actions'
    $tabs.SelectedTab=$dash;Show-ModernPage $dash
    foreach($theme in @('Dark','Light')){
        Set-ModernTheme $theme
        $guide=New-BeginnerWindow
        try{
            Expect ($guide.FindName('StepTitle').Text -eq 'Welcome to Companion') ('Tutorial first page '+$theme)
            Expect (!$guide.FindName('BackStep').IsEnabled) 'Back disabled on first step'
            $script:readinessSummary='Fixture local assessment'
            $guide.Tag.Index=1;Update-BeginnerStep $guide
            Expect ($guide.FindName('StepBody').Text -match 'Fixture local assessment') 'Tutorial includes local assessment'
            Expect ($guide.FindName('OpenSection').Content -eq 'Open Performance') 'Readiness tutorial link'
            $guide.Tag.Index=14;Update-BeginnerStep $guide
            Expect ($guide.FindName('NextStep').Content -eq 'Finish') 'Finish on final step'
            Expect ($guide.FindName('StepProgress').Value -eq 15) 'Progress reaches total'
            Expect ($guide.FindName('OpenSection').Content -eq 'Open Backups / Help') 'Correct section link'
            Expect ($script:fixtureAction -eq 0) 'Tutorial page navigation does not execute actions'
        }finally{$guide.Close()}
    }
    Set-ModernTheme 'Dark'

    Expect ($script:modernPanels.Count -eq 14) 'All advanced pages have native WPF views'
    Expect ([object]::ReferenceEquals($fixture.Parent,$setup)) 'Original engine control remains in hidden form'
    $pageModel=$script:modernPanels.Install
    $fixtureBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$fixture)})[0]
    $buttonBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$testButton)})[0]
    $passwordBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$password)})[0]
    $revealBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$revealFixture)})[0]
    $listBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$listFixture)})[0]
    $comboBinding=@($pageModel.Bindings|Where-Object{[object]::ReferenceEquals($_.Source,$comboFixture)})[0]
    $tabs.SelectedTab=$setup;Show-ModernPage $setup
    Expect ([object]::ReferenceEquals($script:modernNodes.NativeHost.Content,$pageModel.View)) 'Native Install page attached'
    Expect ($fixtureBinding.Editor -is [Windows.Controls.TextBox]) 'Native text field'
    Expect ($null -ne $fixtureBinding.Editor.ToolTip) 'Input has contextual help'
    Expect ($null -ne $buttonBinding.Editor.ToolTip) 'Management button has contextual help'
    Expect ($null -ne $passwordBinding.SecretEditor.ToolTip -and $passwordBinding.SecretEditor.ToolTip.Content.Text -notmatch 'fixture secret') 'Masked password help does not disclose value'
    $fixtureBinding.Editor.Text='preserve across navigation'
    Expect ($fixture.Text -eq 'preserve across navigation') 'Edits write through to the engine'
    $fixture.Text='engine change';$pageModel.Refresh()
    Expect ($fixtureBinding.Editor.Text -eq 'engine change') 'Engine changes update native field'
    Expect ($passwordBinding.SecretEditor -is [Windows.Controls.PasswordBox] -and $passwordBinding.Editor.Visibility -eq 'Collapsed' -and $passwordBinding.Editor.Text -eq '') 'Secret initially masked and plaintext view empty'
    $passwordBinding.SecretEditor.Password='updated secret'
    Expect ($password.Text -eq 'updated secret') 'Masked input updates engine'
    $revealBinding.Editor.IsChecked=$true
    Expect ($passwordBinding.Editor.Text -eq 'updated secret' -and $passwordBinding.SecretEditor.Visibility -eq 'Collapsed') 'Reveal follows existing checkbox behavior'
    $passwordBinding.Editor.Text='new secret'
    $revealBinding.Editor.IsChecked=$false
    Expect ($passwordBinding.Editor.Text -eq '' -and $passwordBinding.SecretEditor.Password -eq 'new secret') 'Remask clears plaintext editor immediately'
    $listBinding.Editor.SelectedIndex=1
    Expect ($listFixture.SelectedIndex -eq 1) 'World list selection reaches backend'
    $listFixture.Items.Clear();[void]$listFixture.Items.Add('replacement');$pageModel.Refresh()
    Expect ($listBinding.Editor.Items.Count -eq 1 -and $listBinding.Editor.SelectedIndex -eq -1) 'Refreshed world list has correct item and selection'
    $comboBinding.Editor.SelectedIndex=1
    Expect ($comboFixture.SelectedItem -eq 'Balanced') 'Dropdown selection reaches backend'
    $comboFixture.SelectedIndex=0;$comboFixture.Enabled=$false;$pageModel.Refresh()
    Expect (!$comboBinding.Editor.IsEnabled -and $comboBinding.Editor.SelectedIndex -eq 0) 'Disabled scheduling dropdown shows Default'
    $comboBinding.Editor.SelectedIndex=1
    Expect ($comboFixture.SelectedIndex -eq 0) 'Disabled dropdown cannot change backend selection'
    $pageModel.Refresh();$comboFixture.Enabled=$true;$pageModel.Refresh()
    Expect ($comboBinding.Editor.IsEnabled -and $comboBinding.Editor.SelectedIndex -eq 0) 'Supported dropdown enables without selecting optimization'
    $testButton.Enabled=$false;$pageModel.Refresh()
    Expect (!$buttonBinding.Editor.IsEnabled) 'Disabled backend action disabled in native UI'
    $click=New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)
    $buttonBinding.Editor.RaiseEvent($click)
    Expect ($script:fixtureAction -eq 0) 'Disabled action cannot execute even if event raised'
    $testButton.Enabled=$true;$pageModel.Refresh();$buttonBinding.Editor.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureAction -eq 1) 'Native button calls original action exactly once'
    foreach($name in @('Worlds','Settings','Network','Diagnostics','Playit','Mods','Performance','Backups / Help','Live log','Events','Dashboard','Install')){
        $tabs.SelectedTab=$pages[$name];Show-ModernPage $pages[$name]
        Expect ($script:modernNodes.PageTitle.Text -eq $name) ('Navigation: '+$name)
    }
    Expect (!$fixture.IsDisposed -and $fixtureBinding.Editor.Text -eq 'engine change') 'Native and engine state survive navigation'
    $tabs.SelectedTab=$dash;Show-ModernPage $dash
    Expect ($null -eq $script:modernNodes.NativeHost.Content -and $script:modernNodes.DashboardView.Visibility -eq 'Visible') 'Dashboard restores without hosted content'
    $dialogReader=[System.Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModernDialog.xaml'))
    try{$dialog=[Windows.Markup.XamlReader]::Load($dialogReader)}finally{$dialogReader.Dispose()}
    Expect ($dialog.FindName('CancelAction').IsDefault -and $dialog.FindName('CancelAction').IsCancel -and !$dialog.FindName('AcceptAction').IsDefault) 'Confirmations default to cancel'
    $dialog.Close()
    # Regression: check resolved dependency properties, not just the printable resource value.
    # Force layout so deferred resource expressions are evaluated before and after theme switches.
    $script:modernWindow.Measure((New-Object Windows.Size(1190,830)))
    $script:modernWindow.Arrange((New-Object Windows.Rect(0,0,1190,830)))
    $script:modernWindow.UpdateLayout()
    $gridLine=$script:modernWindow.FindName('GridLines')
    foreach($theme in @('Dark','Light','Dark')){
        Set-ModernTheme $theme
        $script:modernWindow.UpdateLayout()
        Expect ($headerSupport.Background.Color.ToString() -eq '#FFFFDD00' -and $headerSupport.Foreground.Color.ToString() -eq '#FF202020') "$theme coffee button retains high contrast"
        $expected=if($theme -eq 'Dark'){@{App='#FF0C141D';Grid='#FF344657';Accent='#FF56DACC';Ram='#FF9CAAFB';Muted='#FFA7B7C7'}}else{@{App='#FFEDF2F6';Grid='#FFCFDBE6';Accent='#FF006E75';Ram='#FF6356A5';Muted='#FF52687B'}}
        Expect ($script:modernWindow.Background -is [Windows.Media.SolidColorBrush] -and $script:modernWindow.Background.Color.ToString() -eq $expected.App) "$theme actual window background"
        Expect ($gridLine.Stroke -is [Windows.Media.SolidColorBrush] -and $gridLine.Stroke.Color.ToString() -eq $expected.Grid) "$theme grid Stroke is a native brush"
        Expect ($script:modernNodes.CpuLine.Stroke -is [Windows.Media.SolidColorBrush] -and $script:modernNodes.CpuLine.Stroke.Color.ToString() -eq $expected.Accent) "$theme CPU Stroke"
        Expect ($script:modernNodes.RamLine.Stroke -is [Windows.Media.SolidColorBrush] -and $script:modernNodes.RamLine.Stroke.Color.ToString() -eq $expected.Ram) "$theme RAM Stroke"
        Expect ($script:modernNav.Dashboard.Icon.Stroke.Color.ToString() -eq $expected.Accent) "$theme active icon Stroke"
        Expect ($script:modernNav.Install.Icon.Stroke.Color.ToString() -eq $expected.Muted) "$theme inactive icon Stroke"
    }
    $tabs.SelectedTab=$setup;Show-ModernPage $setup
    foreach($theme in @('Light','Dark')){
        Set-ModernTheme $theme;$script:modernWindow.UpdateLayout()
        $expectedBg=if($theme -eq 'Light'){'#FFEDF2F6'}else{'#FF0C141D'}
        Expect ($fixtureBinding.Editor.Background -is [Windows.Media.SolidColorBrush] -and $fixtureBinding.Editor.Background.Color.ToString() -eq $expectedBg) "$theme native input brush"
        Expect ($passwordBinding.SecretEditor.Background.Color.ToString() -eq $expectedBg) "$theme native password brush"
        Expect ($listBinding.Editor.Background.Color.ToString() -eq $expectedBg) "$theme native list brush"
    }
    $tabs.SelectedTab=$dash;Show-ModernPage $dash
    $script:dashHistory.Add(12.5);$script:dashHistory.Add([double]::NaN);$script:dashHistory.Add(25)
    $geo=Get-ModernGraphGeometry $script:dashHistory
    Expect (!$geo.IsEmpty()) 'Graph builds for real samples with a missing interval'
    Update-ModernDashboard
    Expect ($script:modernNodes.CpuValue.Text -eq '12.5%' -and $script:modernNodes.StartServer.IsEnabled -and !$script:modernNodes.StopServer.IsEnabled) 'Actual labels and button state bridged'
    Expect ([Math]::Abs($script:modernRamHistory[0]-25) -lt 0.01) 'Culture-formatted RAM ratio parsed'
    & $script:modernNodes.StartServer.Tag
    Expect ($script:fixtureAction -eq 2) 'Dashboard start delegates to original command'
    Expect ($script:modernNodes.ActivityView.Text -eq 'fixture log') 'Activity text bridged'
    # Easy Mode uses the same fixture actions, with no real paths or persisted preferences.
    $beforeEasy=$script:fixtureAction
    function Get-EasyLiveChecks { [pscustomobject]@{Installed=$true;Configured=$true;WorldValid=$true} }
    Set-CompanionMode Easy
    Expect ($script:easyNodes.EasyView.Visibility -eq 'Visible' -and $script:modernNodes.DashboardView.Visibility -eq 'Collapsed') 'Easy dashboard replaces advanced dashboard only'
    $fixtureLibraryOpens=0
    $originalLibraryAction=(Get-Command Show-GameLibrary).ScriptBlock
    function Show-GameLibrary {$script:fixtureLibraryOpens++}
    try{
        $script:modernNodes.EasyGameLibraryButton.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
        Expect ($script:fixtureLibraryOpens -eq 1 -and $script:fixtureAction -eq $beforeEasy) 'Easy selector delegates to the shared read-only library'
        Set-CompanionMode Advanced
        $script:modernNodes.GameLibraryButton.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
        Expect ($script:fixtureLibraryOpens -eq 2 -and $script:fixtureAction -eq $beforeEasy) 'Advanced selector delegates to the same library'
        Set-CompanionMode Easy
    }finally{Set-Item -Path Function:Show-GameLibrary -Value $originalLibraryAction}

    $modeButton=$script:easyNodes.ModeSwitch
    Expect ($modeButton.Content -ceq 'Switch to Advanced Mode' -and $modeButton.ContentTemplate -ne $null) 'Full Advanced mode label and wrapping template'
    $modeLabel=$modeButton.ContentTemplate.LoadContent()
    Expect ($modeLabel -is [Windows.Controls.TextBlock] -and $modeLabel.TextWrapping -eq 'Wrap') 'Mode switch wraps instead of clipping'
    $modeLabel.Text=[string]$modeButton.Content;$modeLabel.Measure([Windows.Size]::new(140.0,500.0))
    Expect ($modeLabel.DesiredSize.Width -le 140.0 -and $modeLabel.DesiredSize.Height -gt 0) 'Mode label fits narrow sidebar measure'
    Expect ($script:intelligenceNodes.Count -eq 10) 'Both dashboards resolve health controls'
    $script:easyNodes.EasyFix.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:modernPage -eq 'Dashboard' -and $script:fixtureAction -eq $beforeEasy -and $script:intelligenceNodes.EasyHealthSummary.Text -ne 'Waiting for checks') 'Easy troubleshooting stays on dashboard, reads advice only'
    Expect ($script:modernNav.Install.Button.Visibility -eq 'Collapsed'  -and $script:modernNav.Dashboard.Button.Visibility -eq 'Visible') 'Easy navigation hides technical pages'
    Expect ($script:fixtureAction -eq $beforeEasy) 'Mode change does not run server actions'
    Expect ($script:easyNodes.EasyHardwarePanel.Visibility -eq 'Visible') 'Easy hardware appears without opening advanced page'
    $script:easyNodes.EasyWorlds.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 2 -and $script:modernPage -eq 'Dashboard' -and $script:fixtureAction -eq $beforeEasy) 'World task opens simple guide without server action'
    $script:easyNodes.EasyHardware.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 0 -and $script:easyNodes.EasyHardwarePanel.Visibility -eq 'Visible' -and $script:fixtureAction -eq $beforeEasy) 'Hardware task stays in Easy Mode'
    $script:easyNodes.EasyNext.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 1 -and $script:fixtureAction -eq $beforeEasy) 'Next is guidance only'
    $script:easyNodes.EasyBack.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 0 -and $script:fixtureAction -eq $beforeEasy) 'Back is guidance only'
    $script:easyNodes.EasyFind.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 7 -and $script:fixtureAction -eq $beforeEasy) 'Next task suggestion is read-only'
    $script:easyNodes.EasyMods.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 6 -and $script:fixtureAction -eq $beforeEasy) 'Optional mod guidance opens without changing files'
    $script:easyNodes.EasyNext.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:easyStep -eq 7 -and $script:fixtureAction -eq $beforeEasy) 'Optional mods can be skipped safely'
    Open-EasyTask 'Worlds'
    Expect ($script:modernPage -eq 'Worlds' -and $script:easyNodes.EasyView.Visibility -eq 'Collapsed') 'Easy task opens shared native page'
    Open-EasyTask 'Dashboard'
    Expect ($script:easyNodes.EasyView.Visibility -eq 'Visible' -and $script:easyStep -eq 7) 'Dashboard returns to guide step'
    $script:easyNodes.EasyStart.IsEnabled=$false
    $script:easyNodes.EasyStart.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureAction -eq $beforeEasy) 'Disabled Easy start does not execute'
    Update-EasyDashboard
    $script:easyNodes.EasyStart.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureAction -eq ($beforeEasy+1)) 'Easy start delegates to shared server function once'
    $stopBtn.Enabled=$true;Update-EasyDashboard
    $script:easyNodes.EasyStop.RaiseEvent((New-Object Windows.RoutedEventArgs -ArgumentList ([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))
    Expect ($script:fixtureAction -eq $beforeEasy) 'Easy stop delegates to shared safe-stop function once'
    Set-CompanionMode Advanced
    Expect ($script:easyNodes.ModeSwitch.Content -ceq 'Switch to Easy Mode') 'Full Easy mode label restored'
    Expect ($script:intelligenceNodes.AdvancedHealthSummary.Text -ne 'Waiting for checks') 'Advanced dashboard also receives local advice'
    Expect ($script:easyNodes.EasyView.Visibility -eq 'Collapsed' -and $script:modernNodes.DashboardView.Visibility -eq 'Visible') 'Advanced dashboard restored'
    Expect ($script:modernNav.Install.Button.Visibility -eq 'Visible' -and $script:fixtureAction -eq $beforeEasy) 'Advanced navigation restored without server action'

}finally{
    if($script:nativeRefreshTimer){$script:nativeRefreshTimer.Stop()}
    if($script:modernNodes.NativeHost){$script:modernNodes.NativeHost.Content=$null}
    if($script:modernWindow){$script:modernWindow.Close()}
    $form.Dispose();$timer.Dispose()
}
Write-Host "Modern shell tests passed: $script:passed"
