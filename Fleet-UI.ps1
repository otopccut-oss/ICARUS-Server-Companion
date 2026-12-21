# One independent modeless workspace per experimental game; the ICARUS engine stays intact.
if(!(Get-Command Test-DediDeckFleetWorkspaceBusy -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Fleet-Core.ps1')}
$script:dedideckFleet=@{}
function Get-DediDeckFleetTransition([string]$Except=''){
    if($Except -cne 'icarus'){
        if($script:worker -or $script:adminJob -or $script:autoBackupJob -or $script:recovering -or $script:stopPending -or ($script:startingUntil -and (Get-Date) -lt $script:startingUntil) -or ($script:updateJob -and $script:updateMode -eq 'Install')){return 'ICARUS / Companion'}
    }
    foreach($id in @('valheim','windrose','minecraft-java','minecraft-bedrock')){
        if($id -ceq $Except){continue}
        $window=$script:dedideckFleet[$id]
        if($window -and (Test-DediDeckFleetWorkspaceBusy $window.Tag)){return $id}
    }
    return ''
}
function Assert-DediDeckFleetTransition([string]$GameId){
    $busy=Get-DediDeckFleetTransition $GameId
    if($busy){throw ('Wait for '+$busy+' to finish its active operation. Other running servers can remain online.')}
    if($script:updateJob -and $script:updateMode -eq 'Install'){throw 'Wait for the Companion update download.'}
}
function Get-DediDeckFleetClaims {
    if(@(Get-ServerProcesses).Count -or ($script:startingUntil -and (Get-Date) -lt $script:startingUntil)){
        [pscustomobject]@{GameId='icarus';Ports=@($script:savedPorts)}
    }
    $v=$script:dedideckFleet['valheim']
    if($v -and (Test-DediDeckFleetWorkspaceActive $v.Tag)){
        $port=[int]$v.Tag.Settings.Port
        [pscustomobject]@{GameId='valheim';Ports=@($port,($port+1))}
    }
    $w=$script:dedideckFleet['windrose']
    if($w -and (Test-DediDeckFleetWorkspaceActive $w.Tag)){
        $config=$w.Tag.LastConfig
        if(!$config){$config=$w.Tag.Config}
        if($config -and $config.Settings.UseDirectConnection){[pscustomobject]@{GameId='windrose';Ports=@([int]$config.Settings.DirectConnectionServerPort)}}
    }
    $m=$script:dedideckFleet['minecraft-java']
    if($m -and $m.Tag.Identity){[pscustomobject]@{GameId='minecraft-java';Ports=@([int]$m.Tag.Settings.Port)}}
    $b=$script:dedideckFleet['minecraft-bedrock']
    if($b -and $b.Tag.Identity){[pscustomobject]@{GameId='minecraft-bedrock';Ports=@(Get-BedrockReservedPorts $b.Tag.Settings)}}
}
function Assert-DediDeckFleetLaunchPorts([string]$GameId,[int[]]$Ports,[string[]]$Protocols=@('UDP')){
    Assert-DediDeckFleetTransition $GameId
    if(!$Ports.Count){return}
    $conflicts=@(Get-DediDeckFleetPortConflicts $Ports @(Get-DediDeckFleetClaims) $GameId)
    if($conflicts.Count){throw ('Port '+$conflicts[0].Port+' is reserved by '+$conflicts[0].GameId+'. Choose a different port in this game settings.')}
    $bound=@(Get-DediDeckBoundPorts $Protocols)
    foreach($port in $Ports){if($port -in $bound){throw ('Port '+$port+' is already bound. Choose a different port or stop the application using it.')}}
}
function Test-DediDeckFleetBlocksClose {
    foreach($window in @($script:dedideckFleet.Values)){
        if($window -and (Test-DediDeckFleetWorkspaceActive $window.Tag)){return $true}
    }
    return $false
}
function Get-DediDeckFleetGameState([string]$Id){
    switch($Id){
        'icarus'{
            if($script:worker){return 'INSTALLING / UPDATING'}
            if($status -and $status.Text){return [string]$status.Text}
            if(@(Get-ServerProcesses).Count){return 'PROCESS DETECTED'}
            return 'STOPPED'
        }
        'valheim'{
            $w=$script:dedideckFleet[$Id]
            if($w){return [string]($w.FindName('ServerStatus').Text)}
            if(@(Get-ValheimProcesses).Count){return 'EXTERNAL PROCESS DETECTED'}
            return 'STOPPED'
        }
        'windrose'{
            $w=$script:dedideckFleet[$Id]
            if($w){return [string]($w.FindName('ServerStatus').Text)}
            if(@(Get-WindroseProcesses).Count){return 'EXTERNAL PROCESS DETECTED'}
            return 'STOPPED'
        }
        'minecraft-bedrock'{
            $w=$script:dedideckFleet[$Id]
            if($w){return [string]($w.FindName('ServerStatus').Text)}
            if(@(Get-Process -Name bedrock_server -ErrorAction SilentlyContinue).Count){return 'EXTERNAL PROCESS DETECTED'}
            return 'WORKSPACE CLOSED'
        }
        'minecraft-java'{
            $w=$script:dedideckFleet[$Id]
            if($w){return [string]($w.FindName('ServerStatus').Text)}
            return 'WORKSPACE CLOSED'
        }
    }
    return 'UNKNOWN'
}
function Update-DediDeckFleetSummary {
    if(!$script:modernWindow){return}
    $parts=@()
    foreach($id in @('icarus','valheim','windrose','minecraft-java','minecraft-bedrock')){$parts+=((Get-DediDeckGame $id).Name+': '+(Get-DediDeckFleetGameState $id))}
    $text=$parts -join '   |   '
    foreach($name in @('FleetSummary','EasyFleetSummary')){
        $n=$script:modernWindow.FindName($name)
        if($n -and $n.Text -cne $text){$n.Text=$text}
    }
}
function Focus-DediDeckFleetDashboard($Window){
    # Minimize independently; never close or stop a server for navigation.
    if($script:modernWindow){
        $Window.WindowState='Minimized'
        if(!$script:modernWindow.IsVisible){$script:modernWindow.Show()}
        if($script:modernWindow.WindowState -eq 'Minimized'){$script:modernWindow.WindowState='Normal'}
        [void]$script:modernWindow.Activate()
    }
}
function Open-DediDeckFleetWindow([string]$GameId,$Window){
    if($GameId -cnotin @('valheim','windrose','minecraft-java','minecraft-bedrock')){throw 'Unknown fleet workspace.'}
    $existing=$script:dedideckFleet[$GameId]
    if($existing){
        if($existing.WindowState -eq 'Minimized'){$existing.WindowState='Normal'}
        [void]$existing.Activate()
        return
    }
    if(!$Window){throw 'Workspace missing.'}
    # Own taskbar window; a modeless owned window would obscure the main dashboard.
    $Window.Owner=$null;$Window.ShowInTaskbar=$true;$Window.WindowStartupLocation='CenterScreen'
    $Window.Tag.FleetId=$GameId
    $timer=New-Object Windows.Threading.DispatcherTimer
    $timer.Interval=[TimeSpan]::FromMilliseconds(1000);$timer.Tag=$Window
    $Window.Tag.FleetTimer=$timer
    $timer.Add_Tick({param($sender,$e)
        $win=$sender.Tag
        try{
            switch($win.Tag.FleetId){'valheim'{Update-ValheimWorkspace $win};'windrose'{Update-WindroseWorkspace $win};'minecraft-java'{Update-MinecraftWorkspace $win};'minecraft-bedrock'{Update-BedrockWorkspace $win}}
        }catch{
            switch($win.Tag.FleetId){'valheim'{Set-ValheimNote $win ('Monitor: '+$_.Exception.Message)};'windrose'{Set-WindroseNote $win ('Monitor: '+$_.Exception.Message)};'minecraft-java'{Set-MinecraftNote $win ('Monitor: '+$_.Exception.Message)};'minecraft-bedrock'{Set-BedrockNote $win ('Monitor: '+$_.Exception.Message)}}
        }
    })
    $Window.Add_Closed({param($sender,$e)
        $sender.Tag.FleetTimer.Stop()
        [void]$script:dedideckFleet.Remove([string]$sender.Tag.FleetId)
        try{Update-DediDeckFleetSummary}catch{}
    })
    $script:dedideckFleet[$GameId]=$Window
    try{
        switch($GameId){'valheim'{Update-ValheimWorkspace $Window};'windrose'{Update-WindroseWorkspace $Window};'minecraft-java'{Update-MinecraftWorkspace $Window};'minecraft-bedrock'{Update-BedrockWorkspace $Window}}
        $Window.Show();$timer.Start();Update-DediDeckFleetSummary
    }catch{
        $timer.Stop();[void]$script:dedideckFleet.Remove($GameId)
        try{$Window.Close()}catch{}
        throw
    }
}
function Focus-DediDeckExistingFleetWindow([string]$GameId){
    $w=$script:dedideckFleet[$GameId]
    if(!$w){return $false}
    if($w.WindowState -eq 'Minimized'){$w.WindowState='Normal'}
    [void]$w.Activate()
    return $true
}

function Sync-DediDeckFleetTheme {
    foreach($w in @($script:dedideckFleet.Values)){
        if(!$w){continue}
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','StatusYellow','StatusRed','StartBg','StopBg','ActionText','ScrollTrack','ScrollThumb')){
            $brush=$script:modernWindow.Resources[$key]
            if($brush){[CompanionThemeResources]::SetBrush($w.Resources,$key,$brush.Color.ToString())}
        }
        [CompanionThemeResources]::CopyScrollStyle($script:modernWindow.Resources,$w.Resources)
        Set-DediDeckWindowChrome $w
    }
}
