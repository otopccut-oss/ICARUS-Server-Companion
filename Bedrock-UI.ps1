# Dedicated Minecraft Bedrock workspace; one managed native server per fleet.
. (Join-Path $PSScriptRoot 'Bedrock-Core.ps1')
function Set-BedrockNote($Window,[string]$Message){$Window.FindName('ActionNote').Text=$Message}
function Confirm-Bedrock($Window,[string]$Message){
    if(Get-Command Show-NativeDialog -ErrorAction SilentlyContinue){try{return (Show-NativeDialog $Message $true 'Minecraft Bedrock' 'Continue' 'Cancel' -Owner $Window)}catch{}}
    return ([Windows.MessageBox]::Show($Window,$Message,'DediDeck | Minecraft Bedrock','YesNo','Warning','No') -eq 'Yes')
}
function Get-BedrockProtectedPaths {
    @(@($script:install,$script:data,$script:steam,$homeDir,$PSScriptRoot)|Where-Object {$_})
}
function Assert-BedrockWorkspaceIdle($Window){
    $u=$Window.Tag
    if($u.Job -or $u.Identity -or $u.Uncertain){throw 'Wait for the active Bedrock operation or stop the managed server first.'}
    Assert-BedrockLayout $u.Layout $u.Protected;Assert-BedrockOffline $u.Layout
    Assert-DediDeckFleetTransition 'minecraft-bedrock'
}
function Read-BedrockWindowSettings($Window){
    ConvertTo-BedrockSettings ([pscustomobject]@{
        Name=$Window.FindName('ServerName').Text;World=$Window.FindName('WorldName').Text
        Port=$Window.FindName('Port').Text;PortV6=$Window.FindName('PortV6').Text;Players=$Window.FindName('Players').Text;ViewDistance=$Window.FindName('ViewDistance').Text
        GameMode=[string]$Window.FindName('GameMode').SelectedItem;Difficulty=[string]$Window.FindName('Difficulty').SelectedItem
        LAN=($Window.FindName('LANVisibility').IsChecked -eq $true);AllowList=($Window.FindName('AllowList').IsChecked -eq $true)
        Gamertags=@($Window.FindName('Gamertags').Text -split '\r?\n')
    })
}
function Update-BedrockWorldList($Window){
    $u=$Window.Tag;$combo=$Window.FindName('WorldName');$old=$combo.Text;$combo.Items.Clear()
    if($u.Installed){
        $worlds=Join-Path $u.Installed.Directory 'worlds';[void](Assert-ValheimOrdinaryPath $worlds)
        if(Test-Path -LiteralPath $worlds -PathType Container){
            foreach($entry in Get-ChildItem -LiteralPath $worlds -Directory -ErrorAction Stop){
                if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
                if((Test-Path -LiteralPath (Join-Path $entry.FullName 'level.dat') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $entry.FullName 'db') -PathType Container)){
                    try{$check=New-BedrockSettings;$check.World=$entry.Name;[void](ConvertTo-BedrockSettings $check);[void]$combo.Items.Add($entry.Name)}catch{}
                }
            }
        }
    }
    $combo.Text=$old
}
function Set-BedrockWindowSettings($Window,$s){
    foreach($pair in @(@('ServerName','Name'),@('WorldName','World'),@('Port','Port'),@('PortV6','PortV6'),@('Players','Players'),@('ViewDistance','ViewDistance'))){$Window.FindName($pair[0]).Text=[string]$s.($pair[1])}
    $Window.FindName('GameMode').SelectedItem=$s.GameMode;$Window.FindName('Difficulty').SelectedItem=$s.Difficulty
    $Window.FindName('LANVisibility').IsChecked=$s.LAN;$Window.FindName('AllowList').IsChecked=$s.AllowList
    $Window.FindName('Gamertags').Text=$s.Gamertags -join "`r`n"
}
function Update-BedrockInstallInfo($Window){
    $u=$Window.Tag
    try{$u.Installed=Read-BedrockInstalled $u.Layout;$u.InstallError=''}catch{$u.Installed=$null;$u.InstallError=$_.Exception.Message}
    $Window.FindName('InstalledInfo').Text=if($u.Installed){'Installed record: '+$u.Installed.Version+' | '+$u.Installed.Source+' | Local binary hashes checked at start.'}elseif($u.InstallError){'Installation record error: '+$u.InstallError}else{'No server installed. Download the current stable Bedrock Windows server.'}
}
function Start-BedrockJob($Window,[string]$Action,[string]$Source=''){
    Assert-BedrockWorkspaceIdle $Window
    $u=$Window.Tag;$settings=if($Action -in @('Start','Save','Import')){Read-BedrockWindowSettings $Window}else{$u.Settings}
    $accepted=$Window.FindName('TermsAccepted').IsChecked -eq $true
    if($Action -in @('Install','Repair','ImportZip','Start') -and !$accepted){throw 'Read and accept the Minecraft EULA and review privacy information first.'}
    if($Action -eq 'Start'){
        if(!$u.Installed){throw 'Install the Bedrock server first.'}
        Assert-DediDeckFleetLaunchPorts 'minecraft-bedrock' @(Get-BedrockReservedPorts $settings) @('TCP','UDP')
        try{$free=(Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).FreePhysicalMemory/1MB}catch{$free=$null}
        if($null -ne $free -and $free -lt 2){if(!(Confirm-Bedrock $Window ('Only '+('{0:N1}' -f $free)+' GiB physical RAM available. Hosting alongside games or streaming may cause performance problems. Continue?'))){return}}
    }
    $payload=ConvertTo-Json -InputObject @{Action=$Action;Base=$u.Layout.LocalAppData;Protected=@($u.Protected);Settings=$settings;Accepted=$accepted;Source=$Source} -Depth 6 -Compress
    $u.OperationError='';$u.JobAction=$Action
    $u.Job=Start-Job -ArgumentList $u.AppRoot,$payload -ScriptBlock {
        param($root,$json)
        $ErrorActionPreference='Stop'
        foreach($file in @('Core.ps1','GameCatalog-Core.ps1','Fleet-Core.ps1','Valheim-Core.ps1','Minecraft-Core.ps1','Bedrock-Core.ps1')){. (Join-Path $root $file)}
        $d=ConvertFrom-Json $json;$p=Get-BedrockLayout $d.Base
        Assert-BedrockLayout $p @($d.Protected);Assert-BedrockOffline $p
        $result=[ordered]@{Action=[string]$d.Action;Backup='';Version='';Directory='';Exe='';World='';Message=''}
        switch($d.Action){
            'CheckRelease'{$r=Get-BedrockRelease;$result.Version=$r.Version;$result.Message='Current official stable Windows release found.'}
            {$_ -in @('Install','Repair','ImportZip')} {
                $old=Read-BedrockInstalled $p
                if($d.Action -eq 'Install'){$r=Get-BedrockRelease}
                elseif($d.Action -eq 'Repair'){
                    if(!$old){throw 'No installed version to repair.'}
                    $r=ConvertTo-BedrockRelease ('https://www.minecraft.net/bedrockdedicatedserver/bin-win/bedrock-server-'+$old.Version+'.zip')
                }else{
                    $match=[regex]::Match([IO.Path]::GetFileName([string]$d.Source),'^bedrock-server-(\d{1,4}(?:\.\d{1,4}){3})\.zip$')
                    if(!$match.Success -or !(Test-BedrockVersion $match.Groups[1].Value)){throw 'Choose a supported official stable Windows ZIP.'}
                    $r=[pscustomobject]@{Version=$match.Groups[1].Value}
                }
                $result.Backup=New-BedrockBackup $p
                Set-BedrockTerms $p ([bool]$d.Accepted)
                $m=Install-BedrockRelease $p $r ([string]$d.Source)
                $result.Version=$m.Version;$result.Message='Installed release staged and activated. Previous release retained. Local archive and binary hashes recorded.'
            }
            'Start'{
                $s=ConvertTo-BedrockSettings $d.Settings;$m=Read-BedrockInstalled $p -Verify
                if(!$m){throw 'Install the server first.'}
                $result.Backup=New-BedrockBackup $p
                Set-BedrockTerms $p ([bool]$d.Accepted)
                Write-BedrockConfiguration $p $m $s
                $s=Save-BedrockProfile $p $s
                $result.Exe=$m.Exe;$result.Directory=$m.Directory;$result.Version=$m.Version;$result.Message='Verified binaries and prepared offline backup.'
            }
            'Save'{$s=Save-BedrockProfile $p $d.Settings;$result.Message='Settings saved. Applied on next launch.'}
            'Backup'{$result.Backup=New-BedrockBackup $p;$result.Message=if($result.Backup){'Verified offline world and settings backup complete.'}else{'Nothing to back up yet.'}}
            'Import'{$s=ConvertTo-BedrockSettings $d.Settings;$result.World=Import-BedrockWorld $p ([string]$d.Source) $s.World;$result.Message='Local Bedrock world copied and verified; original untouched.'}
            default{throw 'Unknown Bedrock action.'}
        }
        [pscustomobject]$result
    }
    Set-BedrockNote $Window ('Working: '+$Action+'. Wait for the protected operation to finish.')
}
function Start-BedrockManagedProcess($Window,$Result){
    Assert-BedrockWorkspaceIdle $Window
    $u=$Window.Tag;$m=Read-BedrockInstalled $u.Layout -Verify
    if(!$m -or $m.Directory -cne [string]$Result.Directory -or $m.Exe -cne [string]$Result.Exe){throw 'Active installation changed during launch preparation.'}
    if(!(Test-BedrockTerms $u.Layout)){throw 'Terms acceptance not recorded.'}
    $u.Settings=Read-BedrockProfile $u.Layout
    Assert-DediDeckFleetLaunchPorts 'minecraft-bedrock' @(Get-BedrockReservedPorts $u.Settings) @('TCP','UDP')
    [void][IO.Directory]::CreateDirectory($u.Layout.Logs)
    $u.LogPath=Join-Path $u.Layout.Logs ('session_'+[guid]::NewGuid().ToString('N')+'.log')
    $u.StartAt=Get-Date;$u.Ready=$false;$u.StopRequested=$false;$u.LastExit=$null;$u.OperationError=''
    $u.Identity=[DediDeckBedrockProcess]::Launch([string]$m.Exe,[string]$m.Directory,[string]$u.LogPath)
    Set-BedrockNote $Window 'Bedrock launched. Waiting for the native Server started message.'
}
function Complete-BedrockJob($Window){
    $u=$Window.Tag
    if(!$u.Job -or $u.Job.State -notin @('Completed','Failed','Stopped')){return}
    $job=$u.Job;$action=$u.JobAction;$u.Job=$null;$u.JobAction=''
    try{
        $results=@(Receive-Job $job -ErrorAction Stop)
        if($job.State -ne 'Completed' -or $results.Count -ne 1 -or $results[0].Action -cne $action){throw 'Operation did not return a confirmed result.'}
        $r=$results[0]
        if($action -in @('Install','Repair','ImportZip')){Update-BedrockInstallInfo $Window;Update-BedrockWorldList $Window;$Window.FindName('LatestInfo').Text='Installed: '+$r.Version;$Window.FindName('TermsAccepted').IsChecked=Test-BedrockTerms $u.Layout}
        if($action -eq 'CheckRelease'){$Window.FindName('LatestInfo').Text='Official stable Windows release: '+$r.Version}
        if($action -eq 'Save'){$u.Settings=Read-BedrockProfile $u.Layout}
        if($action -eq 'Import'){Update-BedrockWorldList $Window}
        $message=[string]$r.Message;if($r.Backup){$message+=' Backup: '+[IO.Path]::GetFileName([string]$r.Backup)}
        Set-BedrockNote $Window $message
        if($action -eq 'Start'){Start-BedrockManagedProcess $Window $r}
    }catch{$u.OperationError=$_.Exception.Message;Set-BedrockNote $Window ('Operation paused: '+$u.OperationError)}
    finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
}
function Update-BedrockWorkspace($Window){
    $u=$Window.Tag
    Complete-BedrockJob $Window
    $session=$u.Identity
    if($session -and $session.HasExited){
        $session.Finish();$u.LastLog=$session.Snapshot;$u.LastExit=$session.ExitCode
        $stopped=$u.StopRequested;$session.Dispose();$u.Identity=$null;$u.Ready=$false;$u.StopRequested=$false
        if($stopped -and $u.LastExit -eq 0){Set-BedrockNote $Window 'Server exited after safe stop. A verified offline backup will now be attempted.';try{Start-BedrockJob $Window 'Backup'}catch{Set-BedrockNote $Window ('Server exited; backup unavailable: '+$_.Exception.Message)}}
        else{Set-BedrockNote $Window ('Bedrock exited (code '+$u.LastExit+'). Inspect the console before restarting.')}
        $session=$null
    }
    $busy=!!$u.Job;$running=!!$session
    $other=Get-DediDeckFleetTransition 'minecraft-bedrock'
    $idle=!$busy -and !$running -and !$u.Uncertain -and !$other
    $state='SERVER STOPPED';$detail='Install and configure your Bedrock Edition server.';$color='StatusRed';$summary='Uptime: —  |  Server RAM: —'
    if($busy){$state='WORKING / '+$u.JobAction.ToUpperInvariant();$detail='A protected operation is running. Wait for completion.';$color='StatusYellow'}
    elseif($running){
        $u.Ready=$session.Ready
        if($u.StopRequested){$state='SERVER SHUTTING DOWN';$detail='Native stop requested. Wait for saves and actual process exit.';$color='StatusYellow'}
        elseif($u.Ready){$state='SERVER RUNNING';$detail='Vanilla startup complete. Verify by joining from Minecraft Bedrock Edition.';$color='StatusGreen'}
        else{$state='SERVER STARTING';$detail='Waiting for native Server started message. First launch can take several minutes.';$color='StatusYellow'}
        $elapsed=(Get-Date)-$session.StartedAt
        try{$summary=('Uptime: {0:hh\:mm\:ss}  |  Server RAM: {1:N2} GiB' -f $elapsed,($session.WorkingSetBytes/1GB))}catch{}
        if($session.LoggingFailed){$detail+=' Console logging encountered an error; inspect native logs.'}
        $u.LastLog=$session.Snapshot
    }elseif($other){$detail='Wait for '+$other+' to finish its active operation.'}
    elseif($u.Installed){$detail='Server files recorded. Start performs native binary, port and world safety checks.'}
    $Window.FindName('ServerStatus').Text=$state;$Window.FindName('ServerStatus').SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$color)
    $Window.FindName('ServerDetail').Text=$detail;$Window.FindName('SessionInfo').Text=$summary
    if($Window.FindName('LiveLog').Text -cne $u.LastLog -and $u.LastLog){$Window.FindName('LiveLog').Text=$u.LastLog;$Window.FindName('LiveLog').ScrollToEnd()}
    foreach($id in @('Install','CheckRelease','Save','ImportZip','Backup','ServerName','WorldName','ViewDistance','Port','PortV6','Players','GameMode','Difficulty','TermsAccepted','LANVisibility','AllowList','Gamertags','EnableLoopback')){$Window.FindName($id).IsEnabled=$idle}
    foreach($id in @('Start','Repair','Import')){$Window.FindName($id).IsEnabled=$idle -and !!$u.Installed}
    $Window.FindName('Stop').IsEnabled=$running -and !$u.StopRequested
    $join=$running -and $u.Ready -and !$u.StopRequested
    foreach($id in @('CopyLocal','CopyLAN','CopyPort')){$Window.FindName($id).IsEnabled=$join}
    $Window.FindName('JoinInfo').Text=if($join){'Minecraft Bedrock > Play > Servers > Add Server. Address: 127.0.0.1 | Port: '+$u.Settings.Port+'. Same-PC Windows client may need the optional loopback exemption.'}else{'Start the server to copy its address and port.'}
    $Window.FindName('OpenData').IsEnabled=!!$u.Installed -and (Test-Path -LiteralPath $u.Installed.Directory -PathType Container)
    $Window.FindName('OpenBackups').IsEnabled=Test-Path -LiteralPath $u.Layout.Backups -PathType Container
}
function New-BedrockWorkspace($Owner,$Layout,$Settings,[string[]]$Protected=@()){
    Assert-BedrockLayout $Layout $Protected
    if(!('DediDeckBedrockProcess' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'BedrockProcess.cs')}
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'BedrockWorkspace.xaml'))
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
    $w.FindName('GameArt').Source=Get-GameLibraryArtwork 'minecraft-bedrock'
    foreach($mode in @('survival','creative','adventure')){[void]$w.FindName('GameMode').Items.Add($mode)}
    foreach($level in @('peaceful','easy','normal','hard')){[void]$w.FindName('Difficulty').Items.Add($level)}
    Set-BedrockWindowSettings $w $Settings
    $w.FindName('TermsAccepted').IsChecked=Test-BedrockTerms $Layout
    $w.FindName('StorageInfo').Text=$Layout.Root+"`r`nWorlds, settings and backups stay independent of other games."
    Update-BedrockInstallInfo $w;Update-BedrockWorldList $w
    Initialize-DediDeckWindowPresentation $w
    $actions=@{
        OpenEula={param($win)Start-Process 'https://www.minecraft.net/en-us/eula'}
        OpenPrivacy={param($win)Start-Process 'https://privacy.microsoft.com/en-us/privacystatement'}
        OpenDownload={param($win)Start-Process 'https://www.minecraft.net/en-us/download/server/bedrock'}
        OpenNetworkHelp={param($win)Start-Process 'https://learn.microsoft.com/en-us/minecraft/creator/documents/bedrockdedicatedserver?view=minecraft-bedrock-stable'}
        CheckRelease={param($win)Start-BedrockJob $win 'CheckRelease'}
        Install={param($win)if(Confirm-Bedrock $win 'Download the current stable official Windows Bedrock server? Existing worlds and settings are backed up; the previous installation remains. New versions may upgrade worlds.'){Start-BedrockJob $win 'Install'}}
        Repair={param($win)if(Confirm-Bedrock $win 'Download the installed version again, if still available? Existing worlds and settings are backed up first.'){Start-BedrockJob $win 'Repair'}}
        ImportZip={param($win)
            Assert-BedrockWorkspaceIdle $win
            $pick=New-Object Microsoft.Win32.OpenFileDialog;$pick.Filter='Official Bedrock Windows ZIP|bedrock-server-*.zip';$pick.CheckFileExists=$true
            if($pick.ShowDialog($win) -and (Confirm-Bedrock $win 'Confirm you downloaded this stable Windows ZIP directly from Minecraft.net. DediDeck records local hashes; it cannot verify a vendor checksum for this file. Existing worlds are backed up first.')){Start-BedrockJob $win 'ImportZip' $pick.FileName}
        }
        EnableLoopback={param($win)
            Assert-BedrockWorkspaceIdle $win
            if(Confirm-Bedrock $win 'Allow the stable Minecraft for Windows app to access localhost? This adds a Windows loopback exemption for that app only. Administrator approval is required. You can skip this if you connect from another device.'){
                $p=Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\CheckNetIsolation.exe') -Verb RunAs -ArgumentList 'LoopbackExempt -a -p=S-1-15-2-1958404141-86561845-1752920682-3514627264-368642714-62675701-733520436' -Wait -PassThru
                if($p.ExitCode -ne 0){throw 'Windows did not confirm the exemption. See official connection help.'}
                Set-BedrockNote $win 'Windows accepted the exemption request. Start the server and test actual same-PC connectivity.'
            }
        }
        Save={param($win)Start-BedrockJob $win 'Save'}
        Start={param($win)Start-BedrockJob $win 'Start'}
        Stop={param($win)
            $u=$win.Tag;if(!$u.Identity -or $u.Identity.HasExited){throw 'No live DediDeck-managed Bedrock server.'}
            if(Confirm-Bedrock $win 'Players may still be online. Send Bedrock the native stop command and wait for saving and exit?'){
                $u.Identity.RequestStop();$u.StopRequested=$true;Set-BedrockNote $win 'Safe stop sent; waiting for native process exit. No forced termination.'
            }
        }
        Backup={param($win)Start-BedrockJob $win 'Backup'}
        Import={param($win)
            Assert-BedrockWorkspaceIdle $win
            $s=Read-BedrockWindowSettings $win
            $pick=New-Object Windows.Forms.FolderBrowserDialog;$pick.Description='Select the Bedrock world folder containing level.dat and db. Close the game first.'
            try{if($pick.ShowDialog() -eq 'OK'){if(Confirm-Bedrock $win ('Copy the selected closed world into '+$s.World+'? No files are moved or overwritten.')){Start-BedrockJob $win 'Import' $pick.SelectedPath}}}finally{$pick.Dispose()}
        }
        CopyLocal={param($win)[Windows.Clipboard]::SetText('127.0.0.1');Set-BedrockNote $win ('Address copied. Enter port '+$win.Tag.Settings.Port+' separately.')}
        CopyLAN={param($win)
            $ips=@(Get-NetIPConfiguration -ErrorAction Stop|Where-Object {$_.IPv4DefaultGateway -and $_.IPv4Address}|ForEach-Object {$_.IPv4Address.IPAddress}|Where-Object {$_ -and $_ -notmatch '^(127\.|169\.254\.)'}|Select-Object -Unique)
            if($ips.Count -ne 1){throw 'No single unambiguous LAN IPv4 found. Check Windows ipconfig and use the correct adapter address.'}
            [Windows.Clipboard]::SetText([string]$ips[0]);Set-BedrockNote $win 'LAN address copied. This does not confirm remote access.'
        }
        CopyPort={param($win)[Windows.Clipboard]::SetText([string]$win.Tag.Settings.Port);Set-BedrockNote $win 'IPv4 port copied.'}
        OpenData={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Installed.Directory);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Installed.Directory+'"')}
        OpenBackups={param($win)[void](Assert-ValheimOrdinaryPath $win.Tag.Layout.Backups);Start-Process explorer.exe -ArgumentList ('"'+$win.Tag.Layout.Backups+'"')}
        ReturnGame={param($win)Focus-DediDeckFleetDashboard $win}
    }
    foreach($id in $actions.Keys){
        $button=$w.FindName($id);$button.Tag=$actions[$id]
        $button.Add_Click({param($sender,$e)$win=[Windows.Window]::GetWindow($sender);if(!$win -or !$sender.IsEnabled){return};try{& $sender.Tag $win}catch{Set-BedrockNote $win ('Operation paused: '+$_.Exception.Message)};try{Update-BedrockWorkspace $win}catch{Set-BedrockNote $win ('Monitor: '+$_.Exception.Message)}})
    }
    $w.Add_Closing({param($sender,$e)if(Test-DediDeckFleetWorkspaceActive $sender.Tag){$e.Cancel=$true;Set-BedrockNote $sender 'Wait for the active operation and stop Bedrock before closing this window. Back to dashboard remains available.'}})
    return $w
}
function Show-BedrockWorkspace {
    if(Focus-DediDeckExistingFleetWindow 'minecraft-bedrock'){return}
    $layout=Get-BedrockLayout;$protected=@(Get-BedrockProtectedPaths)
    Assert-BedrockLayout $layout $protected;Assert-BedrockOffline $layout
    $settings=Read-BedrockProfile $layout
    $window=New-BedrockWorkspace $script:modernWindow $layout $settings $protected
    Open-DediDeckFleetWindow 'minecraft-bedrock' $window
}
