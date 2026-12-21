# Session-only opt-in automation, using separate jobs for query and scheduled backup.
. (Join-Path $PSScriptRoot 'Automation-Core.ps1')
$script:autoBackupJob=$null;$script:autoPlayerJob=$null;$script:autoDue=[datetime]::MaxValue;$script:autoQueryDue=[datetime]::MinValue;$script:autoRestartDue=[datetime]::MaxValue;$script:autoLastSample=$null;$script:autoContext='';$script:autoNotes='';$script:autoArmed=$false;$script:autoOneShot=$false
$automationTab=Tab 'Automation'

. (Join-Path $PSScriptRoot 'Session-Core.ps1')
[void](Label $automationTab 'SESSION INTELLIGENCE' 18 12 810 30 15 $gold)
$sessionUptime=Label $automationTab 'Server process uptime: waiting for sample.' 18 48 810 48 13
$sessionStart=Label $automationTab 'Process start time: unavailable.' 18 98 810 30 10 $muted
$sessionDurations=Check $automationTab 'Show connection durations (requires player monitoring below)' 18 134 790 $false
$sessionExit=Check $automationTab 'Notify me if I exit ICARUS while the server is still running' 18 168 790 $false
$sessionReminderStatus=Label $automationTab 'Game-exit reminder is off.' 18 204 810 45 10
[void](Label $automationTab 'Uptime is process time, not world uptime. Player durations are server-reported snapshots; no new player history is kept. Notifications never stop the server.' 18 254 810 53 10 $muted)
$script:sessionReminder=New-SessionReminderState
$script:sessionNotify=$null
function Dispose-SessionNotification {if($script:sessionNotify){$script:sessionNotify.Visible=$false;$script:sessionNotify.Dispose();$script:sessionNotify=$null}}
function Update-SessionIntelligence($Processes,[datetime]$Now){
    $server=Get-SessionServer $Processes $script:install $Now
    $sessionUptime.Text=if($server){'Server process uptime: '+(Format-SessionDuration $server.Seconds)}elseif(@($Processes).Count){'Server process uptime: unavailable (ambiguous or unverified process).'}else{'Server process uptime: server stopped.'}
    $sessionStart.Text=if($server){'Process started: '+$server.Start.ToString('yyyy-MM-dd HH:mm:ss')}else{'Process start time: unavailable.'}
    if(!$sessionExit.Checked){[void](Update-SessionReminderState $script:sessionReminder $false '' 'Unknown');Dispose-SessionNotification;$sessionReminderStatus.Text='Game-exit reminder is off.';return}
    $game='Unknown'
    try{$game=if(@(Get-Process -ErrorAction Stop | Where-Object {$_.ProcessName -in @('Icarus','Icarus-Win64-Shipping','Icarus-Win64-Development','Icarus-Win64-Test')}).Count){'Present'}else{'Absent'}}catch{}
    $key=if($server){$server.Key}else{''}
    $notify=Update-SessionReminderState $script:sessionReminder $true $key $game
    if(!$script:sessionNotify){$script:sessionNotify=New-Object Windows.Forms.NotifyIcon;$script:sessionNotify.Icon=$script:dashIcon;$script:sessionNotify.Text='Companion game-exit reminder';$script:sessionNotify.Add_DoubleClick({Show-DashboardFromTray});$script:sessionNotify.Add_BalloonTipClicked({Show-DashboardFromTray});$script:sessionNotify.Visible=$true}
    if($notify){$script:sessionNotify.ShowBalloonTip(7000,'ICARUS server is still running','The game has closed. Other players may still be online. Open Companion if you need to manage the server.',[Windows.Forms.ToolTipIcon]::Info);$sessionReminderStatus.Text='Reminder sent. Server left running.';Add-AutoNote 'Game exited; dedicated server left running.'}
    elseif($script:sessionReminder.Seen){$sessionReminderStatus.Text='Reminder armed: local game observed with this server.'}
    elseif(!$key){$sessionReminderStatus.Text='Waiting for a verified local server process.'}
    elseif($sessionReminderStatus.Text -ne 'Reminder sent. Server left running.'){$sessionReminderStatus.Text='Waiting for local ICARUS gameplay. No automatic shutdown.'}
}

[void](Label $automationTab 'PLAYER MONITOR / LOCAL STEAM QUERY' 18 327 810 30 15 $gold)
$autoPlayers=Check $automationTab 'Monitor player count and available names' 18 362 470 $false
$autoPlayerState=Label $automationTab 'Player monitoring is off.' 18 399 810 46 11
$autoNames=Field $automationTab '' 18 450 810;$autoNames.ReadOnly=$true;$autoNames.Multiline=$true;$autoNames.Height=65;$autoNames.ScrollBars='Vertical'
[void](Label $automationTab 'Names may be hidden or incomplete. Changes are sampled, not verified join/leave events.' 18 520 810 35 10 $muted)
[void](Label $automationTab 'SCHEDULED OFFLINE BACKUPS' 18 565 810 30 15 $gold)
$autoBackup=Check $automationTab 'Enable scheduled backups for this Companion session' 18 600 780 $false
[void](Label $automationTab 'Interval (minutes)' 18 639 195 27);$autoInterval=Field $automationTab '60' 217 639 90
[void](Label $automationTab 'Max automatic copies' 328 639 190 27);$autoCopies=Field $automationTab '10' 523 639 90
[void](Label $automationTab 'Storage cap (GiB)' 18 678 195 27);$autoCap=Field $automationTab '10' 217 678 90
[void](Label $automationTab 'Manual backups excluded. Rotation is optional; otherwise limits pause.' 328 678 490 40 10 $muted)
$autoRotate=Check $automationTab (Get-MaintenanceText 'rotate' 'Rotate oldest verified automatic backups (opt-in)') 18 723 790 $false
[void](Label $automationTab (Get-MaintenanceText 'minimum' 'Minimum verified copies to keep (2 or more)') 18 756 440 27);$autoMin=Field $automationTab '2' 465 756 90
[void](Label $automationTab (Get-MaintenanceText 'rotationSpace' 'Needs space for a new copy before deletion. Cap may briefly be exceeded.') 18 787 810 30 10 $muted)
[void](Button $automationTab 'Apply schedule' 18 825 230 {Set-AutoSchedule});[void](Button $automationTab 'Backup when offline' 260 825 245 {Request-AutoBackup});[void](Button $automationTab 'Pause schedule' 517 825 220 {Disable-AutoSchedule})
$autoBackupState=Label $automationTab 'Schedule not armed. Only runs when all server processes are stopped.' 18 872 810 52 10
[void](Label $automationTab 'MAINTENANCE REMINDER' 18 935 810 30 15 $gold)
$autoReminder=Check $automationTab 'Enable restart reminder (never stops the server)' 18 972 790 $false
[void](Label $automationTab 'Reminder interval (hours)' 18 1009 240 28);$autoHours=Field $automationTab '12' 264 1009 90
[void](Button $automationTab 'Apply reminder' 380 1003 200 {Set-AutoReminder})
$autoReminderState=Label $automationTab 'No reminder scheduled.' 18 1050 810 36 10
[void](Label $automationTab 'AUTOMATION HISTORY / THIS SESSION' 18 1101 810 30 15 $gold)
$autoHistory=Field $automationTab '' 18 1139 810;$autoHistory.Multiline=$true;$autoHistory.ReadOnly=$true;$autoHistory.Height=180;$autoHistory.ScrollBars='Vertical'
$automationTab.AutoScrollMinSize=New-Object Drawing.Size(842,1340)
function Add-AutoNote([string]$Message){
    $script:autoNotes+=('[{0:HH:mm:ss}] {1}' -f (Get-Date),$Message)+"`r`n"
    if($script:autoNotes.Length -gt 16000){$script:autoNotes=$script:autoNotes.Substring($script:autoNotes.Length-12000)}
    $autoHistory.Text=$script:autoNotes;Log ('Automation: '+$Message)
}
function Read-AutoLimits {
    $mins=0;$copies=0;$cap=0
    if(![int]::TryParse($autoInterval.Text,[ref]$mins) -or $mins -lt 5 -or $mins -gt 10080){throw 'Interval must be 5-10080 minutes.'}
    if(![int]::TryParse($autoCopies.Text,[ref]$copies) -or $copies -lt 1 -or $copies -gt 100){throw 'Copy limit must be 1-100.'}
    if(![int]::TryParse($autoCap.Text,[ref]$cap) -or $cap -lt 1 -or $cap -gt 1024){throw 'Storage cap must be 1-1024 GiB.'}
    $min=2;if($autoRotate.Checked -and (![int]::TryParse($autoMin.Text,[ref]$min) -or $min -lt 2 -or $min -gt $copies)){throw 'Rotation minimum must be 2 to the maximum copy count.'}
    return [pscustomobject]@{Minutes=$mins;Copies=$copies;Bytes=([double]$cap*1GB);Data=$script:data;Rotate=[bool]$autoRotate.Checked;Min=$min}
}
function Set-AutoSchedule {
    if(!$autoBackup.Checked){Disable-AutoSchedule;return}
    if($script:autoBackupJob){throw 'Wait for the active backup to finish.'}
    $limits=Read-AutoLimits;if($limits.Rotate -and !(Ask 'Allow deletion of oldest verified automatic copies after a new verified backup is created? Manual and incomplete backups are protected. The cap may briefly be exceeded.')){return};$script:autoLimits=$limits;$script:autoOneShot=$false;$script:autoArmed=$true;$script:autoDue=(Get-Date).AddMinutes($limits.Minutes)
    Add-AutoNote 'Offline backup schedule armed for this session.'
}
function Request-AutoBackup {
    if($script:autoBackupJob){throw 'An automatic backup is already running.'}
    $limits=Read-AutoLimits
    if($limits.Rotate -and !(Ask 'Allow rotation of oldest verified automatic copies for this backup?')){return}
    if(!(Ask 'Queue one verified backup for the next safe offline opportunity? This never stops the server.')){return}
    $script:autoOneShot=!($script:autoArmed -and $autoBackup.Checked);$script:autoLimits=$limits;$script:autoArmed=$true;$script:autoDue=Get-Date
    Add-AutoNote 'One offline backup queued.'
}
function Disable-AutoSchedule {$autoBackup.Checked=$false;$script:autoArmed=$false;$script:autoOneShot=$false;$script:autoDue=[datetime]::MaxValue;Add-AutoNote 'Future automatic backups paused; any active backup will finish.'}
function Set-AutoReminder {
    $hours=0
    if(!$autoReminder.Checked){$script:autoRestartDue=[datetime]::MaxValue;$autoReminderState.Text='Reminder off.';return}
    if(![int]::TryParse($autoHours.Text,[ref]$hours) -or $hours -lt 1 -or $hours -gt 168){throw 'Reminder interval must be 1-168 hours.'}
    $script:autoReminderHours=$hours;$script:autoRestartDue=(Get-Date).AddHours($hours);Add-AutoNote 'Maintenance reminder scheduled; no automatic shutdown.'
}
function Update-Automation([bool]$Running,[bool]$Installing,[datetime]$Now){
    # Called by the existing 5-second monitor. Job results never change game state.
    if($script:autoBackupJob -and $script:autoBackupJob.State -in @('Completed','Failed','Stopped')){
        $job=$script:autoBackupJob;$script:autoBackupJob=$null
        try{$result=Receive-Job $job -ErrorAction Stop;if($job.State -ne 'Completed' -or !$result){throw 'Backup worker did not report success.'};Add-AutoNote ('Verified backup completed: '+$result);$script:dashLastBackup=[datetime]::MinValue}
        catch{Add-AutoNote ('Backup failed or paused: '+$_.Exception.Message);$script:autoArmed=$false;$autoBackup.Checked=$false}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
        if($script:autoOneShot){$script:autoArmed=$false;$script:autoOneShot=$false}
        if($script:autoArmed){$script:autoDue=$Now.AddMinutes($script:autoLimits.Minutes)}
    }
    if($script:autoArmed -and $script:autoLimits.Rotate -and !$autoRotate.Checked){Disable-AutoSchedule;Add-AutoNote 'Rotation consent withdrawn; future backups paused.'}
    if(!$autoBackup.Checked -and !$script:autoOneShot){$script:autoArmed=$false}
    if($script:autoArmed -and $script:autoLimits.Data -ne $script:data){Disable-AutoSchedule;Add-AutoNote 'Data path changed; reapply schedule.'}
    # Do not start a backup in a modal dialog or while the shell is unavailable (tray monitoring is allowed).
    $active=if($script:modernWindow){($script:modernWindow.IsActive -and $script:modernWindow.IsVisible) -or (!$script:modernWindow.IsVisible -and $script:dashTray.Visible)}else{[Windows.Forms.Form]::ActiveForm -eq $form}
    $fleetBusy=if(Get-Command Get-DediDeckFleetTransition -ErrorAction SilentlyContinue){Get-DediDeckFleetTransition 'icarus'}else{''}
    $busy=$fleetBusy -or $Installing -or $script:autoBackupJob -or $script:stopPending -or $script:launchInfo -or $script:recoveryDue -or ($Now -lt $script:startingUntil) -or !$active -or $script:autoActionBusy
    $decision=Get-AutoBackupDecision $script:autoArmed $Now $script:autoDue ([bool]$busy) $Running
    if($decision -eq 'Ready'){
        try{Assert-Idle;$script:autoBackupJob=Start-Job -ArgumentList $PSScriptRoot,$script:worlds,$script:backups,$script:autoLimits.Copies,$script:autoLimits.Bytes,$script:autoLimits.Rotate,$script:autoLimits.Min -ScriptBlock {param($root,$worlds,$backups,$copies,$bytes,$rotate,$min)$ErrorActionPreference='Stop';. (Join-Path $root 'Core.ps1');. (Join-Path $root 'Automation-Core.ps1');New-CappedAutoBackup $worlds $backups $copies $bytes $rotate $min};Add-AutoNote 'Background offline backup started.'}catch{Add-AutoNote ('Could not start backup: '+$_.Exception.Message);$script:autoArmed=$false;$autoBackup.Checked=$false}
    }
    $autoBackupState.Text=if($script:autoBackupJob){'Background backup running. Start and offline maintenance locked.'}elseif(!$script:autoArmed){'Schedule paused / not armed.'}elseif($decision -eq 'Deferred'){'Due: waiting for all servers to stop and Companion to be available (active or in tray).'}else{'Next eligible backup: '+$script:autoDue.ToString('yyyy-MM-dd HH:mm:ss')}
    if(!$autoReminder.Checked){$script:autoRestartDue=[datetime]::MaxValue;$autoReminderState.Text='Reminder off.'}elseif($script:autoRestartDue -ne [datetime]::MaxValue){
        if($Now -ge $script:autoRestartDue){Add-AutoNote 'Maintenance reminder due. Review player activity and use normal safe-stop procedure if needed.';$script:autoRestartDue=$Now.AddHours($script:autoReminderHours)}
        $autoReminderState.Text='Next reminder: '+$script:autoRestartDue.ToString('yyyy-MM-dd HH:mm:ss')+' (see Events / history).'
    }else{$autoReminderState.Text='Click Apply reminder to schedule.'}
    $context=$script:install+'|'+$script:savedPorts[1]+'|'+$Running+'|'+(@(Get-ServerProcesses|ForEach-Object{$_.Id}|Sort-Object) -join ',')
    if($context -ne $script:autoContext){$script:autoContext=$context;$script:autoLastSample=$null;$script:autoQueryDue=$Now;$autoNames.Text='';$autoPlayerState.Text='Waiting for a fresh sample.'}
    if($script:autoPlayerJob -and $script:autoPlayerJob.State -in @('Completed','Failed','Stopped')){
        $job=$script:autoPlayerJob;$script:autoPlayerJob=$null
        try{
            $sample=Receive-Job $job -ErrorAction Stop
            if($autoPlayers.Checked -and $Running -and $script:autoQueryContext -eq $context -and $sample -and $job.State -eq 'Completed'){
                $old=$script:autoLastSample
                if($old -and $old.Count -ne $sample.Count){Add-AutoNote ('Reported player count changed: '+$old.Count+' -> '+$sample.Count)}
                $script:autoLastSample=$sample;$autoPlayerState.Text=('Steam reports {0}/{1} players ({2} bots); sampled {3:HH:mm:ss}. Not a shutdown authorization.' -f $sample.Count,$sample.Max,$sample.Bots,$sample.At)
                
            }
        }catch{if($autoPlayers.Checked -and $Running){$autoPlayerState.Text='Occupancy unknown: '+$_.Exception.Message;$autoNames.Text='';$script:autoLastSample=$null}}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
    }
    if(!$autoPlayers.Checked -or !$Running){$script:autoLastSample=$null;$autoNames.Text='';$autoPlayerState.Text=if($autoPlayers.Checked){'Server stopped; occupancy unavailable.'}else{'Player monitoring is off.'};return}
    if($script:autoLastSample -and (($Now-[datetime]$script:autoLastSample.At).TotalSeconds -gt 75 -or ($Now-[datetime]$script:autoLastSample.At).TotalSeconds -lt -5)){$script:autoLastSample=$null;$autoNames.Text='';$autoPlayerState.Text='Sample expired; occupancy unknown.'}
    if($script:autoLastSample){
        $autoNames.Text=if($sessionDurations.Checked){Get-SessionPlayerText $script:autoLastSample (Get-Date)}elseif($script:autoLastSample.Complete){$script:autoLastSample.Names -join "`r`n"}else{'Names unavailable or incomplete. '+($script:autoLastSample.Names -join ', ')}
    }
    if(!$script:autoPlayerJob -and $Now -ge $script:autoQueryDue){
        $script:autoQueryDue=$Now.AddSeconds(30);$script:autoQueryContext=$context
        try{$script:autoPlayerJob=Start-Job -ArgumentList $PSScriptRoot,$script:install,$script:savedPorts[1] -ScriptBlock {param($root,$install,$port)$ErrorActionPreference='Stop';. (Join-Path $root 'Core.ps1');. (Join-Path $root 'Automation-Core.ps1');Get-AutoPlayerSample $install $port}}catch{$autoPlayerState.Text='Occupancy unknown: '+$_.Exception.Message;$script:autoLastSample=$null;$autoNames.Text=''}
    }
}
