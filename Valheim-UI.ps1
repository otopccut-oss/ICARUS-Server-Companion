# Game-specific workspace opened within the DediDeck WPF application.
# No ICARUS settings or path changes. No public game activation until Windows tests.
if(!(Get-Command Initialize-DediDeckWindowPresentation -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ContextTips.ps1')}
. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Native.ps1')

function Get-ValheimProtectedPaths {
    @(@($script:install,$script:data,$script:steam,$homeDir,$PSScriptRoot)|Where-Object {$_})
}
function Assert-ValheimWorkspaceIdle($Window){
    $u=$Window.Tag
    if($u.Job -or $u.Worker -or $u.Identity -or $u.Uncertain){throw 'Wait for the active Valheim operation to finish or stop the server first.'}
    Assert-ValheimLayout $u.Layout $u.Protected;Assert-ValheimOffline
    if(Get-Command Assert-DediDeckFleetTransition -ErrorAction SilentlyContinue){Assert-DediDeckFleetTransition 'valheim'}
}
function Set-ValheimNote($Window,[string]$Message){
    $Window.FindName('ActionNote').Text=$Message
}
function Confirm-Valheim($Window,[string]$Message){
    # Theme-aware and owner-scoped; fall back to the standard default-No prompt.
    if(Get-Command Show-NativeDialog -ErrorAction SilentlyContinue){try{return (Show-NativeDialog $Message $true 'Valheim server' 'Continue' 'Cancel' -Owner $Window)}catch{}}
    return ([Windows.MessageBox]::Show($Window,$Message,'DediDeck | Valheim','YesNo','Warning','No') -eq 'Yes')
}
function Read-ValheimWindowSettings($Window){
    ConvertTo-ValheimSettings ([pscustomobject]@{
        Name=$Window.FindName('ServerName').Text;World=$Window.FindName('WorldName').Text;Port=$Window.FindName('Port').Text
        Password=$Window.FindName('Password').Password;Public=($Window.FindName('Public').IsChecked -eq $true);Crossplay=($Window.FindName('Crossplay').IsChecked -eq $true)
    })
}
function Update-ValheimWorldList($Window){
    $combo=$Window.FindName('WorldName');$previous=$combo.Text
    $combo.Items.Clear()
    foreach($world in @(Get-ValheimWorldPairs $Window.Tag.Layout)){[void]$combo.Items.Add($world)}
    $combo.Text=$previous
}
function Set-ValheimWindowSettings($Window,$Settings){
    $Window.FindName('ServerName').Text=$Settings.Name;$Window.FindName('WorldName').Text=$Settings.World
    $Window.FindName('Port').Text=[string]$Settings.Port;$Window.FindName('Password').Password=$Settings.Password
    $Window.FindName('Public').IsChecked=$Settings.Public;$Window.FindName('Crossplay').IsChecked=$Settings.Crossplay
    Update-ValheimWorldList $Window
}
function Start-ValheimBackupJob($Window,[string]$Action){
    Assert-ValheimWorkspaceIdle $Window
    $u=$Window.Tag
    $u.JobAction=$Action
    $protectedJson=ConvertTo-DediDeckProtectedPathJson $u.Protected
    $u.Job=Start-Job -ErrorAction Stop -ArgumentList $u.AppRoot,$u.Layout.LocalAppData,$protectedJson -ScriptBlock {
        param($App,$Base,$ProtectedJson)
        $ErrorActionPreference='Stop'
        . (Join-Path $App 'Core.ps1')
        . (Join-Path $App 'GameCatalog-Core.ps1')
        . (Join-Path $App 'Valheim-Core.ps1')
        $layout=Get-ValheimLayout $Base
        Assert-ValheimLayout $layout @(ConvertFrom-DediDeckProtectedPathJson $ProtectedJson)
        $result=New-ValheimBackup $layout
        [pscustomobject]@{BackupPath=$result}
    }
    Set-ValheimNote $Window 'Checking and backing up existing Valheim save data offline...'
}
function Start-ValheimInstallWorker($Window,[bool]$Validate){
    Assert-ValheimWorkspaceIdle $Window
    $u=$Window.Tag;$p=$u.Layout
    [void][IO.Directory]::CreateDirectory($p.Logs)
    $stamp=[guid]::NewGuid().ToString('N')
    $u.Out=Join-Path $p.Logs ("install_$stamp.log");$u.Err=Join-Path $p.Logs ("install_$stamp.err.log")
    $worker=Join-Path $u.AppRoot 'Install-Worker.ps1'
    $args='-NoProfile -ExecutionPolicy Bypass -File "'+$worker+'" -Install "'+$p.Install+'" -Steam "'+$p.Steam+'" -GameId valheim'
    if($Validate){$args+=' -Validate'}
    $u.Worker=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $u.Out -RedirectStandardError $u.Err -PassThru
    $u.WorkerKind='Install';$u.LogViewKind='Install'
    Set-ValheimNote $Window 'SteamCMD installation / update requested. Wait for completion.'
}
function Start-ValheimSession($Window){
    Assert-ValheimWorkspaceIdle $Window
    $u=$Window.Tag;$p=$u.Layout
    $settings=$u.Settings
    if(!$settings){throw 'Save Valheim settings first.'}
    if(Get-Command Assert-DediDeckFleetLaunchPorts -ErrorAction SilentlyContinue){Assert-DediDeckFleetLaunchPorts 'valheim' @($settings.Port,($settings.Port+1))}
    $u.LogPath=Join-Path $p.Logs ('session_'+[guid]::NewGuid().ToString('N')+'.log')
    $u.Ready=$false;$u.JoinCode='';$u.StopRequested=$false;$u.StopAt=$null;$u.StartAt=Get-Date
    $u.LogViewKind='Server'
    $u.Uncertain=$true
    try{
        $u.Identity=Start-ValheimNativeServer $p $settings $u.LogPath
        $u.Uncertain=$false
        Set-ValheimNote $Window 'Valheim process launched. Waiting for the official readiness message.'
    }catch{
        if(!@(Get-ValheimProcesses).Count){$u.Uncertain=$false}
        throw
    }
}
function Request-ValheimStop($Window){
    $u=$Window.Tag
    if($u.Worker -or $u.Job -or !(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){throw 'No verified DediDeck-managed server is available to stop. Use Ctrl+C in its own console if it was launched externally.'}
    if(!(Confirm-Valheim $Window 'Players may still be connected. Ask everyone to leave first. Send a graceful Ctrl+C request to the verified Valheim console? Do not close the console or force terminate the server.')){return}
    Assert-ValheimLayout $u.Layout $u.Protected
    if(!(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){throw 'Server identity changed. No stop signal sent.'}
    [void][IO.Directory]::CreateDirectory($u.Layout.Logs)
    $stamp=[guid]::NewGuid().ToString('N')
    $u.Out=Join-Path $u.Layout.Logs ("stop_$stamp.log");$u.Err=Join-Path $u.Layout.Logs ("stop_$stamp.err.log")
    $worker=Join-Path $u.AppRoot 'Valheim-StopWorker.ps1'
    $args='-NoProfile -ExecutionPolicy Bypass -File "'+$worker+'" -ServerPid '+$u.Identity.Pid+' -StartedTicks '+$u.Identity.Ticks
    $u.Worker=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $args -WindowStyle Hidden -RedirectStandardOutput $u.Out -RedirectStandardError $u.Err -PassThru
    $u.WorkerKind='Stop';$u.StopRequested=$true;$u.StopAt=Get-Date
    Set-ValheimNote $Window 'Requesting graceful shutdown. Waiting for actual process exit.'
}
function Complete-ValheimWork($Window){
    $u=$Window.Tag
    if($u.Job -and $u.Job.State -in @('Completed','Failed','Stopped')){
        $job=$u.Job;$action=$u.JobAction;$u.Job=$null;$u.JobAction=''
        try{
            $received=@(Receive-Job $job -ErrorAction Stop)
            if($job.State -ne 'Completed' -or $received.Count -ne 1 -or !$received[0].PSObject.Properties['BackupPath']){throw 'Offline backup did not return a confirmed result.'}
            if($received[0].BackupPath){Set-ValheimNote $Window ('Verified backup: '+[IO.Path]::GetFileName($received[0].BackupPath))}
            else{Set-ValheimNote $Window 'There were no existing server save files to back up.'}
            switch($action){
                'Start' {Start-ValheimSession $Window}
                'Install' {Start-ValheimInstallWorker $Window $false}
                'Repair' {Start-ValheimInstallWorker $Window $true}
                'PostStop' {Update-ValheimWorldList $Window}
            }
        }catch{Set-ValheimNote $Window ('Operation paused: '+$_.Exception.Message)}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
    }
    if($u.Worker -and $u.Worker.HasExited){
        $exit=$u.Worker.ExitCode;$kind=$u.WorkerKind;$u.Worker.Dispose();$u.Worker=$null;$u.WorkerKind=''
        if($kind -eq 'Install'){
            if($exit -eq 0 -and (Test-Path -LiteralPath $u.Layout.Exe -PathType Leaf)){Set-ValheimNote $Window 'SteamCMD confirmed install/update. Start the server to test compatibility.'}
            else{Set-ValheimNote $Window 'Installation/update not confirmed. Review the install log and retry; existing saves were not removed.'}
        }elseif($kind -eq 'Stop'){
            if($exit -eq 0){Set-ValheimNote $Window 'Ctrl+C request sent. Wait for the server to finish saving and exit.'}
            else{$u.StopRequested=$false;Set-ValheimNote $Window 'Automatic Ctrl+C could not be confirmed. Open the Valheim server console and press Ctrl+C there. No force kill was attempted.'}
        }
    }
    if($u.Uncertain -and !@(Get-ValheimProcesses).Count){$u.Uncertain=$false}
    if($u.Identity -and !($u.Worker -and $u.WorkerKind -eq 'Stop') -and !(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){
        # If any server process is still present, do not assert shutdown or back up.
        if(@(Get-ValheimProcesses).Count){$u.Uncertain=$true}
        $u.Identity=$null;$u.Ready=$false;$u.JoinCode=''
        $wasStop=$u.StopRequested;$u.StopRequested=$false
        if(!$u.Uncertain){Set-ValheimNote $Window 'Valheim server process exited. World consistency still depends on the game completing its save.';Update-ValheimWorldList $Window}
        if($wasStop -and !$u.Uncertain -and !$u.Worker -and !$u.Job){
            try{Start-ValheimBackupJob $Window 'PostStop'}catch{Set-ValheimNote $Window ('Server exited; offline backup unavailable: '+$_.Exception.Message)}
        }
    }
}
function Update-ValheimWorkspace($Window){
    $u=$Window.Tag;$p=$u.Layout
    Complete-ValheimWork $Window
    $running=@(Get-ValheimProcesses).Count -gt 0
    $other=if(Get-Command Get-DediDeckFleetTransition -ErrorAction SilentlyContinue){Get-DediDeckFleetTransition 'valheim'}else{''}
    $busy=$null -ne $u.Job -or $null -ne $u.Worker
    $own=Test-ValheimProcessIdentity $u.Identity $p.Exe
    $installed=Test-Path -LiteralPath $p.Exe -PathType Leaf
    $steamRunning=!!(Get-Process -Name steamcmd -ErrorAction SilentlyContinue)
    $offline=!$running -and !$other -and !$busy -and !$u.Uncertain -and !$steamRunning
    $log=''
    try{
        if($u.LogViewKind -eq 'Install'){
            if($u.Out){$log=Read-ValheimLogTail $u.Out}
            if($u.Err){$log+="`r`n"+(Read-ValheimLogTail $u.Err 8192)}
            $Window.FindName('LogTitle').Text='STEAMCMD INSTALL LOG'
        }elseif($u.LogPath){
            $log=Read-ValheimLogTail $u.LogPath
            if($own -and (Test-ValheimReadyLog $log)){$u.Ready=$true}
            if($own -and $u.Settings.Crossplay){
                $freshCode=Get-ValheimJoinCode $log
                if($freshCode){$u.JoinCode=$freshCode}
            }
            $Window.FindName('LogTitle').Text='LIVE VALHEIM LOG'
        }
    }catch{$log='Log read temporarily unavailable.'}
    if(!$own -or !$u.Settings.Crossplay){$u.JoinCode=''}
    # Preserve raw local logs but hide recognizable join codes in the in-app preview.
    $log=[regex]::Replace($log,'(?i)(\bjoin code\s+)[0-9]{6}(?![0-9])','$1[invite hidden]')
    if($u.Settings -and $u.Settings.Password){$log=$log.Replace($u.Settings.Password,'[redacted password]')}
    if($Window.FindName('LogView').Text -cne $log){$Window.FindName('LogView').Text=$log;$Window.FindName('LogView').ScrollToEnd()}
    $state='SERVER STOPPED';$detail=if($installed){'Dedicated server executable present. Start to verify game readiness.'}else{'Install the Valheim dedicated server to begin.'};$color='StatusRed'
    if($u.WorkerKind -eq 'Install'){$state='INSTALLING / UPDATING';$detail='SteamCMD is running.';$color='StatusYellow'}
    elseif($u.Job){$state='BACKING UP';$detail='Verifying the offline save files.';$color='StatusYellow'}
    elseif($own -and $u.StopRequested){$state='SERVER STOPPING';$detail='Graceful shutdown requested; waiting for process exit.';$color='StatusYellow';if($u.StopAt -and ((Get-Date)-$u.StopAt).TotalSeconds -gt 60){$detail='Still running after shutdown request. Check the server console; no force kill.'}}
    elseif($own -and $u.Ready){$state='SERVER RUNNING';$detail='Game readiness message detected. Internet reachability and player occupancy are not verified.';$color='StatusGreen'}
    elseif($own){$state='SERVER STARTING';$detail='Waiting for the game readiness message.';$color='StatusYellow';if($u.StartAt -and ((Get-Date)-$u.StartAt).TotalSeconds -gt 120){$state='RUNNING / UNVERIFIED';$detail='Process exists, but readiness is not confirmed. Check the live log.'}}
    elseif($running -or $u.Uncertain){$state='UNVERIFIED SERVER PROCESS';$detail='Not safe to modify files or send a signal. Stop the server in its own console.';$color='StatusYellow'}
    elseif($other){$detail=('Wait for '+$other+' to finish its current operation. Other running servers can stay online.')}
    elseif($steamRunning){$detail='SteamCMD is running elsewhere. Wait before Valheim operations.'}
    $Window.FindName('ServerStatus').Text=$state;$Window.FindName('ServerStatus').SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$color)
    $Window.FindName('ServerDetail').Text=$detail
    $session='Uptime: —'
    if($own){
        $elapsed=[TimeSpan]::FromTicks([Math]::Max([long]0,([DateTime]::UtcNow).Ticks-[long]$u.Identity.Ticks))
        $session='Uptime: '+('{0:00}:{1:00}:{2:00}' -f [Math]::Floor($elapsed.TotalHours),$elapsed.Minutes,$elapsed.Seconds)
        try{$proc=Get-Process -Id $u.Identity.Pid -ErrorAction Stop;$session+=('  |  RAM: {0:N2} GiB' -f ($proc.WorkingSet64/1GB))}catch{}
    }
    $Window.FindName('SessionInfo').Text=$session
    $s=$u.Settings
    $mode=if($s.Crossplay){'Crossplay relay: use the join code on this PC and remotely; no port forwarding required. Local IP will not work.'}else{'Steam-only: use loopback on this PC, LAN address on the local network. Remote access needs port forwarding or a suitable tunnel.'}
    $Window.FindName('NetworkInfo').Text="UDP $($s.Port)–$($s.Port+1)  |  $mode"
    $available=$own -and !$u.StopRequested -and !$u.Uncertain
    $Window.FindName('InviteInfo').Text=if(!$s.Crossplay){'Steam connection: 127.0.0.1:'+$s.Port+' (this PC only)'}elseif($available -and $u.JoinCode){'Crossplay invite code detected. Copy privately.'}elseif($available){'Waiting for the native Crossplay join code...'}else{'Crossplay invite code available after server startup.'}
    $Window.FindName('CopyInvite').Visibility=if($s.Crossplay){'Visible'}else{'Collapsed'}
    $Window.FindName('CopyInvite').IsEnabled=($available -and $s.Crossplay -and [bool]$u.JoinCode)
    foreach($id in @('CopyLocal','CopyConnection')){
        $Window.FindName($id).Visibility=if($s.Crossplay){'Collapsed'}else{'Visible'}
        $Window.FindName($id).IsEnabled=($available -and $u.Ready -and !$s.Crossplay)
    }
    foreach($id in @('Install','Repair','Save','Import','Backup','ServerName','WorldName','Password','Port','Public','Crossplay')){$Window.FindName($id).IsEnabled=$offline}
    $Window.FindName('Start').IsEnabled=($offline -and $installed)
    $Window.FindName('Stop').IsEnabled=($own -and !$busy -and (!$u.StopRequested -or ($u.StopAt -and ((Get-Date)-$u.StopAt).TotalSeconds -gt 60)))
    $Window.FindName('ReturnGame').IsEnabled=$true
    $Window.FindName('OpenData').IsEnabled=($offline -and (Test-Path -LiteralPath $p.Data -PathType Container))
    $Window.FindName('OpenBackups').IsEnabled=(!$busy -and (Test-Path -LiteralPath $p.Backups -PathType Container))
}
function New-ValheimWorkspace($Owner,$Layout,$Settings,[string[]]$Protected=@()){
    Assert-ValheimLayout $Layout $Protected
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ValheimWorkspace.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){
        if($Owner.IsLoaded){$w.Owner=$Owner}
        $w.FontSize=$Owner.FontSize;$w.Icon=$Owner.Icon
        foreach($key in @('AppBg','CardBg','TextBrush','MutedBrush','AccentBrush','GoldBrush','ActiveNav','ButtonBg','HoverBg','BorderBrushSoft','StatusGreen','StatusYellow','StatusRed','StartBg','StopBg','ActionText','ScrollTrack','ScrollThumb')){
            $brush=$Owner.Resources[$key]
            if($brush -and ('CompanionThemeResources' -as [type])){[CompanionThemeResources]::SetBrush($w.Resources,$key,$brush.Color.ToString())}
        }
        if('CompanionThemeResources' -as [type]){[CompanionThemeResources]::CopyScrollStyle($Owner.Resources,$w.Resources)}
    }else{$w.WindowStartupLocation='CenterScreen'}
    $w.Width=[Math]::Min($w.Width,[Windows.SystemParameters]::WorkArea.Width);$w.Height=[Math]::Min($w.Height,[Windows.SystemParameters]::WorkArea.Height)
    if(Get-Command Get-GameLibraryArtwork -ErrorAction SilentlyContinue){$w.FindName('GameArt').Source=Get-GameLibraryArtwork 'valheim'}
    $w.Tag=@{Layout=$Layout;Protected=@($Protected);AppRoot=$PSScriptRoot;Settings=$Settings;Job=$null;JobAction='';Worker=$null;WorkerKind='';Identity=$null;Uncertain=$false;Ready=$false;JoinCode='';StopRequested=$false;StopAt=$null;StartAt=$null;LogPath='';Out='';Err='';LogViewKind=''}
    $w.FindName('StorageInfo').Text=$Layout.Root+"`r`nServer  •  ServerData  •  SteamCMD  •  Backups"
    Set-ValheimWindowSettings $w $Settings
    Initialize-DediDeckWindowPresentation $w
    $actions=@{
        Save={param($win)Assert-ValheimWorkspaceIdle $win;$win.Tag.Settings=Save-ValheimProfile $win.Tag.Layout (Read-ValheimWindowSettings $win);Set-ValheimNote $win 'Valheim settings saved.'}
        Start={param($win)Assert-ValheimWorkspaceIdle $win;$s=Read-ValheimWindowSettings $win;if(!(Test-Path -LiteralPath $win.Tag.Layout.Exe -PathType Leaf)){throw 'Install the server first.'};if(@(Get-ValheimPortConflict $s.Port).Count){throw 'The selected UDP port pair is already in use.'};$win.Tag.Settings=Save-ValheimProfile $win.Tag.Layout $s;Start-ValheimBackupJob $win 'Start'}
        Install={param($win)Assert-ValheimWorkspaceIdle $win;if(Confirm-Valheim $win 'Install or update the official Valheim dedicated server in its isolated folder? Existing world data will be backed up first.'){Start-ValheimBackupJob $win 'Install'}}
        Repair={param($win)Assert-ValheimWorkspaceIdle $win;if(Confirm-Valheim $win 'Verify / repair the official Valheim dedicated server files? Saves will be backed up first.'){Start-ValheimBackupJob $win 'Repair'}}
        Stop={param($win)Request-ValheimStop $win}
        Backup={param($win)Start-ValheimBackupJob $win 'Backup'}
        Import={param($win)
            Assert-ValheimWorkspaceIdle $win
            $pick=New-Object Microsoft.Win32.OpenFileDialog;$pick.Filter='Valheim world metadata (*.fwl)|*.fwl';$pick.CheckFileExists=$true
            if($pick.ShowDialog($win)){
                if(Confirm-Valheim $win 'Copy the selected .fwl and matching .db into the dedicated Valheim world folder? The source stays unchanged. Existing world names will not be overwritten.'){
                    $name=Import-ValheimWorldPair $win.Tag.Layout $pick.FileName
                    Update-ValheimWorldList $win;$win.FindName('WorldName').Text=$name
                    Set-ValheimNote $win ('Imported verified world pair: '+$name+'. Save settings or start to select this world.')
                }
            }
        }
        OpenData={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Data);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Data+'"')}
        OpenBackups={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Backups);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Backups+'"')}
        CopyInvite={param($win)
            $u=$win.Tag
            if(!$u.Settings.Crossplay -or $u.StopRequested -or !(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){throw 'No active verified Crossplay server.'}
            $freshCode=Get-ValheimJoinCode (Read-ValheimLogTail $u.LogPath)
            if($freshCode){$u.JoinCode=$freshCode}
            if($u.JoinCode -notmatch '^[0-9]{6}$'){throw 'Waiting for a valid native join code.'}
            [Windows.Clipboard]::SetText($u.JoinCode)
            Set-ValheimNote $win 'Join code copied. Share privately with your crew; send the password separately.'
        }
        CopyLocal={param($win)
            $u=$win.Tag
            if($u.Settings.Crossplay -or !$u.Ready -or $u.StopRequested -or !(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){throw 'No verified ready Steam-only server.'}
            [Windows.Clipboard]::SetText(('127.0.0.1:'+$u.Settings.Port))
            Set-ValheimNote $win 'Copied local loopback address for this PC only. It will not work on another computer.'
        }
        CopyConnection={param($win)
            $u=$win.Tag;$s=$u.Settings
            if($s.Crossplay -or !$u.Ready -or $u.StopRequested -or !(Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)){throw 'No verified ready Steam-only server.'}
            $ips=@([Net.Dns]::GetHostAddresses([Net.Dns]::GetHostName())|Where-Object {$_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork -and ![Net.IPAddress]::IsLoopback($_)}|ForEach-Object {$_.IPAddressToString+':'+$s.Port}|Select-Object -Unique)
            if(!$ips.Count){throw 'No LAN IPv4 address detected. Check your network settings.'}
            [Windows.Clipboard]::SetText(($ips -join "`r`n"))
            Set-ValheimNote $win 'LAN address candidates copied (not verified reachable); share the password separately.'
        }
        ReturnGame={param($win)Focus-DediDeckFleetDashboard $win}
    }
    foreach($id in $actions.Keys){
        $b=$w.FindName($id);$b.Tag=$actions[$id]
        $b.Add_Click({param($sender,$e)$win=[Windows.Window]::GetWindow($sender);if(!$win -or !$sender.IsEnabled){return};try{& $sender.Tag $win}catch{Set-ValheimNote $win $_.Exception.Message};try{if($win.IsVisible){Update-ValheimWorkspace $win}}catch{Set-ValheimNote $win ('Monitor: '+$_.Exception.Message)}})
    }
    $w.Add_Closing({param($sender,$e)$u=$sender.Tag
        if($u.Job -or $u.Worker -or ($u.Identity -and (Test-ValheimProcessIdentity $u.Identity $u.Layout.Exe)) -or ($u.Uncertain -and @(Get-ValheimProcesses).Count)){
            $e.Cancel=$true;Set-ValheimNote $sender 'Finish the active operation and stop the Valheim server safely before closing this window. Back to dashboard is available.'
        }
    })
    return $w
}
function Show-ValheimWorkspace {
    if(Focus-DediDeckExistingFleetWindow 'valheim'){return}
    if(@(Get-ValheimProcesses).Count){throw 'A Valheim process is running outside this DediDeck workspace. Stop it in its own console before opening a managed workspace.'}
    # Opening is read-only; do not stop ICARUS or alter its recovery state.
    $layout=Get-ValheimLayout
    $protected=@(Get-ValheimProtectedPaths)
    Assert-ValheimLayout $layout $protected
    foreach($path in $protected){[void](Assert-ValheimOrdinaryPath $path)}
    $settings=Read-ValheimProfile $layout
    $window=New-ValheimWorkspace $script:modernWindow $layout $settings $protected
    Open-DediDeckFleetWindow 'valheim' $window
}
