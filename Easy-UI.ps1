# WPF Easy Mode overlays only the Dashboard; all task pages retain their shared backend.
. (Join-Path $PSScriptRoot 'Easy-Core.ps1')
$script:easyStep=0
$script:easySteps=@(Get-EasySetupSteps)
$script:easyNodes=@{}
foreach($id in @('ModeSwitch','EasyView','EasyStatus','EasyReadiness','EasyStart','EasyStop','EasyBackup','EasyStepNumber','EasyStepTitle','EasyStepBody','EasyStepAction','EasyBack','EasyNext','EasyFind','EasyQuickInstall','EasyQuickConfig','EasyHardware','EasyWorlds','EasyFriends','EasyProtect','EasyFix','EasyMods','EasyUpdate','EasyCreate','EasyHardwarePanel','EasyCpuName','EasyCpuSummary','EasyCoreTypes','EasyDisk','EasyServerRating','EasyServerAdvice','EasyCombinedRating','EasyCombinedAdvice','EasyUseMode','EasyRecommend','EasyRecheck','EasyRecommendation','EasyConfigPanel','EasyServerName','EasyPlayerLimit','EasyConnectHint')){
    $node=$script:modernWindow.FindName($id);if(!$node){throw "Missing Easy Mode control: $id"};$script:easyNodes[$id]=$node
}
$script:companionMode=Read-CompanionMode $script:modePath
function Open-EasyTask([string]$Page){
    foreach($tab in $tabs.TabPages){if($tab.Text -ceq $Page){$tabs.SelectedTab=$tab;Show-ModernPage $tab;return}}
    throw 'The requested management page is unavailable.'
}
function Get-EasyLiveChecks {
    try{
        if(!$script:exe -or !$script:config -or !$script:worlds){return $null}
        $cfg=Get-Settings $script:config
        return (Get-SetupChecks $script:exe $script:config $script:worlds $cfg.SessionName $cfg.JoinPassword $cfg.AdminPassword $cfg.LoadProspect)
    }catch{return $null}
}
function Get-EasyCurrentHardware {
    $disk=if($null -ne $script:adminDisk){[double]$script:adminDisk}else{-1.0}
    Get-EasyHardware $script:readinessInventory $script:cpuProfiles $script:cpuSchedulingSupport $disk
}
function Update-EasyHardwarePanel {
    $n=$script:easyNodes;$h=Get-EasyCurrentHardware
    $n.EasyCpuName.Text=$h.Cpu
    $n.EasyCpuSummary.Text=('{0} CPU cores | {1} threads | {2} memory' -f $h.Cores,$h.Threads,$h.Ram)
    $n.EasyCoreTypes.Text=$h.CoreTypes;$n.EasyDisk.Text=$h.Disk
    foreach($pair in @(@('EasyServerRating','EasyServerAdvice','ServerOnly'),@('EasyCombinedRating','EasyCombinedAdvice','Combined'))){
        $r=$h.($pair[2]);$n[$pair[0]].Text=$r.Label;$n[$pair[1]].Text=$r.Advice
        $brush=if($r.Severity -eq 2){'StatusRed'}elseif($r.Severity -eq 1){'StatusYellow'}elseif(!$r.Complete){'MutedBrush'}else{'StatusGreen'}
        $n[$pair[0]].SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$brush)
    }
}
function Move-EasyToStep([int]$Index){
    $script:easyStep=$Index;Show-EasyStep
    $script:easyNodes.EasyStepNumber.BringIntoView()
}
function Invoke-EasyRecommendedSetup {
    $n=$script:easyNodes;$mode=if($n.EasyUseMode.SelectedIndex -eq 1){'ServerOnly'}else{'Combined'}
    $h=Get-EasyCurrentHardware;$players=Get-EasySuggestedPlayers $h $mode
    $usage=if($mode -eq 'ServerOnly'){'server only'}else{'play and host on this PC'}
    if(!(Ask ("Use the recommended starting setup for $usage?`n`nSet the hardware advice to this usage and suggest a starting limit of $players players for NEW servers only. Standard Windows scheduling and power settings are recommended; no CPU, power, existing server settings or files will be changed."))){return}
    if($readinessMode){$readinessMode.SelectedIndex=if($mode -eq 'ServerOnly'){1}else{0}}
    if($script:config -and !(Test-Path -LiteralPath $script:config)){$n.EasyPlayerLimit.SelectedIndex=$players-1}
    $n.EasyRecommendation.Text="Recommendation selected: $usage. Suggested new-server limit: $players. Existing servers are unchanged. Test actual gameplay before adjusting settings."
    Move-EasyToStep 1
}
function Show-EasyStep {
    $n=$script:easyNodes;$step=$script:easySteps[$script:easyStep]
    $n.EasyStepNumber.Text=('GUIDED SETUP  /  STEP {0} OF {1}' -f ($script:easyStep+1),$script:easySteps.Count)
    $n.EasyStepTitle.Text=$step.Title;$n.EasyStepBody.Text=$step.Body;$n.EasyStepAction.Content=$step.Action
    $n.EasyBack.IsEnabled=($script:easyStep -gt 0);$n.EasyNext.IsEnabled=($script:easyStep -lt ($script:easySteps.Count-1))
    $n.EasyHardwarePanel.Visibility=if($script:easyStep -eq 0){'Visible'}else{'Collapsed'}
    $n.EasyConnectHint.Visibility=if($script:easyStep -eq 5){'Visible'}else{'Collapsed'}
    $port=if($script:savedPorts -and $script:savedPorts.Count -ge 2){$script:savedPorts[1]}else{27015}
    $n.EasyConnectHint.Text="On this PC: add 127.0.0.1:${port} to Steam Game Servers / Favorites. For friends outside your home, use the Playit helper below. A real join is the final check."
    $n.EasyQuickInstall.Visibility=if($script:easyStep -eq 1){'Visible'}else{'Collapsed'}
    $n.EasyQuickConfig.Visibility=if($script:easyStep -eq 3){'Visible'}else{'Collapsed'}
    Update-EasyDashboard
}
function Update-EasyDashboard {
    if($script:companionMode -cne 'Easy' -or $script:modernPage -cne 'Dashboard'){return}
    $n=$script:easyNodes;$check=Get-EasyLiveChecks
    $n.EasyStatus.Text=(Get-CompanionText $status.Text)
    $stateBrush=switch($status.Text){'SERVER RUNNING'{'StatusGreen'} 'SERVER STOPPED'{'StatusRed'} default{'StatusYellow'}}
    $n.EasyStatus.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$stateBrush)
    $n.EasyReadiness.Text=Get-EasyReadinessText $check $status.Text
    $canStart=($check -and $check.Installed -and $check.Configured -and $check.WorldValid -and $startBtn.Enabled)
    $n.EasyStart.IsEnabled=[bool]$canStart;$n.EasyStop.IsEnabled=$stopBtn.Enabled
    $n.EasyBackup.IsEnabled=(!$script:worker -and $startBtn.Enabled)
    $n.EasyStepAction.IsEnabled=($script:easyStep -ne 6 -or $canStart)
    $n.EasyQuickInstall.IsEnabled=($check -and !$check.Installed -and $startBtn.Enabled -and !$script:worker)
    $n.EasyQuickConfig.IsEnabled=($script:config -and !(Test-Path -LiteralPath $script:config) -and $startBtn.Enabled -and !$script:worker)
    $n.EasyConfigPanel.Visibility=if($script:easyStep -eq 3 -and $n.EasyQuickConfig.IsEnabled){'Visible'}else{'Collapsed'}
    if($script:easyStep -eq 0){Update-EasyHardwarePanel}
}
function Set-CompanionMode([string]$Mode,[switch]$Remember){
    if($Mode -cnotin @('Easy','Advanced')){throw 'Invalid interface mode.'}
    if($Remember -and $script:modePath){Save-CompanionMode $script:modePath $Mode}
    $script:companionMode=$Mode
    $script:easyNodes.ModeSwitch.Content=if($Mode -ceq 'Easy'){'Switch to Advanced Mode'}else{'Switch to Easy Mode'}
    [Windows.Automation.AutomationProperties]::SetName($script:easyNodes.ModeSwitch,[string]$script:easyNodes.ModeSwitch.Content)
    foreach($key in $script:modernNav.Keys){
        $script:modernNav[$key].Button.Visibility=if($Mode -ceq 'Advanced' -or $key -cin @('Dashboard','Settings','Community')){'Visible'}else{'Collapsed'}
    }
    foreach($child in $script:modernNodes.Navigation.Children){if($child -is [Windows.Controls.TextBlock] -and $child.Tag){$child.Visibility=if($Mode -ceq 'Advanced'){'Visible'}else{'Collapsed'}}}
    # Reset only the view selection. Do not reload configuration or trigger backend actions.
    $script:modernPage=$null;$tabs.SelectedTab=$dash;Show-ModernPage $dash
    Show-EasyStep
}
function Invoke-EasyStart {if($script:easyNodes.EasyStart.IsEnabled){Start-Server}}
function Invoke-EasyStop {if($script:easyNodes.EasyStop.IsEnabled){Stop-Server}}
function Invoke-EasyInstall {
    if(!$script:easyNodes.EasyQuickInstall.IsEnabled){return}
    if(!$script:exe -or (Test-Path -LiteralPath $script:exe)){throw 'An installation already exists; use the installation page to review it.'}
    if(!(Ask "Use the currently applied server folders?`n`nServer: $script:install`nData: $script:data`nSteamCMD: $script:steam`n`nThe next confirmation starts the official download. Existing settings are not replaced.")){return}
    # The actual install engine checks offline state, backs up existing worlds and requests consent.
    Start-Install $false
    Open-EasyTask 'Install'
}
function Invoke-EasyConfig {
    if(!$script:easyNodes.EasyQuickConfig.IsEnabled){return}
    if(!$script:config -or (Test-Path -LiteralPath $script:config)){throw 'Existing settings detected. Review them on Settings; nothing was replaced.'}
    $n=$script:easyNodes;$newName=$n.EasyServerName.Text.Trim();$limit=$n.EasyPlayerLimit.SelectedIndex+1
    if(!$newName -or $newName.Length -gt 100 -or $newName -match '["\r\n\x00]' -or $limit -lt 1 -or $limit -gt 8){throw 'Choose a valid server name and 1 to 8 players.'}
    if(!(Ask ("Save a NEW server named '{0}' for up to {1} players? Companion will use the current distinct passwords and selected world (or lobby). Existing settings are not replaced. Review or reveal passwords in Settings when needed." -f $newName,$limit))){return}
    Assert-Idle
    if(Test-Path -LiteralPath $script:config){throw 'An existing configuration appeared; review it under Settings.'}
    $oldName=$nameField.Text;$oldLimit=$playersField.Text
    try{$nameField.Text=$newName;$playersField.Text=[string]$limit;Save-Config}catch{$nameField.Text=$oldName;$playersField.Text=$oldLimit;throw}
    Move-EasyToStep 4
}
function Register-EasyAction([string]$Id,[scriptblock]$Action){
    $b=$script:easyNodes[$Id];$b.Tag=$Action
    $b.Add_Click({param($sender,$e)
        if(!$sender.IsEnabled){return}
        $previousBusy=$script:autoActionBusy
        try{$script:autoActionBusy=$true;& $sender.Tag}catch{Msg $_.Exception.Message}finally{$script:autoActionBusy=$previousBusy;Update-EasyDashboard;Sync-ModernActivity}
    })
}
Register-EasyAction ModeSwitch {if($script:companionMode -ceq 'Easy'){Set-CompanionMode Advanced -Remember}else{Set-CompanionMode Easy -Remember}}
Register-EasyAction EasyStart {Invoke-EasyStart}
Register-EasyAction EasyStop {Invoke-EasyStop}
Register-EasyAction EasyBackup {[void](Backup);$script:dashLastBackup=[datetime]::MinValue}
Register-EasyAction EasyBack {$script:easyStep=[Math]::Max(0,($script:easyStep-1));Show-EasyStep}
Register-EasyAction EasyNext {$script:easyStep=[Math]::Min(($script:easySteps.Count-1),($script:easyStep+1));Show-EasyStep}
Register-EasyAction EasyFind {$script:easyStep=Get-EasyRecommendedStep (Get-EasyLiveChecks);Show-EasyStep}
Register-EasyAction EasyStepAction {if($script:easyStep -eq 6){Invoke-EasyStart}else{Open-EasyTask $script:easySteps[$script:easyStep].Page}}
Register-EasyAction EasyQuickInstall {Invoke-EasyInstall}
Register-EasyAction EasyQuickConfig {Invoke-EasyConfig}
Register-EasyAction EasyHardware {Move-EasyToStep 0}
Register-EasyAction EasyCreate {Move-EasyToStep 0}
Register-EasyAction EasyRecommend {Invoke-EasyRecommendedSetup}
Register-EasyAction EasyRecheck {Refresh-HardwareReadiness;Update-EasyHardwarePanel}
Register-EasyAction EasyWorlds {Move-EasyToStep 2}
Register-EasyAction EasyFriends {Move-EasyToStep 5}
Register-EasyAction EasyProtect {Move-EasyToStep 4}
Register-EasyAction EasyFix {Update-IntelligenceDashboard;$script:intelligenceNodes.EasyHealthSummary.BringIntoView()}
Register-EasyAction EasyMods {Open-EasyTask 'Mods'}
Register-EasyAction EasyUpdate {Open-EasyTask 'Administration'}
function Show-FirstCompanionMode {
    if(!$script:modePath -or (Test-Path -LiteralPath $script:modePath) -or $script:existingCompanionUser){return}
    $message="Easy Mode: a simplified dashboard and guided setup, with recommended options and confirmations.`n`nAdvanced Mode: the complete management interface with every setting.`n`nYou can change modes at any time using the sidebar button. No server settings will change."
    $mode=if(Show-NativeDialog $message $true 'Choose your experience' 'Easy Mode' 'Advanced Mode'){'Easy'}else{'Advanced'}
    Set-CompanionMode $mode -Remember
}
