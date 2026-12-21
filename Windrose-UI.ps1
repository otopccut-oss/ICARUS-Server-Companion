# One game workspace; use shared DediDeck theme, installer and backup primitives.
. (Join-Path $PSScriptRoot 'Windrose-Core.ps1')
function Get-WindroseProtectedPaths { @(@($script:install,$script:data,$script:steam,$homeDir,$PSScriptRoot)|Where-Object {$_}) }
function Set-WindroseNote($w,[string]$message){$w.FindName('ActionNote').Text=$message}
function Confirm-Windrose($w,[string]$message){
    if(Get-Command Show-NativeDialog -ErrorAction SilentlyContinue){return (Show-NativeDialog $message $true 'Windrose server' 'Continue' 'Cancel' -Owner $w)}
    return ([Windows.MessageBox]::Show($w,$message,'Windrose server','YesNo','Warning','No') -eq 'Yes')
}
function Test-WindroseSessionActive($u){
    if($u.Launcher){try{if(!$u.Launcher.HasExited){return $true}}catch{return $true}}
    if(@(Get-WindroseOwnProcesses $u.Layout).Count){return $true}
    if($u.LaunchAt -and ([DateTime]::UtcNow - $u.LaunchAt).TotalSeconds -lt 20){return $true}
    return $false
}
function Assert-WindroseWorkspaceIdle($w){
    $u=$w.Tag
    if($u.Job -or $u.Worker -or $u.LaunchAt -or $u.Launcher){throw 'Finish active operations and wait for the Windrose console to exit first.'}
    Assert-WindroseLayout $u.Layout $u.Protected;Assert-WindroseOffline
    if(Get-Command Assert-DediDeckFleetTransition -ErrorAction SilentlyContinue){Assert-DediDeckFleetTransition 'windrose'}
}
function Reload-WindroseSettings($w){
    $u=$w.Tag;$u.Config=$null;$u.ConfigError=''
    $list=$w.FindName('WorldList');$list.Items.Clear()
    try{
        $c=Read-WindroseConfig $u.Layout
        $u.Config=$c
        if(!$c){
            if(!$u.DraftMode){
                $u.DraftMode=$true
                $w.FindName('ServerName').Text='My Windrose server';$w.FindName('Password').Password=''
                $w.FindName('Players').Text='4';$w.FindName('Region').Text='';$w.FindName('Port').Text='7777';$w.FindName('Direct').IsChecked=$false
            }
            $w.FindName('ConfigNote').Text='First launch: enter draft settings now. Install, start once, then close the official server console. Save your draft after the native configuration is generated. Drafts stay in this window.'
            return
        }
        $s=$c.Settings
        if(!$u.DraftMode){$w.FindName('ServerName').Text=[string]$s.ServerName;$w.FindName('Password').Password=[string]$s.Password
        $w.FindName('Players').Text=[string]$s.MaxPlayerCount;$w.FindName('Region').Text=[string]$s.UserSelectedRegion
        $w.FindName('Port').Text=[string]$s.DirectConnectionServerPort;$w.FindName('Direct').IsChecked=$s.UseDirectConnection}
        $current=New-Object Windows.Controls.ListBoxItem;$current.Tag='';$current.Content='Keep current world ('+$s.WorldIslandId+')';[void]$list.Items.Add($current)
        foreach($group in @(Get-WindroseWorlds $u.Layout|Group-Object Id)){
            $world=$group.Group[0]
            $item=New-Object Windows.Controls.ListBoxItem;$item.Tag=$world.Id
            $item.Content=($world.Name+' | '+$world.Preset+' | '+$world.Version+' | '+$world.Id.Substring(0,8))
            if(@($group.Group.Version|Select-Object -Unique).Count -gt 1){$item.Content+=' (multiple versions — review manually)';$item.IsEnabled=$false}
            [void]$list.Items.Add($item)
        }
        $list.SelectedIndex=0
        $w.FindName('ConfigNote').Text=if($u.DraftMode){'Native configuration generated. Review your draft and Save settings before starting again, or Reload to discard the draft.'}else{'Edit while offline, then Save settings. The world database and server identity remain unchanged.'}
    }catch{$u.Config=$null;$u.ConfigError='Configuration or world metadata needs review. DediDeck will not edit it.';$w.FindName('ConfigNote').Text=$u.ConfigError}
}
function Read-WindroseWindowSettings($w){
    $selected=$w.FindName('WorldList').SelectedItem
    ConvertTo-WindroseSettings ([pscustomobject]@{
        Name=$w.FindName('ServerName').Text;Password=$w.FindName('Password').Password;Players=$w.FindName('Players').Text
        Region=$w.FindName('Region').Text;Port=$w.FindName('Port').Text;Direct=($w.FindName('Direct').IsChecked -eq $true)
        WorldId=$(if($selected){[string]$selected.Tag}else{''})
    })
}
function Start-WindroseBackupJob($w,[string]$Action){
    Assert-WindroseWorkspaceIdle $w
    $u=$w.Tag;$u.JobAction=$Action;$u.OperationError=''
    $protectedJson=ConvertTo-DediDeckProtectedPathJson $u.Protected
    $u.Job=Start-Job -ErrorAction Stop -ArgumentList $u.AppRoot,$u.Layout.LocalAppData,$protectedJson -ScriptBlock {
        param($App,$Base,$ProtectedJson)
        $ErrorActionPreference='Stop'
        . (Join-Path $App 'Core.ps1')
        . (Join-Path $App 'GameCatalog-Core.ps1')
        . (Join-Path $App 'Windrose-Core.ps1')
        $layout=Get-WindroseLayout $Base;Assert-WindroseLayout $layout @(ConvertFrom-DediDeckProtectedPathJson $ProtectedJson)
        [pscustomobject]@{BackupPath=(New-WindroseBackup $layout)}
    }
    Set-WindroseNote $w 'Checking and verifying offline Windrose save data...'
}
function Start-WindroseInstallWorker($w,[bool]$Repair,[bool]$Fresh=$false){
    Assert-WindroseWorkspaceIdle $w
    $u=$w.Tag;$p=$u.Layout
    if($Fresh -and (Test-WindroseHasBackupData $p)){throw 'Native data appeared during preflight. Retry for a verified backup.'}
    [void][IO.Directory]::CreateDirectory($p.OperationLogs)
    $stamp=[guid]::NewGuid().ToString('N')
    $u.Out=Join-Path $p.OperationLogs ("install_$stamp.log");$u.Err=Join-Path $p.OperationLogs ("install_$stamp.err.log")
    $worker=Join-Path $u.AppRoot 'Install-Worker.ps1'
    if(!(Test-Path -LiteralPath $worker -PathType Leaf)){throw 'Installer worker missing from this DediDeck package.'}
    $args='-NoProfile -ExecutionPolicy Bypass -File "'+$worker+'" -Install "'+$p.Install+'" -Steam "'+$p.Steam+'" -GameId windrose'
    if($Repair){$args+=' -Validate'}
    if($Fresh){$args+=' -RequireFreshWindrose'}
    $u.LogKind='Install';$u.OperationError=''
    $u.Worker=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $u.Out -RedirectStandardError $u.Err -PassThru -ErrorAction Stop
    $u.LogKind='Install'
    Set-WindroseNote $w 'SteamCMD is downloading or updating the official dedicated server.'
}
function Assert-WindroseStartConfig($w){
    $u=$w.Tag;$p=$u.Layout
    if(!(Test-WindroseInstalled $p)){throw 'Install or repair Windrose first.'}
    $c=Read-WindroseConfig $p
    if($c){
        if($c.Settings.CanLaunchMultipleServerInstances){throw 'Save settings first to disable multiple native instances.'}
        if($c.Settings.IsPasswordProtected -ne (([string]$c.Settings.Password).Length -gt 0)){throw 'Password protection does not match the actual password. Reload and save settings.'}
        if($c.Settings.UseDirectConnection){
            $port=0
            if(![int]::TryParse([string]$c.Settings.DirectConnectionServerPort,[ref]$port) -or $port -lt 1024 -or $port -gt 65535){throw 'Invalid direct connection port.'}
            if(@(Get-WindrosePortConflict $port).Count){throw 'The configured direct TCP/UDP port is in use.'}
        }
    }elseif(Test-Path -LiteralPath (Join-Path $p.Data 'SaveProfiles') -PathType Container){
        if(@(Get-ValheimFileTree (Join-Path $p.Data 'SaveProfiles')).Count){throw 'Existing world data without a unique server description: launch refused. Review manually.'}
    }
    return $c
}
function Start-WindroseSession($w,[bool]$Fresh=$false){
    Assert-WindroseWorkspaceIdle $w
    $u=$w.Tag;$p=$u.Layout;$config=Assert-WindroseStartConfig $w
    if($Fresh -and (Test-WindroseHasBackupData $p)){throw 'Native data appeared during preflight. Retry for a verified backup.'}
    if($u.ExpectedConfigHash -cne $(if($config){$config.Hash}else{''})){throw 'Native configuration changed during backup. Reload and retry.'}
    if(Get-Command Assert-DediDeckFleetLaunchPorts -ErrorAction SilentlyContinue){
        $ports=@()
        if($config -and $config.Settings.UseDirectConnection){$ports=@([int]$config.Settings.DirectConnectionServerPort)}
        Assert-DediDeckFleetLaunchPorts 'windrose' $ports @('TCP','UDP')
    }
    # Official Windows foreground launcher, not a guessed invocation of Unreal or a forced termination.
    $cmd=Join-Path $env:SystemRoot 'System32\cmd.exe'
    if(!(Test-Path -LiteralPath $cmd -PathType Leaf)){throw 'Windows command processor not found.'}
    Assert-WindroseOffline;Assert-WindroseLayout $p $u.Protected
    $u.OperationError='';$u.LaunchAt=[DateTime]::UtcNow;$u.SeenOwn=$false;$u.StopRequested=$false;$u.InviteEvidence=$false;$u.LogKind='Server';$u.LastConfig=$config
    try{
        $u.Launcher=Start-Process -FilePath $cmd -ArgumentList '/d /c StartServerForeground.bat' -WorkingDirectory $p.Install -WindowStyle Normal -PassThru -ErrorAction Stop
        Set-WindroseNote $w 'Official server console launched. Watch for the invite code. Do not close DediDeck while the server is active.'
    }catch{$u.LaunchAt=$null;throw}
}
function Start-WindroseProtectedAction($w,[string]$Action){
    Assert-WindroseWorkspaceIdle $w
    if($Action -in @('Install','Repair','Start') -and !(Test-WindroseHasBackupData $w.Tag.Layout)){
        switch($Action){
            'Install'{Start-WindroseInstallWorker $w $false $true}
            'Repair'{Start-WindroseInstallWorker $w $true $true}
            'Start'{Start-WindroseSession $w $true}
        }
    }else{Start-WindroseBackupJob $w $Action}
}
function Complete-WindroseWork($w){
    $u=$w.Tag
    if($u.Job -and $u.Job.State -in @('Completed','Failed','Stopped')){
        $job=$u.Job;$action=$u.JobAction;$u.Job=$null;$u.JobAction=''
        try{
            $r=@(Receive-Job $job -ErrorAction Stop)
            if($job.State -ne 'Completed' -or $r.Count -ne 1 -or !$r[0].PSObject.Properties['BackupPath']){throw 'Offline backup did not return a confirmed result.'}
            if($r[0].BackupPath){Set-WindroseNote $w ('Verified backup: '+[IO.Path]::GetFileName($r[0].BackupPath))}
            else{Set-WindroseNote $w 'No existing Windrose save/config files to back up.'}
            switch($action){
                'Start'{Start-WindroseSession $w}
                'Install'{Start-WindroseInstallWorker $w $false}
                'Repair'{Start-WindroseInstallWorker $w $true}
            }
        }catch{$u.OperationError=('Backup / '+$action+' paused: '+$_.Exception.Message);Set-WindroseNote $w $u.OperationError}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
    }
    if($u.Worker -and $u.Worker.HasExited){
        $exit=$u.Worker.ExitCode;$u.Worker.Dispose();$u.Worker=$null
        if($exit -eq 0 -and (Test-WindroseInstalled $u.Layout)){Set-WindroseNote $w 'SteamCMD confirmed installation/update. Test the actual server before relying on compatibility.'}
        else{$u.OperationError='Installation/update not confirmed (exit '+$exit+'). Review SteamCMD output and retry.';Set-WindroseNote $w $u.OperationError}
        Reload-WindroseSettings $w
    }
    if($u.LaunchAt -and !(Test-WindroseSessionActive $u)){
        if($u.Launcher){$u.Launcher.Dispose();$u.Launcher=$null}
        $seen=$u.SeenOwn;$u.LaunchAt=$null;$u.StopRequested=$false;$u.SeenOwn=$false;$u.InviteEvidence=$false
        Reload-WindroseSettings $w
        if($seen){
            Set-WindroseNote $w 'Server and launcher exited. Starting offline backup; process exit is not proof of save consistency.'
            try{Start-WindroseBackupJob $w 'PostStop'}catch{Set-WindroseNote $w ('Offline backup unavailable: '+$_.Exception.Message)}
        }else{Set-WindroseNote $w 'Launcher exited without observing the dedicated process. Check the official console or log and retry.'}
    }
}
function Update-WindroseWorkspace($w){
    $u=$w.Tag;$p=$u.Layout
    Complete-WindroseWork $w
    $all=@(Get-WindroseProcesses);$own=@(Get-WindroseOwnProcesses $p);$active=($null -ne $u.LaunchAt -and (Test-WindroseSessionActive $u))
    $other=if(Get-Process -Name steamcmd -ErrorAction SilentlyContinue){'SteamCMD'}elseif(Get-Command Get-DediDeckFleetTransition -ErrorAction SilentlyContinue){Get-DediDeckFleetTransition 'windrose'}else{''}
    $busy=$null -ne $u.Job -or $null -ne $u.Worker
    if($u.LaunchAt -and $own.Count){$u.SeenOwn=$true}
    $config=$u.Config
    if($active){try{$fresh=Read-WindroseConfig $p;if($fresh){$config=$fresh;$u.LastConfig=$fresh}}catch{$config=$u.LastConfig}}
    $invite='';$pass=''
    if($config){$invite=[string]$config.Settings.InviteCode;$pass=[string]$config.Settings.Password}
    $log=''
    if($u.LogKind -eq 'Install'){
        $log=(Read-ValheimLogTail $u.Out)+[Environment]::NewLine+(Read-ValheimLogTail $u.Err)
    }elseif($u.LogKind -eq 'Server' -and $u.LaunchAt){
        $log=Get-WindroseLogTail $p $u.LaunchAt
        if($own.Count -and (Test-WindroseInviteEvidence $log $invite)){$u.InviteEvidence=$true}
        if(!$log){$log='Live official console is available. No new session log file has been identified yet.'}
    }elseif($u.LogKind -eq 'Server'){$log=$u.LastDisplayedLog}
    if($u.OperationError){$log=$u.OperationError+[Environment]::NewLine+$log}
    if($pass -and $pass.Length -gt 0){$log=$log.Replace($pass,'[password hidden]')}
    if($invite){$log=$log.Replace($invite,'[invite hidden]')}
    if($w.FindName('LiveLog').Text -cne $log){$w.FindName('LiveLog').Text=$log;$w.FindName('LiveLog').ScrollToEnd()}
    $u.LastDisplayedLog=$log
    $state='SERVER STOPPED';$detail='Ready to install or start.';$color='StatusRed'
    if($u.Worker){$state='INSTALLING / UPDATING';$detail='SteamCMD is running.';$color='StatusYellow'}
    elseif($u.Job){$state='VERIFYING OFFLINE BACKUP';$detail='Wait for verification before proceeding.';$color='StatusYellow'}
    elseif($active -and $u.StopRequested){$state='WAITING FOR SHUTDOWN';$detail='Close the official Windrose console after all players leave.';$color='StatusYellow'}
    elseif($active -and $own.Count -and $u.InviteEvidence){$state='INVITE REPORTED';$detail='Fresh log reported the invite code; confirm by joining in game.';$color='StatusGreen'}
    elseif($active){$state='SERVER STARTING / ACTIVE';$detail='Watch the official console for the invite code, then try joining.';$color='StatusYellow'}
    elseif($all.Count){$state='WINDROSE PROCESS DETECTED';$detail='Not launched in this session. Close its own console before managing.';$color='StatusYellow'}
    elseif($other){$detail=('Wait for '+$other+' to finish its current operation. Other running servers can stay online.')}
    $w.FindName('ServerStatus').Text=$state;$w.FindName('ServerStatus').SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$color)
    $w.FindName('ServerDetail').Text=$detail
    $session='Uptime: —'
    if($active -and $u.LaunchAt){$elapsed=[DateTime]::UtcNow - $u.LaunchAt;$ram=($own|Measure-Object -Property WorkingSet64 -Sum).Sum;$session=('Launch elapsed: {0:hh\:mm\:ss} | RAM: {1:N2} GiB' -f $elapsed,($ram/1GB))}
    $w.FindName('SessionInfo').Text=$session
    $w.FindName('InviteInfo').Text=if($invite){'Invite code available (copy privately)'}else{'Invite code: not generated'}
    $w.FindName('NetworkInfo').Text=if($config -and $config.Settings.UseDirectConnection){'Direct mode: TCP and UDP '+$config.Settings.DirectConnectionServerPort+'. Configure network access manually; no automatic router or firewall changes.'}else{'Invite mode — Windrose: Play → Connect to Server. The code does not prove connectivity.'}
    $idle=!$busy -and !$active -and !$u.LaunchAt -and !$all.Count -and !$other
    $installed=Test-WindroseInstalled $p
    $w.FindName('Start').IsEnabled=$idle -and $installed -and !$u.ConfigError -and !($u.DraftMode -and $u.Config)
    $w.FindName('Stop').IsEnabled=$active -and !$busy -and $null -ne $u.LaunchAt
    foreach($id in @('Install','Backup')){$w.FindName($id).IsEnabled=$idle}
    $w.FindName('Repair').IsEnabled=$idle -and $installed
    foreach($id in @('ServerName','Password','Players','Region','Port','Direct')){$w.FindName($id).IsEnabled=$idle -and !$u.ConfigError}
    foreach($id in @('WorldList','Save')){$w.FindName($id).IsEnabled=$idle -and $null -ne $u.Config}
    $w.FindName('Reload').IsEnabled=$idle
    $w.FindName('CopyInvite').IsEnabled=[bool]$invite
    $w.FindName('OpenData').IsEnabled=Test-Path -LiteralPath $p.Data -PathType Container
    $w.FindName('OpenBackups').IsEnabled=Test-Path -LiteralPath $p.Backups -PathType Container
    $w.FindName('ReturnGame').IsEnabled=$true
}
function New-WindroseWorkspace($Owner,$Layout,[string[]]$Protected=@()){
    Assert-WindroseLayout $Layout $Protected
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'WindroseWorkspace.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){
        if($Owner.IsLoaded){$w.Owner=$Owner};$w.FontSize=$Owner.FontSize;$w.Icon=$Owner.Icon
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','StatusYellow','StatusRed','StartBg','StopBg','ActionText','ScrollTrack','ScrollThumb')){
            $brush=$Owner.Resources[$key]
            if($brush -and ('CompanionThemeResources' -as [type])){[CompanionThemeResources]::SetBrush($w.Resources,$key,$brush.Color.ToString())}
        }
        if('CompanionThemeResources' -as [type]){[CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$w.Resources)}
    }else{$w.WindowStartupLocation='CenterScreen'}
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width);$w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    if(Get-Command Get-GameLibraryArtwork -ErrorAction SilentlyContinue){$w.FindName('GameArt').Source=Get-GameLibraryArtwork 'windrose'}
    $w.Tag=@{Layout=$Layout;Protected=@($Protected);AppRoot=$PSScriptRoot;DraftMode=$false;OperationError='';Config=$null;ConfigError='';Job=$null;JobAction='';Worker=$null;Launcher=$null;LaunchAt=$null;SeenOwn=$false;StopRequested=$false;InviteEvidence=$false;LogKind='';Out='';Err='';ExpectedConfigHash='';LastDisplayedLog='';LastConfig=$null}
    $w.FindName('StorageInfo').Text=$Layout.Root+"`r`nServer / R5 / Saved • separate backups & SteamCMD"
    Reload-WindroseSettings $w
    Initialize-DediDeckWindowPresentation $w
    $actions=@{
      Install={param($win)Assert-WindroseWorkspaceIdle $win;if(Confirm-Windrose $win 'Install or update Windrose from SteamCMD? Existing save files will be backed up first. The official guide recommends at least 35 GB storage.'){Start-WindroseProtectedAction $win 'Install'}}
      Repair={param($win)Assert-WindroseWorkspaceIdle $win;if(Confirm-Windrose $win 'Verify or repair Windrose using SteamCMD after an offline backup?'){Start-WindroseProtectedAction $win 'Repair'}}
      Start={param($win)
        Assert-WindroseWorkspaceIdle $win;$config=Assert-WindroseStartConfig $win
        if(!$config){if(!(Confirm-Windrose $win 'First start does not apply draft settings and may create an unprotected server and a new world. Use a disposable test world, watch the official console, stop once it generates files, then set a password. Continue?')){return}}
        elseif(!$config.Settings.IsPasswordProtected){if(!(Confirm-Windrose $win 'This server has no password. Anyone who obtains the invite may be able to join. Start with the saved settings?')){return}}
        elseif(!(Confirm-Windrose $win 'Start with the settings saved in native JSON? Unsaved edits on this page will not be applied.')){return}
        $win.Tag.ExpectedConfigHash=if($config){$config.Hash}else{''}
        Start-WindroseProtectedAction $win 'Start'
      }
      Stop={param($win)
        if(Confirm-Windrose $win 'Ask players to leave and allow time to save. Then close the official Windrose foreground console window, as described by the game developers. DediDeck will wait for the process and launcher to exit; it will not force terminate or claim save consistency. Continue?'){
            $win.Tag.StopRequested=$true;Set-WindroseNote $win 'Switch to the Windrose console on the taskbar and close that window. Wait here for shutdown and offline backup.'
        }
      }
      Save={param($win)
        Assert-WindroseWorkspaceIdle $win;$s=Read-WindroseWindowSettings $win
        if(!$s.Password -and !(Confirm-Windrose $win 'Save this server without a join password? Keep the invite private.')){return}
        $win.Tag.Config=Save-WindroseConfig $win.Tag.Layout $s $win.Tag.Config.Hash
        $win.Tag.DraftMode=$false
        Reload-WindroseSettings $win;Set-WindroseNote $win 'Native settings saved. Original JSON preserved in private backups.'
      }
      Reload={param($win)
        Assert-WindroseWorkspaceIdle $win
        if($win.Tag.DraftMode -and $win.Tag.Config){
            if(!(Confirm-Windrose $win 'Discard the draft and reload native saved settings?')){return}
            $win.Tag.DraftMode=$false
        }
        Reload-WindroseSettings $win
        if($win.Tag.DraftMode){Set-WindroseNote $win 'Draft retained. Save after native settings exist.'}else{Set-WindroseNote $win 'Reloaded saved settings and world metadata.'}
      }
      Backup={param($win)Start-WindroseBackupJob $win 'Backup'}
      OpenData={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Data);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Data+'"')}
      OpenBackups={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Backups);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Backups+'"')}
      CopyInvite={param($win)
        $c=Read-WindroseConfig $win.Tag.Layout
        if(!$c){throw 'No native invite code found.'}
        [Windows.Clipboard]::SetText([string]$c.Settings.InviteCode);Set-WindroseNote $win 'Invite code copied. Share privately; send the password separately.'
      }
      ReturnGame={param($win)Focus-DediDeckFleetDashboard $win}
    }
    foreach($id in $actions.Keys){
        $b=$w.FindName($id);$b.Tag=$actions[$id]
        $b.Add_Click({param($sender,$e)$win=[Windows.Window]::GetWindow($sender);if(!$win -or !$sender.IsEnabled){return};try{& $sender.Tag $win}catch{$win.Tag.OperationError=$_.Exception.Message;Set-WindroseNote $win $win.Tag.OperationError};try{if($win.IsVisible){Update-WindroseWorkspace $win}}catch{Set-WindroseNote $win ('Monitor: '+$_.Exception.Message)}})
    }
    $w.Add_Closing({param($sender,$e)$u=$sender.Tag;if($u.Job -or $u.Worker -or $u.LaunchAt -or $u.Launcher){$e.Cancel=$true;Set-WindroseNote $sender 'Finish the active operation and close the Windrose foreground console before closing this window. Back to dashboard is available.'}})
    return $w
}
function Show-WindroseWorkspace {
    if(Focus-DediDeckExistingFleetWindow 'windrose'){return}
    if(@(Get-WindroseProcesses).Count){throw 'A Windrose process is running outside this DediDeck workspace. Stop it in its own console before opening a managed workspace.'}
    $p=Get-WindroseLayout;$protected=@(Get-WindroseProtectedPaths);Assert-WindroseLayout $p $protected
    foreach($path in $protected){[void](Assert-ValheimOrdinaryPath $path)}
    $window=New-WindroseWorkspace $script:modernWindow $p $protected
    Open-DediDeckFleetWindow 'windrose' $window
}
