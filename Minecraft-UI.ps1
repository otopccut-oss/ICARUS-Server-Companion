# Dedicated Minecraft Java workspace; one managed vanilla server per fleet.
. (Join-Path $PSScriptRoot 'Minecraft-Core.ps1')
function Set-MinecraftNote($Window,[string]$Message){$Window.FindName('ActionNote').Text=$Message}
function Confirm-Minecraft($Window,[string]$Message){
    if(Get-Command Show-NativeDialog -ErrorAction SilentlyContinue){try{return (Show-NativeDialog $Message $true 'Minecraft Java' 'Continue' 'Cancel' -Owner $Window)}catch{}}
    return ([Windows.MessageBox]::Show($Window,$Message,'DediDeck | Minecraft Java','YesNo','Warning','No') -eq 'Yes')
}
function Get-MinecraftProtectedPaths {
    @(@($script:install,$script:data,$script:steam,$homeDir,$PSScriptRoot)|Where-Object {$_})
}
function Assert-MinecraftWorkspaceIdle($Window){
    $u=$Window.Tag
    if($u.Job -or $u.Identity -or $u.Uncertain){throw 'Wait for the active Minecraft operation or stop the managed server first.'}
    Assert-MinecraftLayout $u.Layout $u.Protected;Assert-MinecraftOffline $u.Layout
    Assert-DediDeckFleetTransition 'minecraft-java'
}
function Read-MinecraftWindowSettings($Window){
    ConvertTo-MinecraftSettings ([pscustomobject]@{
        Name=$Window.FindName('ServerName').Text;World=$Window.FindName('WorldName').Text
        Port=$Window.FindName('Port').Text;RAM=$Window.FindName('RAM').Text;Players=$Window.FindName('Players').Text
        GameMode=[string]$Window.FindName('GameMode').SelectedItem;Difficulty=[string]$Window.FindName('Difficulty').SelectedItem
        JavaPath=$Window.FindName('JavaPath').Text
    })
}
function Update-MinecraftWorldList($Window){
    $u=$Window.Tag;$combo=$Window.FindName('WorldName');$old=$combo.Text
    $combo.Items.Clear()
    if(Test-Path -LiteralPath $u.Layout.Data -PathType Container){
        foreach($entry in Get-ChildItem -LiteralPath $u.Layout.Data -Directory -ErrorAction Stop){
            if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
            if(Test-Path -LiteralPath (Join-Path $entry.FullName 'level.dat') -PathType Leaf){
                try{$check=New-MinecraftSettings;$check.World=$entry.Name;[void](ConvertTo-MinecraftSettings $check);[void]$combo.Items.Add($entry.Name)}catch{}
            }
        }
    }
    $combo.Text=$old
}
function Set-MinecraftWindowSettings($Window,$s){
    $Window.FindName('ServerName').Text=$s.Name;$Window.FindName('WorldName').Text=$s.World
    $Window.FindName('Port').Text=[string]$s.Port;$Window.FindName('RAM').Text=[string]$s.RAM;$Window.FindName('Players').Text=[string]$s.Players
    $Window.FindName('GameMode').SelectedItem=$s.GameMode;$Window.FindName('Difficulty').SelectedItem=$s.Difficulty;$Window.FindName('JavaPath').Text=$s.JavaPath
}
function Update-MinecraftInstallInfo($Window){
    $u=$Window.Tag
    try{$u.Installed=Read-MinecraftInstalled $u.Layout;$u.InstallError=''}catch{$u.Installed=$null;$u.InstallError=$_.Exception.Message}
    $Window.FindName('InstalledInfo').Text=if($u.Installed){'Installed record: '+$u.Installed.Version+'  |  Requires 64-bit Java '+$u.Installed.JavaMajor+' (JAR verified at launch)'}elseif($u.InstallError){'Installation record error: '+$u.InstallError}else{'No server installed. Download the current stable Java Edition server.'}
    if($u.Installed){$Window.FindName('JavaInfo').Text='Required runtime: 64-bit Java '+$u.Installed.JavaMajor+'. Auto detection or Browse for Java.'}
    else{$Window.FindName('JavaInfo').Text='Install the server to learn which Java version it requires.'}
}
function Assert-MinecraftMemory($Window,$Settings){
    try{$os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop;$physical=[double]$os.TotalVisibleMemorySize/1MB;$free=[double]$os.FreePhysicalMemory/1MB}catch{$physical=0;$free=0}
    if($physical -gt 0 -and $Settings.RAM -ge $physical){throw 'Requested Java heap is as large as or larger than Windows-visible physical memory. Lower RAM allocation.'}
    if($physical -gt 0 -and $Settings.RAM+1 -gt $free){
        if(!(Confirm-Minecraft $Window ('Available physical RAM: '+('{0:N1}' -f $free)+' GiB; requested Java heap: '+$Settings.RAM+' GiB. Java needs extra memory, and other games/streaming also need headroom. Continue anyway?'))){return $false}
    }
    return $true
}
function Start-MinecraftJob($Window,[string]$Action,[string]$Source=''){
    Assert-MinecraftWorkspaceIdle $Window
    $u=$Window.Tag;$settings=if($Action -in @('Start','Save','Import','CheckJava')){Read-MinecraftWindowSettings $Window}else{$u.Settings}
    $accepted=$Window.FindName('EulaAccepted').IsChecked -eq $true
    if($Action -in @('Install','Repair','Start') -and !$accepted){throw 'Read and explicitly accept the Minecraft EULA first.'}
    if($Action -eq 'Start'){
        if(!$u.Installed){throw 'Install the Java Edition server first.'}
        Assert-DediDeckFleetLaunchPorts 'minecraft-java' @($settings.Port) @('TCP')
        if(!(Assert-MinecraftMemory $Window $settings)){return}
    }
    $payload=ConvertTo-Json -InputObject @{Action=$Action;Base=$u.Layout.LocalAppData;Protected=@($u.Protected);Settings=$settings;Accepted=$accepted;Source=$Source} -Depth 6 -Compress
    $u.OperationError='';$u.JobAction=$Action
    $u.Job=Start-Job -ArgumentList $u.AppRoot,$payload -ScriptBlock {
        param($root,$json)
        $ErrorActionPreference='Stop'
        . (Join-Path $root 'Core.ps1')
        . (Join-Path $root 'GameCatalog-Core.ps1')
        . (Join-Path $root 'Fleet-Core.ps1')
        . (Join-Path $root 'Valheim-Core.ps1')
        . (Join-Path $root 'Minecraft-Core.ps1')
        $d=ConvertFrom-Json $json;$p=Get-MinecraftLayout $d.Base
        Assert-MinecraftLayout $p @($d.Protected);Assert-MinecraftOffline $p
        $result=[ordered]@{Action=[string]$d.Action;Backup='';Version='';JavaMajor=0;JavaPath='';World='';Port=0;RAM=0;Jar='';Message=''}
        switch($d.Action){
            'CheckRelease'{$r=Get-MinecraftRelease;$result.Version=$r.Version;$result.JavaMajor=$r.JavaMajor;$result.Message='Official stable release metadata verified.'}
            'CheckJava'{
                $m=Read-MinecraftInstalled $p;if(!$m){throw 'Install the server first.'}
                $java=Find-MinecraftJava $m.JavaMajor ([string]$d.Settings.JavaPath)
                $result.JavaPath=$java.Path;$result.JavaMajor=$java.Major;$result.Message='Compatible 64-bit Java found.'
            }
            'Install'{
                $r=Get-MinecraftRelease
                $result.Backup=New-MinecraftBackup $p
                if(!(Test-MinecraftEula $p)){Set-MinecraftEula $p ([bool]$d.Accepted)}
                $m=Install-MinecraftRelease $p $r
                $result.Version=$m.Version;$result.JavaMajor=$m.JavaMajor;$result.Message='Official server download verified and installed.'
            }
            'Repair'{
                $old=Read-MinecraftInstalled $p;if(!$old){throw 'No installed version record to repair.'}
                $r=Get-MinecraftRelease $old.Version
                $result.Backup=New-MinecraftBackup $p
                if(!(Test-MinecraftEula $p)){Set-MinecraftEula $p ([bool]$d.Accepted)}
                $m=Install-MinecraftRelease $p $r
                $result.Version=$m.Version;$result.JavaMajor=$m.JavaMajor;$result.Message='Installed release repaired and verified.'
            }
            'Start'{
                $s=ConvertTo-MinecraftSettings $d.Settings;$m=Read-MinecraftInstalled $p -Verify
                if(!$m){throw 'Install the server first.'}
                $java=Find-MinecraftJava $m.JavaMajor $s.JavaPath
                $result.Backup=New-MinecraftBackup $p
                if(!(Test-MinecraftEula $p)){Set-MinecraftEula $p ([bool]$d.Accepted)}
                $s.JavaPath=$java.Path
                Write-MinecraftConfiguration $p $s
                $s=Save-MinecraftProfile $p $s
                $result.JavaPath=$java.Path;$result.JavaMajor=$java.Major;$result.Jar=$m.Jar;$result.Port=$s.Port;$result.RAM=$s.RAM;$result.Version=$m.Version;$result.Message='Verified prerequisites and offline world backup.'
            }
            'Save'{$s=Save-MinecraftProfile $p $d.Settings;$result.Message='Profile saved. Settings are applied before the next start.'}
            'Backup'{$result.Backup=New-MinecraftBackup $p;$result.Message=if($result.Backup){'Verified offline Minecraft backup complete.'}else{'No Minecraft world or settings data to back up yet.'}}
            'Import'{$s=ConvertTo-MinecraftSettings $d.Settings;$result.World=Import-MinecraftWorld $p ([string]$d.Source) $s.World;$result.Message='Local world copied and verified; original untouched.'}
            default{throw 'Unknown Minecraft action.'}
        }
        [pscustomobject]$result
    }
    Set-MinecraftNote $Window ('Working: '+$Action+'. Wait for the protected operation to finish.')
}
function Start-MinecraftManagedProcess($Window,$Result){
    Assert-MinecraftWorkspaceIdle $Window
    $u=$Window.Tag;$m=Read-MinecraftInstalled $u.Layout -Verify
    if(!$m -or $m.Jar -cne [string]$Result.Jar){throw 'Installation record changed during launch preparation.'}
    if(!(Test-MinecraftEula $u.Layout)){throw 'Minecraft EULA acceptance is no longer recorded.'}
    Assert-DediDeckFleetLaunchPorts 'minecraft-java' @([int]$Result.Port) @('TCP')
    [void](Assert-ValheimOrdinaryPath $Result.JavaPath);[void](Assert-ValheimOrdinaryPath $Result.Jar)
    [void][IO.Directory]::CreateDirectory($u.Layout.Logs)
    $u.LogPath=Join-Path $u.Layout.Logs ('session_'+[guid]::NewGuid().ToString('N')+'.log')
    $u.Settings=Read-MinecraftProfile $u.Layout
    $Window.FindName('JavaPath').Text=$Result.JavaPath
    $u.StartAt=Get-Date;$u.Ready=$false;$u.StopRequested=$false;$u.LastExit=$null;$u.OperationError=''
    $u.Identity=[DediDeckMinecraftProcess]::Launch([string]$Result.JavaPath,[string]$Result.Jar,[string]$u.Layout.Data,[int]$Result.RAM,[string]$u.LogPath)
    Set-MinecraftNote $Window 'Java launched. Watch for the official Done message; join only after readiness.'
}
function Complete-MinecraftJob($Window){
    $u=$Window.Tag
    if(!$u.Job -or $u.Job.State -notin @('Completed','Failed','Stopped')){return}
    $job=$u.Job;$action=$u.JobAction;$u.Job=$null;$u.JobAction=''
    try{
        $results=@(Receive-Job $job -ErrorAction Stop)
        if($job.State -ne 'Completed' -or $results.Count -ne 1 -or $results[0].Action -cne $action){throw 'Operation did not return a confirmed result.'}
        $r=$results[0]
        if($action -in @('Install','Repair')){Update-MinecraftInstallInfo $Window;$Window.FindName('LatestInfo').Text='Verified download: '+$r.Version;$Window.FindName('EulaAccepted').IsChecked=Test-MinecraftEula $u.Layout}
        if($action -eq 'CheckRelease'){$Window.FindName('LatestInfo').Text='Current stable release: '+$r.Version+' | Java '+$r.JavaMajor}
        if($action -eq 'CheckJava'){$Window.FindName('JavaPath').Text=$r.JavaPath;$Window.FindName('JavaInfo').Text='Verified 64-bit Java '+$r.JavaMajor+' at the selected path.'}
        if($action -eq 'Save'){$u.Settings=Read-MinecraftProfile $u.Layout}
        if($action -eq 'Import'){Update-MinecraftWorldList $Window}
        $message=[string]$r.Message;if($r.Backup){$message+=' Backup: '+[IO.Path]::GetFileName([string]$r.Backup)}
        Set-MinecraftNote $Window $message
        if($action -eq 'Start'){Start-MinecraftManagedProcess $Window $r}
    }catch{$u.OperationError=$_.Exception.Message;Set-MinecraftNote $Window ('Operation paused: '+$u.OperationError)}
    finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
}
function Update-MinecraftWorkspace($Window){
    $u=$Window.Tag
    Complete-MinecraftJob $Window
    $session=$u.Identity
    if($session -and $session.HasExited){
        $session.Finish();$u.LastLog=$session.Snapshot;$u.LastExit=$session.ExitCode
        $stopped=$u.StopRequested;$session.Dispose();$u.Identity=$null;$u.Ready=$false;$u.StopRequested=$false
        if($stopped -and $u.LastExit -eq 0){Set-MinecraftNote $Window 'Server exited after safe stop. A verified offline backup will now be attempted.';try{Start-MinecraftJob $Window 'Backup'}catch{Set-MinecraftNote $Window ('Server exited; backup unavailable: '+$_.Exception.Message)}}
        else{Set-MinecraftNote $Window ('Java exited (code '+$u.LastExit+'). Inspect the console before restarting.')}
        $session=$null
    }
    $busy=!!$u.Job;$running=!!$session
    $other=Get-DediDeckFleetTransition 'minecraft-java'
    $idle=!$busy -and !$running -and !$u.Uncertain -and !$other
    $state='SERVER STOPPED';$detail='Install and configure your Java Edition server.';$color='StatusRed';$summary='Uptime: —  |  Server RAM: —'
    if($busy){$state='WORKING / '+$u.JobAction.ToUpperInvariant();$detail='A protected operation is running. Wait for completion.';$color='StatusYellow'}
    elseif($running){
        $u.Ready=$session.Ready
        if($u.StopRequested){$state='SERVER SHUTTING DOWN';$detail='Native stop requested. Wait for saves and actual process exit.';$color='StatusYellow'}
        elseif($u.Ready){$state='SERVER RUNNING';$detail='Vanilla startup complete. Verify by joining from Minecraft Java Edition.';$color='StatusGreen'}
        else{$state='SERVER STARTING';$detail='Waiting for native Done message. First launch can take several minutes.';$color='StatusYellow'}
        $elapsed=(Get-Date)-$session.StartedAt
        try{$summary=('Uptime: {0:hh\:mm\:ss}  |  Server RAM: {1:N2} GiB' -f $elapsed,($session.WorkingSetBytes/1GB))}catch{}
        if($session.LoggingFailed){$detail+=' Console logging encountered an error; inspect native logs.'}
        $u.LastLog=$session.Snapshot
    }elseif($other){$detail='Wait for '+$other+' to finish its active operation.'}
    elseif($u.Installed){$detail='Server files recorded. Start performs Java, port, hash and world safety checks.'}
    $Window.FindName('ServerStatus').Text=$state;$Window.FindName('ServerStatus').SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$color)
    $Window.FindName('ServerDetail').Text=$detail;$Window.FindName('SessionInfo').Text=$summary
    if($Window.FindName('LiveLog').Text -cne $u.LastLog -and $u.LastLog){$Window.FindName('LiveLog').Text=$u.LastLog;$Window.FindName('LiveLog').ScrollToEnd()}
    foreach($id in @('Install','CheckRelease','Save','Import','Backup','BrowseJava','ServerName','WorldName','RAM','Port','Players','GameMode','Difficulty','JavaPath','EulaAccepted')){$Window.FindName($id).IsEnabled=$idle}
    foreach($id in @('Start','Repair','CheckJava')){$Window.FindName($id).IsEnabled=$idle -and !!$u.Installed}
    $Window.FindName('Stop').IsEnabled=$running -and !$u.StopRequested
    $join=$running -and $u.Ready -and !$u.StopRequested
    $Window.FindName('CopyLocal').IsEnabled=$join;$Window.FindName('CopyLAN').IsEnabled=$join
    $Window.FindName('JoinInfo').Text=if($join){'Multiplayer > Direct Connection: 127.0.0.1:'+$u.Settings.Port}else{'Start the server to copy its connection address.'}
    $Window.FindName('OpenData').IsEnabled=Test-Path -LiteralPath $u.Layout.Data -PathType Container
    $Window.FindName('OpenBackups').IsEnabled=Test-Path -LiteralPath $u.Layout.Backups -PathType Container
}
function New-MinecraftWorkspace($Owner,$Layout,$Settings,[string[]]$Protected=@()){
    Assert-MinecraftLayout $Layout $Protected
    if(!('DediDeckMinecraftProcess' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'MinecraftProcess.cs')}
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'MinecraftWorkspace.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){
        if($Owner.IsLoaded){$w.Owner=$Owner};$w.FontSize=$Owner.FontSize;$w.Icon=$Owner.Icon
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','StatusYellow','StatusRed','StartBg','StopBg','ActionText','ScrollTrack','ScrollThumb')){
            $brush=$Owner.Resources[$key];if($brush -and ('CompanionThemeResources' -as [type])){[CompanionThemeResources]::SetBrush($w.Resources,$key,$brush.Color.ToString())}
        }
        if('CompanionThemeResources' -as [type]){[CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$w.Resources)}
    }else{$w.WindowStartupLocation='CenterScreen'}
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width);$w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    $w.Tag=@{Layout=$Layout;Protected=@($Protected);AppRoot=$PSScriptRoot;Settings=$Settings;Job=$null;JobAction='';Identity=$null;Ready=$false;StopRequested=$false;StartAt=$null;Uncertain=$false;Installed=$null;InstallError='';LastExit=$null;LastLog='';LogPath='';OperationError=''}
    $w.FindName('GameArt').Source=Get-GameLibraryArtwork 'minecraft-java'
    foreach($mode in @('survival','creative','adventure','spectator')){[void]$w.FindName('GameMode').Items.Add($mode)}
    foreach($level in @('peaceful','easy','normal','hard')){[void]$w.FindName('Difficulty').Items.Add($level)}
    Set-MinecraftWindowSettings $w $Settings;Update-MinecraftWorldList $w
    $w.FindName('EulaAccepted').IsChecked=Test-MinecraftEula $Layout
    $w.FindName('StorageInfo').Text=$Layout.Root+"`r`nWorlds, settings and backups stay independent of other games."
    Update-MinecraftInstallInfo $w
    Initialize-DediDeckWindowPresentation $w
    $actions=@{
        OpenEula={param($win)Start-Process 'https://www.minecraft.net/en-us/eula'}
        OpenPrivacy={param($win)Start-Process 'https://privacy.microsoft.com/en-us/privacystatement'}
        GetJava={param($win)Start-Process 'https://learn.microsoft.com/en-us/java/openjdk/download'}
        BrowseJava={param($win)
            Assert-MinecraftWorkspaceIdle $win
            $pick=New-Object Microsoft.Win32.OpenFileDialog;$pick.Filter='Java runtime (java.exe)|java.exe';$pick.CheckFileExists=$true
            if($pick.ShowDialog($win)){$win.FindName('JavaPath').Text=Assert-ValheimOrdinaryPath $pick.FileName}
        }
        CheckRelease={param($win)Start-MinecraftJob $win 'CheckRelease'}
        CheckJava={param($win)Start-MinecraftJob $win 'CheckJava'}
        Install={param($win)if(Confirm-Minecraft $win 'Download the latest stable official Java Edition server? Existing world data is backed up first. Newer versions may permanently upgrade a world; do not downgrade a live world.'){Start-MinecraftJob $win 'Install'}}
        Repair={param($win)if(Confirm-Minecraft $win 'Verify and redownload the installed release, keeping its version? World data is backed up first.'){Start-MinecraftJob $win 'Repair'}}
        Save={param($win)Start-MinecraftJob $win 'Save'}
        Start={param($win)Start-MinecraftJob $win 'Start'}
        Stop={param($win)
            $u=$win.Tag;if(!$u.Identity -or $u.Identity.HasExited){throw 'No live DediDeck-managed Minecraft server.'}
            if(Confirm-Minecraft $win 'Players may still be online. Send Minecraft the native stop command and wait for saving and exit?'){
                $u.Identity.RequestStop();$u.StopRequested=$true;Set-MinecraftNote $win 'Safe stop sent; waiting for native process exit. No forced termination.'
            }
        }
        Backup={param($win)Start-MinecraftJob $win 'Backup'}
        Import={param($win)
            Assert-MinecraftWorkspaceIdle $win
            $s=Read-MinecraftWindowSettings $win
            $pick=New-Object Windows.Forms.FolderBrowserDialog;$pick.Description='Select the Java world folder containing level.dat. Close the game first.'
            try{if($pick.ShowDialog() -eq 'OK'){if(Confirm-Minecraft $win ('Copy the selected closed world into '+$s.World+'? No files are moved or overwritten.')){Start-MinecraftJob $win 'Import' $pick.SelectedPath}}}finally{$pick.Dispose()}
        }
        CopyLocal={param($win)[Windows.Clipboard]::SetText(('127.0.0.1:'+$win.Tag.Settings.Port));Set-MinecraftNote $win 'Same-PC address copied.'}
        CopyLAN={param($win)
            $ips=@(Get-NetIPConfiguration -ErrorAction Stop|Where-Object {$_.IPv4DefaultGateway -and $_.IPv4Address}|ForEach-Object {$_.IPv4Address.IPAddress}|Where-Object {$_ -and $_ -notmatch '^(127\.|169\.254\.)'}|Select-Object -Unique)
            if($ips.Count -ne 1){throw 'No single unambiguous LAN IPv4 found. Check Windows ipconfig and use the correct adapter address.'}
            [Windows.Clipboard]::SetText(($ips[0]+':'+$win.Tag.Settings.Port));Set-MinecraftNote $win 'LAN address copied. This does not confirm remote access.'
        }
        OpenData={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Data);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Data+'"')}
        OpenBackups={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Backups);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Backups+'"')}
        ReturnGame={param($win)Focus-DediDeckFleetDashboard $win}
    }
    foreach($id in $actions.Keys){
        $button=$w.FindName($id);$button.Tag=$actions[$id]
        $button.Add_Click({param($sender,$e)$win=[Windows.Window]::GetWindow($sender);if(!$win -or !$sender.IsEnabled){return};try{& $sender.Tag $win}catch{Set-MinecraftNote $win ('Operation paused: '+$_.Exception.Message)};try{Update-MinecraftWorkspace $win}catch{Set-MinecraftNote $win ('Monitor: '+$_.Exception.Message)}})
    }
    $w.Add_Closing({param($sender,$e)if(Test-DediDeckFleetWorkspaceActive $sender.Tag){$e.Cancel=$true;Set-MinecraftNote $sender 'Wait for the active operation and stop Minecraft before closing this window. Back to dashboard remains available.'}})
    return $w
}
function Show-MinecraftWorkspace {
    if(Focus-DediDeckExistingFleetWindow 'minecraft-java'){return}
    $layout=Get-MinecraftLayout;$protected=@(Get-MinecraftProtectedPaths)
    Assert-MinecraftLayout $layout $protected;Assert-MinecraftOffline $layout
    $settings=Read-MinecraftProfile $layout
    $window=New-MinecraftWorkspace $script:modernWindow $layout $settings $protected
    Open-DediDeckFleetWindow 'minecraft-java' $window
}
