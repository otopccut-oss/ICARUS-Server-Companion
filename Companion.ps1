param([switch]$Classic)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Startup-Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Fleet-Core.ps1')
# Only the current supported adapter may enter this legacy ICARUS engine.
$script:dedideckActiveGame=Get-DediDeckManageableContext -Id 'icarus' -LocalAppData $env:LOCALAPPDATA
$script:startupMilestones=$null
[Windows.Forms.Application]::EnableVisualStyles()
$mutex=New-Object Threading.Mutex($false,'Local\IcarusServerCompanionBeta')
if(!$mutex.WaitOne(0)){[void][Windows.Forms.MessageBox]::Show('Companion is already open (possibly an older version). Close it from its window or system tray, then launch v0.9.5.0 again.');$mutex.Dispose();exit}
$homeDir=$script:dedideckActiveGame.StorageRoot
New-Item -ItemType Directory -Force -Path $homeDir | Out-Null
$profileFile=$script:dedideckActiveGame.ProfilePath
$defaults=@{Install=$script:dedideckActiveGame.DefaultInstall;Data=$script:dedideckActiveGame.DefaultData;Steam=$script:dedideckActiveGame.DefaultSteam}
if(Test-Path 'C:\IcarusServer\IcarusServer.exe'){$defaults.Install='C:\IcarusServer';if(Test-Path 'C:\IcarusServerData\Saved\Config\WindowsServer\ServerSettings.ini'){$defaults.Data='C:\IcarusServerData'}else{$defaults.Data='C:\IcarusServer\Icarus'}}
if(Test-Path 'C:\SteamCMD\steamcmd.exe'){$defaults.Steam='C:\SteamCMD'}
if(!(Test-Path -LiteralPath (Join-Path $defaults.Install 'IcarusServer.exe'))){try{$steamRoot=(Get-ItemProperty -LiteralPath 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction Stop).SteamPath;if($steamRoot){$candidate=Join-Path $steamRoot 'steamapps\common\Icarus Dedicated Server';if(Test-Path -LiteralPath (Join-Path $candidate 'IcarusServer.exe')){$defaults.Install=$candidate;$defaults.Data=Join-Path $candidate 'Icarus'}}}catch{}}
if(Test-Path -LiteralPath $profileFile){try{$p=Get-Content -LiteralPath $profileFile -Raw|ConvertFrom-Json;foreach($k in @('Install','Data','Steam')){if($p.$k){$defaults[$k]=[string]$p.$k}}}catch{}}
$script:worker=$null;$script:lastInstallResult='';$script:startingUntil=[datetime]::MinValue;$script:stopPending=$false;$script:stopWarned=$false;$script:stopSince=[datetime]::MinValue;$script:lastCpu=@{};$script:lastTime=[datetime]::MinValue;$script:profileReady=$false;$script:savedPorts=@(17777,27015)
$bg=[Drawing.Color]::FromArgb(12,20,29);$panel=[Drawing.Color]::FromArgb(23,36,48);$ink=[Drawing.Color]::FromArgb(230,238,245);$gold=[Drawing.Color]::FromArgb(225,180,100);$muted=[Drawing.Color]::FromArgb(167,183,199);$green=[Drawing.Color]::FromArgb(85,210,157)
function Msg([string]$s){
    if($script:modernWindow -and $script:modernWindow.IsVisible){
        try{[void](Show-NativeDialog $s);return}catch{}
        [void][System.Windows.MessageBox]::Show($script:modernWindow,$s,'DediDeck Server Companion')
    }else{[void][Windows.Forms.MessageBox]::Show($s,'DediDeck Server Companion')}
}
function Ask([string]$s){
    if($script:modernWindow -and $script:modernWindow.IsVisible){
        try{return (Show-NativeDialog $s $true)}catch{}
        return ([System.Windows.MessageBox]::Show($script:modernWindow,$s,'DediDeck Server Companion','YesNo','Warning','No') -eq 'Yes')
    }else{return ([Windows.Forms.MessageBox]::Show($s,'DediDeck Server Companion','YesNo','Warning','Button2') -eq 'Yes')}
}
function Log([string]$s){$activity.AppendText(('[{0:HH:mm:ss}] {1}' -f (Get-Date),$s)+[Environment]::NewLine);if($activity.TextLength -gt 20000){$activity.Text=$activity.Text.Substring($activity.TextLength-15000)}}
function Label($p,$s,$x,$y,$w,$h,$size=10,$color=$ink){$c=New-Object Windows.Forms.Label;$c.Text=$s;$c.SetBounds($x,$y,$w,$h);$c.Font=New-Object Drawing.Font('Segoe UI',$size);$c.ForeColor=$color;$p.Controls.Add($c);return $c}
function Field($p,$s,$x,$y,$w,$secret=$false){$c=New-Object Windows.Forms.TextBox;$c.Text=$s;$c.SetBounds($x,$y,$w,27);$c.BackColor=$panel;$c.ForeColor=$ink;$c.BorderStyle='FixedSingle';$c.UseSystemPasswordChar=$secret;$p.Controls.Add($c);return $c}
# Classic fallback uses the same action help descriptions when available.
if($Classic){
    try{
        $script:classicHelp=(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'BeginnerHelp.json') -Raw -Encoding UTF8 | ConvertFrom-Json).buttons
        $script:classicTip=New-Object Windows.Forms.ToolTip
        $script:classicTip.ShowAlways=$true;$script:classicTip.InitialDelay=450;$script:classicTip.AutoPopDelay=18000
    }catch{}
}
function Set-ClassicActionTip($Parent,$Control){
    if(!$script:classicTip -or !$script:classicHelp){return}
    try{
        $page=$Parent.Text
        foreach($key in @(('{0}|{1}|{2}' -f $page,$Control.Text,$Control.Top),('{0}|{1}' -f $page,$Control.Text),$Control.Text)){
            $entry=$script:classicHelp.PSObject.Properties[$key]
            if($entry -and $entry.Value){$script:classicTip.SetToolTip($Control,[string]$entry.Value);break}
        }
    }catch{}
}
function Button($p,$s,$x,$y,$w,[scriptblock]$action){$c=New-Object Windows.Forms.Button;$c.Text=$s;$c.SetBounds($x,$y,$w,38);$c.FlatStyle='Flat';$c.FlatAppearance.BorderSize=1;$c.FlatAppearance.BorderColor=[Drawing.Color]::FromArgb(66,86,101);$c.BackColor=[Drawing.Color]::FromArgb(29,49,65);$c.ForeColor=$ink;$c.Tag=$action;$c.Add_Click({param($sender,$e)try{$script:autoActionBusy=$true;& $sender.Tag}catch{Msg $_.Exception.Message}finally{$script:autoActionBusy=$false}});$p.Controls.Add($c);if($Classic){Set-ClassicActionTip $p $c};return $c}
function Check($p,$s,$x,$y,$w,$value){$c=New-Object Windows.Forms.CheckBox;$c.Text=$s;$c.SetBounds($x,$y,$w,28);$c.Checked=$value;$c.ForeColor=$ink;$p.Controls.Add($c);if($Classic){Set-ClassicActionTip $p $c};return $c}
function Tab($s){$p=New-Object Windows.Forms.TabPage;$p.Text=$s;$p.BackColor=$bg;$p.ForeColor=$ink;$p.AutoScroll=$true;$p.AutoScrollMinSize=New-Object Drawing.Size(842,446);$tabs.TabPages.Add($p);return $p}
function Browse($field){$d=New-Object Windows.Forms.FolderBrowserDialog;try{if(Test-Path -LiteralPath $field.Text){$d.SelectedPath=$field.Text};if($d.ShowDialog() -eq 'OK'){$field.Text=$d.SelectedPath}}finally{$d.Dispose()}}
function Open-Folder($path){New-Item -ItemType Directory -Force -Path $path|Out-Null;Start-Process explorer.exe -ArgumentList ('"'+$path+'"')}
function Assert-Idle{if($script:dedideckFleet -and $script:dedideckFleet.Count){Assert-DediDeckIcarusReservedPaths @($script:install,$script:data,$script:steam);foreach($folder in @($script:install,$script:data,$script:steam)){[void](Assert-ValheimOrdinaryPath $folder)}};if(Get-Command Assert-DediDeckFleetTransition -ErrorAction SilentlyContinue){Assert-DediDeckFleetTransition 'icarus'};if($script:adminJob){throw 'Steam build check is in progress. Wait for completion.'};if($script:autoBackupJob){throw 'Background offline backup is in progress. Wait for completion.'};Assert-Offline;if(!$script:recovering -and $script:launchInfo){Cancel-Recovery 'Offline operation requested'};if($script:worker -and !$script:worker.HasExited){throw 'Installation/update is running.'};if((Get-Date) -lt $script:startingUntil){throw 'Server startup is in progress.'}}
function Normalize([string]$p){if(!$p.Trim() -or $p -match '["\r\n*?\[\]]' -or $p -notmatch '^[A-Za-z]:\\'){throw 'Use an absolute local Windows drive path.'};$full=[IO.Path]::GetFullPath($p).TrimEnd('\');if($full.Length -le 3){throw 'Choose a folder, not the drive root.'};return $full}
function Apply-Paths {
    Assert-Idle
    $i=Normalize $installField.Text;$d=Normalize $dataField.Text;$s=Normalize $steamField.Text
    $client=Join-Path $env:LOCALAPPDATA 'Icarus'
    if($d -eq $client -or $d.StartsWith($client+'\',[StringComparison]::OrdinalIgnoreCase) -or $client.StartsWith($d+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Choose server data separate from the client saves.'}
    if($i -eq $d -or $i.StartsWith($d+'\',[StringComparison]::OrdinalIgnoreCase) -or $i -eq $s -or $d -eq $s -or $s.StartsWith($i+'\',[StringComparison]::OrdinalIgnoreCase) -or $i.StartsWith($s+'\',[StringComparison]::OrdinalIgnoreCase) -or $d.StartsWith($s+'\',[StringComparison]::OrdinalIgnoreCase) -or $s.StartsWith($d+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Choose separate SteamCMD, server and data folders.'}
    Assert-DediDeckIcarusReservedPaths @($i,$d,$s)
    Set-Paths $i $d $s
    @{Install=$i;Data=$d;Steam=$s;GamePort=$script:savedPorts[0];QueryPort=$script:savedPorts[1]}|ConvertTo-Json|Set-Content -LiteralPath $profileFile -Encoding UTF8
    Load-Config; Refresh-Worlds; Log 'Installation paths saved.'
}
function Set-Paths($i,$d,$s){$i=Normalize $i;$d=Normalize $d;$s=Normalize $s;$client=Join-Path $env:LOCALAPPDATA 'Icarus';foreach($folder in @($i,$d,$s)){if($folder -eq $client -or $folder.StartsWith($client+'\',[StringComparison]::OrdinalIgnoreCase) -or $client.StartsWith($folder+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Server folders must be separate from client data.'}};$script:install=$i;$script:data=$d;$script:steam=$s;$script:exe=Join-Path $i 'IcarusServer.exe';$script:config=Join-Path $d 'Saved\Config\WindowsServer\ServerSettings.ini';$script:worlds=Join-Path $d 'Saved\PlayerData\DedicatedServer\Prospects';$script:backups=Join-Path $d 'CompanionBackups';$script:profileReady=$true;$script:lastInstallResult='';if(Get-Command Reset-ModCentre -ErrorAction SilentlyContinue){Reset-ModCentre}}
function Load-Config {
    $cfg=Get-Settings $script:config
    $nameField.Text=if($cfg.SessionName){$cfg.SessionName}else{'My ICARUS Server'}
    $joinField.Text=[string]$cfg.JoinPassword;$adminField.Text=[string]$cfg.AdminPassword
    if(!(Test-Path -LiteralPath $script:config)){$joinField.Text=New-Password;$adminField.Text=New-Password}
    $playersField.Text=if($cfg.MaxPlayers){$cfg.MaxPlayers}else{'8'}
    $worldField.Text=[string]$cfg.LoadProspect
    $keepCheck.Checked=($cfg.ShutdownIfEmptyFor -eq '-1.000000' -or !$cfg.ContainsKey('ShutdownIfEmptyFor') -or $cfg.ShutdownIfEmptyFor -eq '-1')
    $resumeCheck.Checked=(!$cfg.ContainsKey('ResumeProspect') -or $cfg.ResumeProspect -eq 'True')
    $gamePort.Text='17777';$queryPort.Text='27015'
    if(Test-Path -LiteralPath $profileFile){try{$p=Get-Content -LiteralPath $profileFile -Raw|ConvertFrom-Json;if($p.GamePort){$gamePort.Text=[string]$p.GamePort};if($p.QueryPort){$queryPort.Text=[string]$p.QueryPort}}catch{}}
    try{$script:savedPorts=@(Ports)}catch{$script:savedPorts=@(17777,27015);$gamePort.Text='17777';$queryPort.Text='27015'}
}
function Ports { $a=0;$b=0;if(![int]::TryParse($gamePort.Text,[ref]$a) -or ![int]::TryParse($queryPort.Text,[ref]$b) -or $a -lt 1024 -or $a -gt 65535 -or $b -lt 1024 -or $b -gt 65535 -or $a -eq $b){throw 'Use two distinct UDP ports between 1024 and 65535.'};return @($a,$b) }
function Save-Config {
    Assert-Idle;$n=$nameField.Text.Trim();$j=$joinField.Text;$a=$adminField.Text;$max=0;$ports=Ports
    if(!$n -or $n.Length -gt 100 -or $n -match '["\r\n\x00]'){throw 'Enter a server name without quotes.'}
    if($j -notmatch '^[A-Za-z0-9_-]{1,64}$' -or $a -notmatch '^[A-Za-z0-9_-]{1,64}$' -or $j -ceq $a){throw 'Use distinct join/admin passwords, 1-64 letters, digits, underscores or hyphens. Generate is recommended.'}
    if(![int]::TryParse($playersField.Text,[ref]$max) -or $max -lt 1 -or $max -gt 8){throw 'Choose 1 to 8 players.'}
    $w=$worldField.Text;if($w -and ($w -match '[\\/:*?"<>|\r\n]' -or !(Test-Path -LiteralPath (Join-Path $script:worlds ($w+'.json')) -PathType Leaf))){throw 'Choose an existing server prospect or leave the world field empty.'}
    $timeout=if($keepCheck.Checked){'-1.000000'}else{'300.000000'}
    $values=@{SessionName=$n;JoinPassword=$j;AdminPassword=$a;MaxPlayers=$max;ShutdownIfNotJoinedFor=$timeout;ShutdownIfEmptyFor=$timeout;AllowNonAdminsToLaunchProspects='False';AllowNonAdminsToDeleteProspects='False';LoadProspect=$w;ResumeProspect=[string]$resumeCheck.Checked}
    $policy=Get-SavedAdminPolicy (Get-Settings $script:config) $keepCheck.Checked
    foreach($key in $policy.Keys){$values[$key]=$policy[$key]}
    $values.CreateProspect=''
    Set-Settings $script:config $values
    @{Install=$script:install;Data=$script:data;Steam=$script:steam;GamePort=$ports[0];QueryPort=$ports[1]}|ConvertTo-Json|Set-Content -LiteralPath $profileFile -Encoding UTF8
    $script:savedPorts=@($ports);Refresh-Net;Log 'Settings saved. Passwords are stored only in the server INI (required by ICARUS).';Msg 'Settings saved. They take effect at the next server start.'
}
function Refresh-Worlds {
    $clientList.Items.Clear();$serverList.Items.Clear();$script:clientFiles=@(Get-ChildItem "$env:LOCALAPPDATA\Icarus\Saved\PlayerData\*\Prospects\*.json" -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
    foreach($f in $script:clientFiles){[void]$clientList.Items.Add(($f.Name+'   |   '+$f.LastWriteTime.ToString('yyyy-MM-dd HH:mm')+'   |   '+$f.Directory.Parent.Name))}
    $script:serverFiles=@(Get-ChildItem -LiteralPath $script:worlds -Filter '*.json' -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending)
    foreach($f in $script:serverFiles){[void]$serverList.Items.Add(($f.Name+'   |   '+$f.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))}
}
function Backup {Assert-Idle;$b=New-WorldBackup $script:worlds $script:backups;if($b){Log ('Verified world backup: '+$b)}else{Log 'No worlds to back up.'};return $b}
function Import-World($f){Assert-Idle;if(@(Get-Process -Name 'Icarus','Icarus-Win64-Shipping','Icarus-Win64-Development' -ErrorAction SilentlyContinue).Count){throw 'Close the ICARUS game before importing.'};if(!$f -or $f.Extension -ne '.json'){throw 'Select a prospect JSON.'};New-Item -ItemType Directory -Force -Path $script:worlds|Out-Null;$target=Join-Path $script:worlds $f.Name
    if(Test-Path -LiteralPath $target){if((Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $f.FullName).Hash){throw 'A different server world with this name exists. No overwrite performed.'}}else{[void](Copy-Verified $f.FullName $target)}
    $worldField.Text=$f.BaseName;Refresh-Worlds;Log ('World verified: '+$f.Name);Msg 'World copied/verified. Open Settings and click Save to select it for the next start.'
}
function Start-Install($validate,[switch]$MaintenanceApproved){Assert-Idle;if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'Another SteamCMD process is running. Close it before installing.'};if(!$MaintenanceApproved -and !(Ask 'Install or update the official ICARUS dedicated server using SteamCMD? The server must stay stopped until completion.')){return};[void](Backup);Assert-Idle;if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'Another SteamCMD process started during backup. Retry after it exits.'};$stamp=Get-Date -Format 'yyyyMMdd_HHmmss_fff';$script:outLog=Join-Path $homeDir "install_$stamp.log";$script:errLog=Join-Path $homeDir "install_$stamp.err.log";$workerPath=Join-Path $PSScriptRoot 'Install-Worker.ps1';$arg='-NoProfile -ExecutionPolicy Bypass -File "'+$workerPath+'" -Install "'+$script:install+'" -Steam "'+$script:steam+'"';if($validate){$arg+=' -Validate'};$script:lastInstallResult='';$script:worker=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList $arg -WindowStyle Hidden -RedirectStandardOutput $script:outLog -RedirectStandardError $script:errLog -PassThru;Log 'SteamCMD worker started.'}
function Start-Server {Assert-Idle;if(Get-Command Assert-SimpleModsReadyForStart -ErrorAction SilentlyContinue){Assert-SimpleModsReadyForStart};if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'SteamCMD is running. Finish installation/update first.'};if(!(Test-Path -LiteralPath $script:exe -PathType Leaf)){throw 'Install the server first.'};$cfg=Get-Settings $script:config;if(!$cfg.SessionName -or !$cfg.JoinPassword -or !$cfg.AdminPassword -or $cfg.JoinPassword -ceq $cfg.AdminPassword -or $cfg.SessionName -match '["\r\n]'){throw 'Save a server name and distinct passwords in Settings first.'};$p=Ports;if($p[0] -ne $script:savedPorts[0] -or $p[1] -ne $script:savedPorts[1]){throw 'Save Settings before starting with changed ports.'};[void](Backup);Assert-Idle;if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'SteamCMD started during backup. Finish installation/update first.'};if(Get-Command Assert-DediDeckFleetLaunchPorts -ErrorAction SilentlyContinue){Assert-DediDeckIcarusReservedPaths @($script:install,$script:data,$script:steam);foreach($folder in @($script:install,$script:data,$script:steam)){[void](Assert-ValheimOrdinaryPath $folder)};Assert-DediDeckFleetLaunchPorts 'icarus' $p}else{if(Get-Process -Name 'valheim_server','WindroseServer','WindroseServer-Win64-Shipping' -ErrorAction SilentlyContinue){throw 'Use modern DediDeck for simultaneous game servers.'}};$arg='-Log "-UserDir='+$script:data+'" "-SteamServerName='+$cfg.SessionName+'" -PORT='+$p[0]+' -QueryPort='+$p[1];if(Get-Command Write-SimpleModStartupPreview -ErrorAction SilentlyContinue){Write-SimpleModStartupPreview};$launchTime=Get-Date;$launcher=Start-Process -FilePath $script:exe -ArgumentList $arg -WorkingDirectory $script:install -PassThru;$script:startingUntil=(Get-Date).AddSeconds(30);$script:startupMilestones=New-StartupMilestones $launchTime $script:install $p[1];$status.Text='SERVER STARTING';$status.ForeColor=$gold;$startBtn.Enabled=$false;$stopBtn.Enabled=$false;if(Get-Command Update-ModernDashboard -ErrorAction SilentlyContinue){try{Update-ModernDashboard}catch{Log 'Startup display temporarily unavailable.'}};try{Register-ServerLaunch $launcher $launchTime}catch{Cancel-Recovery ('Launch tracking unavailable: '+$_.Exception.Message)}finally{$launcher.Dispose()};Log 'Server launch requested. Default scheduling unless explicitly opted in.'}
function Stop-Server { $procs=@(Get-ServerProcesses);if(!$procs.Count){return};foreach($proc in $procs){try{$procPath=$proc.Path}catch{$procPath=$null};if(!$procPath -or !$procPath.StartsWith($script:install+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'A server process is outside the selected installation or inaccessible. Use its console to stop safely.'}};$stopSample=$null
    try{
        $before=Get-SessionServer $procs $script:install (Get-Date)
        if($before){
            $candidate=Get-AutoPlayerSample $script:install $script:savedPorts[1]
            $after=Get-SessionServer @(Get-ServerProcesses) $script:install (Get-Date)
            if($after -and $before.Key -ceq $after.Key -and $candidate.Pid -eq [int]($before.Key.Split(':')[0])){$stopSample=$candidate}
        }
    }catch{}
    $occupancy=Get-StopOccupancyText $stopSample (Get-Date)
    Log ('Safe stop occupancy check: '+$occupancy)
    $stopKeys=@($procs|ForEach-Object{Get-ProcessKey $_}|Sort-Object)
    if(!(Ask "$occupancy`n`nOnly proceed after using /AdminLogin and /ReturnToLobbyWhenEmpty in game, everyone leaves, and the world has returned to lobby.`n`nHas this been done? A window-close request is not a guaranteed graceful shutdown.")){return};$currentKeys=@(Get-ServerProcesses|ForEach-Object{Get-ProcessKey $_}|Sort-Object);if(($stopKeys -join '|') -cne ($currentKeys -join '|')){Msg 'Server process changed during confirmation. Review the current server and try again.';return};Cancel-Recovery 'Intentional stop requested';if($script:startupMilestones -and $script:startupMilestones.State -in @('Waiting','Unconfirmed','Ready')){$script:startupMilestones.State='Cancelled';$script:startupMilestones.Changed=Get-Date};$sent=$false;foreach($p in ($procs|Sort-Object @{Expression={if($_.ProcessName -like '*Win64*'){0}else{1}}})){try{if($p.MainWindowHandle -ne [IntPtr]::Zero -and $p.CloseMainWindow()){$sent=$true;break}}catch{}};$script:stopPending=$true;$script:stopWarned=$false;$script:stopSince=Get-Date;if(!$sent){Msg 'No closeable window found. Close the verified server console manually after saving. No force kill.'};Log 'Stop requested; monitoring actual process exit.' }
$form=New-Object Windows.Forms.Form;$form.Text='DediDeck Server Companion | v0.9.5.0 Public Beta - Classic fallback';$form.ClientSize=New-Object Drawing.Size(1120,810);$form.StartPosition='CenterScreen';$form.BackColor=$bg;$form.ForeColor=$ink;$form.Font=New-Object Drawing.Font('Segoe UI',10);$form.FormBorderStyle='Sizable';$form.MaximizeBox=$true;$form.MinimumSize=New-Object Drawing.Size(880,750);$form.AutoScaleMode='Dpi'
[void](Label $form 'DediDeck / SERVER COMPANION' 20 10 720 44 25 $gold)
[void](Label $form 'ICARUS    /    v0.9.5.0    /    UNOFFICIAL BETA' 22 55 670 24 10 $muted)
$tabs=New-Object Windows.Forms.TabControl;$tabs.SetBounds(18,94,1084,580);$tabs.Anchor='Top, Bottom, Left, Right';$tabs.Multiline=$true;$tabs.Alignment='Left';$tabs.SizeMode='Fixed';$tabs.ItemSize=New-Object Drawing.Size(36,184);$tabs.DrawMode='OwnerDrawFixed';$tabs.AccessibleName='Companion sections';$form.Controls.Add($tabs)
$tabs.Add_DrawItem({param($sender,$e)
    if($e.Index -lt 0 -or $e.Index -ge $sender.TabCount){return}
    $r=$sender.GetTabRect($e.Index);$selected=$e.Index -eq $sender.SelectedIndex
    $navBg=if($script:dashTheme -eq 'Light'){[Drawing.Color]::FromArgb(220,230,239)}else{[Drawing.Color]::FromArgb(19,32,43)}
    $activeBg=if($script:dashTheme -eq 'Light'){[Drawing.Color]::FromArgb(194,222,231)}else{[Drawing.Color]::FromArgb(27,66,76)}
    $accent=if($script:dashTheme -eq 'Light'){[Drawing.Color]::FromArgb(0,102,110)}else{[Drawing.Color]::FromArgb(86,218,204)}
    $fg=if($selected){$script:ink}else{$script:muted};$fill=if($selected){$activeBg}else{$navBg}
    $brush=New-Object Drawing.SolidBrush($fill);$stripe=New-Object Drawing.SolidBrush($accent)
    try{
        $e.Graphics.FillRectangle($brush,$r)
        if($selected){$e.Graphics.FillRectangle($stripe,$r.X,$r.Y,4,$r.Height)}
        $textRect=New-Object Drawing.Rectangle(($r.X+13),$r.Y,([Math]::Max(1,$r.Width-20)),$r.Height)
        $flags=[Windows.Forms.TextFormatFlags]::Left -bor [Windows.Forms.TextFormatFlags]::VerticalCenter -bor [Windows.Forms.TextFormatFlags]::EndEllipsis -bor [Windows.Forms.TextFormatFlags]::NoPrefix
        [Windows.Forms.TextRenderer]::DrawText($e.Graphics,$sender.TabPages[$e.Index].Text,$sender.Font,$textRect,$fg,$flags)
        if($sender.Focused -and $selected){$e.DrawFocusRectangle()}
    }finally{$brush.Dispose();$stripe.Dispose()}
})
$tabs.Add_SelectedIndexChanged({$tabs.Invalidate()})
$dash=Tab 'Dashboard';$setup=Tab 'Install';$worldTab=Tab 'Worlds';$settings=Tab 'Settings';$net=Tab 'Network';$diag=Tab 'Diagnostics';$tunnel=Tab 'Playit';$mods=Tab 'Mods';$perf=Tab 'Performance';$protect=Tab 'Backups / Help'
. (Join-Path $PSScriptRoot 'Dashboard-Core.ps1')
. (Join-Path $PSScriptRoot 'Dashboard-UI.ps1')
[void](Label $setup 'Choose folders, then Apply paths before installing or updating.' 18 15 820 30 12 $gold)
[void](Label $setup 'Server binaries' 18 57 150 28);$installField=Field $setup $defaults.Install 170 57 546;[void](Button $setup 'Browse' 730 51 100 {Browse $installField})
[void](Label $setup 'Server data' 18 110 150 28);$dataField=Field $setup $defaults.Data 170 110 546;[void](Button $setup 'Browse' 730 104 100 {Browse $dataField})
[void](Label $setup 'SteamCMD' 18 163 150 28);$steamField=Field $setup $defaults.Steam 170 163 546;[void](Button $setup 'Browse' 730 157 100 {Browse $steamField})
[void](Button $setup 'Apply paths' 18 210 190 {Apply-Paths});[void](Button $setup 'Install / Update' 222 210 190 {Start-Install $false});[void](Button $setup 'Verify / Repair' 426 210 190 {Start-Install $true});[void](Button $setup 'Open install logs' 630 210 200 {Open-Folder $homeDir})
$installStatus=Label $setup 'Checking...' 18 263 810 28 12 $gold
$installLog=New-Object Windows.Forms.TextBox;$installLog.Multiline=$true;$installLog.ReadOnly=$true;$installLog.ScrollBars='Vertical';$installLog.SetBounds(18,299,812,130);$installLog.BackColor=$panel;$installLog.ForeColor=$ink;$setup.Controls.Add($installLog)
[void](Button $setup 'Server maintenance - uninstall / reinstall' 18 478 812 {Show-ServerMaintenance})
$setup.AutoScrollMinSize=New-Object Drawing.Size(842,535)
[void](Label $worldTab 'Compare, import or synchronize prospects. Close game and server first.' 18 12 820 30 11 $gold)
[void](Label $worldTab 'LOCAL GAME PROSPECTS' 18 48 400 26 11 $muted);[void](Label $worldTab 'SERVER PROSPECTS' 438 48 400 26 11 $muted)
$clientList=New-Object Windows.Forms.ListBox;$clientList.SetBounds(18,80,400,200);$clientList.HorizontalScrollbar=$true;$clientList.BackColor=$panel;$clientList.ForeColor=$ink;$worldTab.Controls.Add($clientList)
$serverList=New-Object Windows.Forms.ListBox;$serverList.SetBounds(438,80,392,200);$serverList.HorizontalScrollbar=$true;$serverList.BackColor=$panel;$serverList.ForeColor=$ink;$worldTab.Controls.Add($serverList)
[void](Label $settings 'Server name' 18 21 180 25);$nameField=Field $settings '' 208 21 600
[void](Label $settings 'Join password' 18 64 180 25);$joinField=Field $settings '' 208 64 400 $true;[void](Button $settings 'Generate' 630 57 178 {$joinField.Text=New-Password})
[void](Label $settings 'Admin password' 18 109 180 25);$adminField=Field $settings '' 208 109 400 $true;[void](Button $settings 'Generate' 630 102 178 {$adminField.Text=New-Password})
$reveal=Check $settings 'Show passwords (hide before sharing screen)' 208 144 600 $false;$reveal.Add_CheckedChanged({$joinField.UseSystemPasswordChar=!$reveal.Checked;$adminField.UseSystemPasswordChar=!$reveal.Checked})
[void](Label $settings 'Max players (1-8)' 18 188 180 25);$playersField=Field $settings '8' 208 188 90
[void](Label $settings 'Load prospect (no .json)' 18 229 190 28);$worldField=Field $settings '' 208 229 600
$keepCheck=Check $settings 'Keep prospect loaded when empty' 208 270 600 $true;$resumeCheck=Check $settings 'Resume last prospect if no explicit world is set' 208 299 600 $true
[void](Button $settings 'Save settings' 18 345 200 {Save-Config});[void](Button $settings 'Reload saved settings' 230 345 220 {Load-Config});[void](Button $settings 'Open config folder' 462 345 220 {Open-Folder (Split-Path -Parent $script:config)})
[void](Label $settings 'Passwords are masked here but ICARUS requires plaintext in ServerSettings.ini. Never publish that file.' 18 400 810 40 10 $muted)
[void](Label $net 'Local connections and remote access' 18 12 810 34 15 $gold)
[void](Label $net 'Game UDP port' 18 56 150 28);$gamePort=Field $net '17777' 170 56 110;[void](Label $net 'Query UDP port' 325 56 150 28);$queryPort=Field $net '27015' 478 56 110
$localLabel=Label $net 'Local IPs: checking' 18 105 810 30 11;$connectionLabel=Label $net 'Steam Favorites: 127.0.0.1:27015' 18 141 810 30 11
function Refresh-Net {try{$ips=@(Get-NetIPConfiguration|Where-Object{$_.IPv4DefaultGateway -and $_.IPv4Address}|ForEach-Object{$_.IPv4Address.IPAddress}|Sort-Object -Unique);$localLabel.Text='LAN IPv4: '+($ips -join ', ')}catch{$localLabel.Text='LAN IPv4 unavailable. Run ipconfig.'};$connectionLabel.Text='Same PC Steam Favorites: 127.0.0.1:'+$script:savedPorts[1]}
[void](Button $net 'Refresh LAN IP' 18 186 190 {Refresh-Net});[void](Button $net 'Find public IP' 222 186 190 {Start-Process 'https://api.ipify.org'});[void](Button $net 'Copy local query' 426 186 190 {[Windows.Forms.Clipboard]::SetText('127.0.0.1:'+$script:savedPorts[1])});[void](Button $net 'Firewall setup' 630 186 200 {$p=Ports;if(!(Test-Path -LiteralPath $script:exe)){throw 'Install server first.'};if(!(Ask 'Allow inbound UDP for the installed server on Private networks? Windows will ask for administrator approval. Router settings will not be changed.')){return};$ep=$script:exe.Replace("'","''");$ship=(Join-Path $script:install 'Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe').Replace("'","''");$cmd="`$ErrorActionPreference='Stop'; try { foreach(`$e in @('$ep','$ship')) { if(Test-Path -LiteralPath `$e) { foreach(`$port in $($p[0]),$($p[1])) { `$id='IcarusCompanion-'+[IO.Path]::GetFileNameWithoutExtension(`$e)+'-'+`$port; `$old=Get-NetFirewallRule -Name `$id -ErrorAction SilentlyContinue; if(`$old){Remove-NetFirewallRule -Name `$id}; New-NetFirewallRule -Name `$id -DisplayName `$id -Direction Inbound -Action Allow -Protocol UDP -LocalPort `$port -Program `$e -Profile Private | Out-Null } } }; Write-Host 'Firewall rules created.' -ForegroundColor Green } catch { Write-Host `$_.Exception.Message -ForegroundColor Red }; Read-Host 'Press Enter'";$enc=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd));Start-Process "$PSHOME\powershell.exe" -Verb RunAs -ArgumentList "-NoProfile -EncodedCommand $enc"})
[void](Label $net "REMOTE FRIENDS:`nForward both UDP ports on your router to this PC's LAN IPv4. Reserve that address in DHCP.`nShare your public IPv4 and query port for Steam Favorites; share join password privately. Never share the admin password.`nIf your router WAN address differs from your public IPv4, double NAT or CGNAT may be involved.`nExternal connectivity requires a real remote client test; a local test does not prove it works.`nSave Settings after changing ports; restart the server. See Diagnostics and Playit tabs. Firewall helper: Private profile only." 18 246 810 174 11)
. (Join-Path $PSScriptRoot 'Network-UI.ps1')
. (Join-Path $PSScriptRoot 'Transfer-UI.ps1')
. (Join-Path $PSScriptRoot 'ServerMaintenance-UI.ps1')
. (Join-Path $PSScriptRoot 'Performance-UI.ps1')
[void](Label $protect 'WORLD PROTECTION' 18 16 810 35 15 $gold)
[void](Button $protect 'Create verified backup' 18 66 250 {[void](Backup);Msg 'Backup operation completed. See activity.'});[void](Button $protect 'Open backup folders' 280 66 250 {Open-Folder $script:backups});[void](Button $protect 'Restore a world' 542 66 270 {Assert-Idle;$d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Prospect JSON (*.json)|*.json';try{if(Test-Path -LiteralPath $script:backups){$d.InitialDirectory=$script:backups};if($d.ShowDialog() -ne 'OK'){return};$f=Get-Item -LiteralPath $d.FileName;$manifest=Join-Path $f.DirectoryName '_manifest.json';if(!(Test-Path -LiteralPath $manifest)){throw 'Choose a top-level prospect from a verified Companion backup.'};$entry=@((Get-Content -LiteralPath $manifest -Raw|ConvertFrom-Json) | Where-Object{$_.file -eq $f.Name});if($entry.Count -ne 1 -or (Get-FileHash -LiteralPath $f.FullName).Hash -ne $entry[0].sha256){throw 'Backup hash verification failed.'};if(!(Ask 'Restore this world? Current server worlds will first be backed up.')){return};[void](Backup);New-Item -ItemType Directory -Force -Path $script:worlds|Out-Null;$target=Join-Path $script:worlds $f.Name;$tmp=$target+'.restore.'+[guid]::NewGuid();[void](Copy-Verified $f.FullName $tmp);try{Assert-Idle;if(Test-Path -LiteralPath $target){[IO.File]::Replace($tmp,$target,[NullString]::Value)}else{[IO.File]::Move($tmp,$target)}}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}};Refresh-Worlds;Log ('Restored '+$f.Name);Msg 'World restored. Select it in Worlds and save Settings.'}finally{$d.Dispose()}})
[void](Label $protect "Offline backups run before startup and updates, and after a requested stop is detected.`nBackups contain the server prospect folder only (no passwords). Each file is SHA-256 verified.`nAutomatic deletion is off by default. Optional verified rotation is in Automation. Keep an additional copy on another drive.`n`nSAFE STOP: /AdminLogin, then /ReturnToLobbyWhenEmpty, leave game and confirm lobby.`nStop requests a normal window close. No forced termination. Closing this app leaves the server running." 18 128 810 169 10)
[void](Button $protect 'Official server wiki' 18 397 250 {Start-Process 'https://github.com/RocketWerkz/IcarusDedicatedServer/wiki'});[void](Button $protect 'Open data folder' 280 397 250 {Open-Folder $script:data})
[void](Button $protect 'Undo server world transfer' 18 307 250 {Restore-Transfer 'World' $script:worlds});[void](Button $protect 'Undo local world transfer' 280 307 250 {Restore-Transfer 'World' (Get-SelectedAccountPath)});[void](Button $protect 'Transfer backup folders' 542 307 270 {Open-Folder (Transfer-Backups)})
[void](Label $protect 'Select a transfer.json from the matching backup; choose local Steam account in Worlds first.' 18 351 812 35 10 $muted)
$activityHeading=Label $form 'RECENT ACTIVITY  /  SESSION LOG' 20 679 650 23 10 $muted;$activityHeading.Anchor='Bottom, Left'
$activity=New-Object Windows.Forms.TextBox;$activity.Multiline=$true;$activity.ReadOnly=$true;$activity.ScrollBars='Vertical';$activity.SetBounds(18,704,1084,90);$activity.Anchor='Bottom, Left, Right';$activity.BackColor=$panel;$activity.ForeColor=$ink;$activity.Font=New-Object Drawing.Font('Consolas',9);$form.Controls.Add($activity)
. (Join-Path $PSScriptRoot 'Accessibility-Core.ps1')
$script:appearancePath=Join-Path $homeDir 'appearance.json'
$script:appearance=Read-CompanionAppearance $script:appearancePath
$script:modePath=Join-Path $homeDir 'ui-mode.json'
$script:existingCompanionUser=([bool]$script:appearance.Chosen -or (Test-Path -LiteralPath $profileFile) -or (Test-Path -LiteralPath (Join-Path $homeDir 'beginner-guide-seen-v1.txt')))
. (Join-Path $PSScriptRoot 'Locale-Core.ps1')
[void](Label $settings 'APPEARANCE & ACCESSIBILITY' 18 460 810 30 15 $gold)
[void](Button $settings 'Appearance and language settings' 18 498 420 {if($script:modernWindow){Show-CompanionAppearance}else{Msg 'Appearance and language previews are available in the modern WPF interface. Launch Start-Companion.bat.'}})
[void](Label $settings 'Choose high contrast text or a language preview. These preferences are separate from server settings.' 18 542 810 55 10 $muted)
. (Join-Path $PSScriptRoot 'Automation-UI.ps1')
. (Join-Path $PSScriptRoot 'Admin-UI.ps1')
. (Join-Path $PSScriptRoot 'Update-UI.ps1')
. (Join-Path $PSScriptRoot 'Quality-UI.ps1')
Initialize-DashboardUI
$tabs.SelectedTab=$dash
function Refresh-Status {
    $now=Get-Date;Refresh-TunnelStatus;$procs=@(Get-ServerProcesses);$running=$procs.Count -gt 0
    $installing=$script:worker -and !$script:worker.HasExited
    if($script:worker){try{if(Test-Path -LiteralPath $script:outLog){$installLog.Text=(Get-Content -LiteralPath $script:outLog -Tail 12 -ErrorAction SilentlyContinue)-join "`r`n"};if(Test-Path -LiteralPath $script:errLog){$installLog.AppendText("`r`n"+((Get-Content -LiteralPath $script:errLog -Tail 5 -ErrorAction SilentlyContinue)-join "`r`n"))}}catch{};if(!$installing){$script:lastInstallResult=if($script:worker.ExitCode -eq 0){'SteamCMD reported success. Verify server startup.'}else{'SteamCMD failed (exit '+$script:worker.ExitCode+'). Review install log.'};Log $script:lastInstallResult;$script:worker.Dispose();$script:worker=$null}}
    Update-Guardian $running ([bool]($installing -or $script:adminJob)) $now
    if($script:stopPending -and !$running){$script:stopPending=$false;$script:startingUntil=[datetime]::MinValue;Log 'Server process exited.';try{[void](Backup)}catch{Log ('Backup failed: '+$_.Exception.Message)}}
    if($script:stopPending -and !$script:stopWarned -and ($now-$script:stopSince).TotalSeconds -gt 40){$script:stopWarned=$true;Log 'Shutdown still pending; no force kill. Check the server console or retry the safe stop.'}
    $starting=$now -lt $script:startingUntil
    $qualityServer=Get-SessionServer $procs $script:install $now
    $qualityReady=$false;try{$qualityReady=Update-QualityReadiness $qualityServer $now}catch{}
    if($script:startupMilestones){
        $oldStage=$script:startupMilestones.Stage;$oldState=$script:startupMilestones.State
        $bound=Test-CompanionReadinessSample $script:qualityReadySample $qualityServer $script:install $script:savedPorts[1] $now
        Update-StartupMilestones $script:startupMilestones $qualityServer $running ([bool]$bound) ([bool]$qualityReady) $script:stopPending $now $script:install $script:savedPorts[1]
        if($oldStage -ne $script:startupMilestones.Stage -or $oldState -ne $script:startupMilestones.State){$detail=Get-StartupMilestoneText $script:startupMilestones $now;Log ('Startup: '+$detail.Detail+'. '+$detail.Title)}
    }
    $displayStarting=$starting -or ($script:startupMilestones -and $script:startupMilestones.State -eq 'Waiting')
    $status.Text=Get-QualityServerState $running ([bool]$qualityServer) ([bool]$displayStarting) $script:stopPending ([bool]$installing) ([bool]$script:recoveryDue) ([bool]$qualityReady)
    $status.ForeColor=switch(Get-QualityStateBrush $status.Text){'StatusGreen'{$green} 'StatusRed'{[Drawing.Color]::FromArgb(240,82,82)} default{$gold}}
    $startBtn.Enabled=(!$running -and !$installing -and !$starting -and !$script:recoveryDue);$stopBtn.Enabled=($running -and (!$script:stopPending -or $script:stopWarned) -and !$starting)
    try{Update-QualityPower $qualityServer $now}catch{Log ('Power monitor: '+$_.Exception.Message)}
    try{Update-QualityLan $now}catch{Log ('LAN monitor: '+$_.Exception.Message)}
    $installStatus.Text=if($installing){'SteamCMD running - progress below'}elseif($script:lastInstallResult){$script:lastInstallResult}elseif(Test-Path -LiteralPath $script:exe){'Server executable detected'}else{'Server not installed at applied path'}
    $sample=@{};$cpu=0.0;$mem=0.0;$elapsed=($now-$script:lastTime).TotalSeconds;$valid=$false
    foreach($p in $procs){try{$k=Get-ProcessKey $p;$v=$p.TotalProcessorTime.TotalSeconds;$sample[$k]=$v;if($script:lastCpu.ContainsKey($k) -and $elapsed -gt 0){$cpu += [Math]::Max(0,($v-$script:lastCpu[$k])/$elapsed*100/[Environment]::ProcessorCount);$valid=$true};$mem+=$p.WorkingSet64/1GB}catch{}}
    $script:lastCpu=$sample;$script:lastTime=$now;if(($now-$script:perfRamAt).TotalSeconds -ge 15){$script:perfRamAt=$now;try{$os=Get-CimInstance Win32_OperatingSystem;$script:perfRam='{0:N1}/{1:N1} GB' -f (($os.TotalVisibleMemorySize-$os.FreePhysicalMemory)/1MB),($os.TotalVisibleMemorySize/1MB);if($null -ne $os.FreePhysicalMemory -and $null -ne $os.TotalVisibleMemorySize){$script:readinessAvailableGiB=[double]$os.FreePhysicalMemory/1MB;$script:readinessVisibleGiB=[double]$os.TotalVisibleMemorySize/1MB}else{$script:readinessAvailableGiB=-1.0;$script:readinessVisibleGiB=-1.0}}catch{$script:perfRam='--';$script:readinessAvailableGiB=-1.0;$script:readinessVisibleGiB=-1.0}};$ram=$script:perfRam
    $ct=if($valid){'{0:N1}%' -f $cpu}else{'--'};$metrics.Text="Server CPU: $ct   |   Server RAM: $('{0:N2}' -f $mem) GB   |   System RAM: $ram"
    Update-Performance $procs $ct $mem $ram $now
    $f=Get-ChildItem -LiteralPath $script:worlds -Filter '*.json' -File -ErrorAction SilentlyContinue|Sort-Object LastWriteTime -Descending|Select-Object -First 1;$saveLabel.Text=if($f){'Latest save: '+$f.Name+'  |  '+$f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')}else{'Latest save: none found'}
    Update-Dashboard $running $valid $cpu $mem $ram $now
    try{Update-Admin $running $valid $cpu $mem $now}catch{Log 'Administration telemetry temporarily unavailable.'}
    try{Update-HardwareReadinessLive $now}catch{$readinessLive.Text='Current resource advice unavailable.'}
    try{Update-Automation $running ([bool]($installing -or $script:adminJob)) $now}catch{Log ('Automation monitor: '+$_.Exception.Message)}
    try{Update-SessionIntelligence $procs $now}catch{Log ('Session monitor: '+$_.Exception.Message)}
    try{Update-CompanionUpdater $now}catch{Log ('Updater: '+$_.Exception.Message)}
    if($script:autoBackupJob -or $script:adminJob){$startBtn.Enabled=$false}
}
Set-Paths $defaults.Install $defaults.Data $defaults.Steam
Load-Config;Refresh-Worlds;Refresh-Accounts;try{Detect-ClientMods}catch{$modReport.Text="Auto-detection failed. Browse to the game folder. $($_.Exception.Message)"}
$timer=New-Object Windows.Forms.Timer;$timer.Interval=5000;$timer.Add_Tick({try{Refresh-Status;if($script:modernWindow){Update-ModernDashboard}}catch{Log ('Monitor: '+$_.Exception.Message)}})
$form.Add_Shown({try{Initialize-Performance;Initialize-QualityUI;Refresh-Net;Refresh-Status}catch{Log ('Initial monitor: '+$_.Exception.Message)};Log 'Ready. Existing server settings have not been changed.';if(!(Test-Path -LiteralPath $script:exe)){$tabs.SelectedTab=$setup};$timer.Start()})
$closeGuard={param($sender,$e)if((Get-Command Test-DediDeckFleetBlocksClose -ErrorAction SilentlyContinue) -and (Test-DediDeckFleetBlocksClose)){Msg 'Stop the Valheim, Windrose and Minecraft (Java and Bedrock) servers safely and wait for their operations before exiting DediDeck. You can minimize or return to the dashboard while they run.';$e.Cancel=$true;return};if($script:updateJob -and $script:updateMode -eq 'Install'){Msg 'Wait for Companion update installation to finish before closing.';$e.Cancel=$true;return};if($script:adminJob){Msg 'Wait for the Steam build check to finish before closing Companion.';$e.Cancel=$true;return};if($script:autoBackupJob){Msg 'A background backup is in progress. Wait for completion before closing Companion.';$e.Cancel=$true;return};if($script:worker -and !$script:worker.HasExited){Msg 'Wait until the installation finishes before closing the manager.';$e.Cancel=$true;return};Cancel-Recovery 'Companion closing';if(Test-Path -LiteralPath $script:qualityPowerJournal){if(!(Restore-QualityPower)){Msg 'Companion could not restore the previous Windows power plan. Use Windows Power Options to restore it manually, or retry from Performance on the next launch.'}};try{if($script:affinityRecords.Count){Restore-ServerAffinity}}catch{Log ('Affinity not restored: '+$_.Exception.Message);if($script:affinityRecords.Count){Msg 'Companion could not restore the original server affinity. Restart the server normally to reset its process affinity.'}}}
$form.Add_FormClosing($closeGuard)
try{
    if($Classic){[Windows.Forms.Application]::Run($form)}else{
        . (Join-Path $PSScriptRoot 'ModernShell.ps1')
        [void]$script:modernApp.Run($script:modernWindow)
    }
}finally{
    $timer.Stop();$timer.Dispose()
    if(!$Classic){
        try{$networkTimer.Stop();Stop-NetReport;$networkTimer.Dispose()}catch{}
        try{if($script:nativeRefreshTimer){$script:nativeRefreshTimer.Stop()};if($script:modernNodes.NativeHost){$script:modernNodes.NativeHost.Content=$null}}catch{}
    }
    if($script:autoPlayerJob){try{Stop-Job $script:autoPlayerJob -ErrorAction SilentlyContinue;Remove-Job $script:autoPlayerJob -Force -ErrorAction SilentlyContinue}catch{}}
    if($script:updateJob){try{Stop-Job $script:updateJob -ErrorAction SilentlyContinue;Remove-Job $script:updateJob -Force -ErrorAction SilentlyContinue}catch{}}
    try{Stop-QualityReadyJob;Stop-QualityAutomaticPower}catch{}
    Dispose-SessionNotification;Dispose-DashboardUI;if($script:classicTip){$script:classicTip.Dispose()};$form.Dispose();$mutex.ReleaseMutex();$mutex.Dispose()
}
