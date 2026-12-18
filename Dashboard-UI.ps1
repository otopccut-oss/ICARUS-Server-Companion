# Dot-sourced before the existing tab controls; Initialize-DashboardUI runs after them.
$script:dashTheme='Dark';$script:dashColors=@{};$script:dashHistory=New-Object 'System.Collections.Generic.List[double]'
$script:dashLastRead=[datetime]::MinValue;$script:dashLastBackup=[datetime]::MinValue;$script:dashBackupText='Not checked';$script:dashBackupPath='';$script:dashLogKey='';$script:dashPriorState='';$script:dashPriorAgent='';$script:dashEventKey=''
$script:dashIcon=$null;$script:dashTray=$null;$script:dashTrayMenu=$null;$script:dashThemeFile=Join-Path $homeDir 'appearance.json'
$dash.AutoScrollMinSize=New-Object Drawing.Size(850,535)
[void](Label $dash 'LIVE OVERVIEW   /   SERVER TELEMETRY' 18 9 810 25 11 $muted)
$status=Label $dash 'Checking server process...' 18 35 810 36 21 $gold
$metrics=Label $dash '' 18 0 1 1;$metrics.Visible=$false # Retains existing monitoring binding.
function New-DashboardCard($parent,$heading,$x,$w){
    $p=New-Object Windows.Forms.Panel;$p.SetBounds($x,82,$w,95);$p.BackColor=$panel;$parent.Controls.Add($p)
    [void](Label $p $heading 12 8 ($w-24) 22 10 $muted)
    return (Label $p '--' 12 32 ($w-24) 52 25 $ink)
}
$dashCpu=New-DashboardCard $dash 'SERVER CPU / TOTAL CAPACITY' 18 260
$dashMem=New-DashboardCard $dash 'SERVER RAM / WORKING SET' 290 260
$dashRam=New-DashboardCard $dash 'SYSTEM RAM / USED' 562 268
[void](Label $dash 'CPU HISTORY / LAST 5 MINUTES' 18 188 430 24 10 $muted)
[void](Label $dash 'SESSION & PROTECTION' 520 188 310 24 10 $muted)
$dashChart=New-Object Windows.Forms.Panel;$dashChart.SetBounds(18,216,484,178);$dashChart.BackColor=$panel;$dash.Controls.Add($dashChart)
$dashChart.Add_Paint({param($sender,$e)
    $g=$e.Graphics;$g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $left=39.0;$top=9.0;$width=[Math]::Max(1,($sender.ClientSize.Width-51));$height=[Math]::Max(1,($sender.ClientSize.Height-28))
    $gridPen=New-Object Drawing.Pen($script:dashGrid,1);$linePen=New-Object Drawing.Pen($script:dashAccent,2);$brush=New-Object Drawing.SolidBrush($script:muted)
    try{
        foreach($pct in @(0,25,50,75,100)){$y=[single]($top+$height*(1-$pct/100));$g.DrawLine($gridPen,[single]$left,$y,[single]($left+$width),$y);$g.DrawString([string]$pct,$sender.Font,$brush,[single]3,[single]($y-6))}
        $points=@($script:dashHistory.ToArray());$last=$null
        for($i=0;$i -lt $points.Count;$i++){
            if([double]::IsNaN($points[$i])){$last=$null;continue}
            $x=[single]($left+$width*(60-$points.Count+$i)/59);$y=[single]($top+$height*(1-[Math]::Min(100,[Math]::Max(0,$points[$i]))/100))
            $point=New-Object Drawing.PointF($x,$y);if($null -ne $last){$g.DrawLine($linePen,$last,$point)}else{$g.DrawEllipse($linePen,($x-1),($y-1),[single]2,[single]2)};$last=$point
        }
        $g.DrawString('5 min ago                                      now',$sender.Font,$brush,[single]$left,[single]($top+$height+2))
    }finally{$gridPen.Dispose();$linePen.Dispose();$brush.Dispose()}
})
$dashSession=Label $dash 'Session: waiting for sample' 520 216 310 48 10
$dashAgent=Label $dash 'Playit: not checked' 520 270 310 48 10
$dashBackup=Label $dash 'Offline backup: not checked' 520 324 310 66 10
$saveLabel=Label $dash 'Latest save: --' 18 404 812 27 10 $muted
$startBtn=Button $dash 'Start server' 18 442 194 {Start-Server};$startBtn.BackColor=[Drawing.Color]::FromArgb(30,104,81)
$stopBtn=Button $dash 'Stop server safely' 224 442 194 {Stop-Server}
[void](Button $dash 'Back up offline' 430 442 194 {[void](Backup);$script:dashLastBackup=[datetime]::MinValue})
[void](Button $dash 'Server log viewer' 636 442 194 {$tabs.SelectedTab=$logTab;Refresh-DashboardLog -Force})
[void](Button $dash 'Setup checklist' 18 490 194 {Show-SetupChecklist})
[void](Button $dash 'Copy tunnel invite' 224 490 194 {$ep=ConvertTo-QueryEndpoint $endpointField.Text;[Windows.Forms.Clipboard]::SetText($ep.Address);Msg 'Address copied. Share the join password separately.'})
[void](Button $dash 'Minimize to tray' 430 490 194 {Hide-DashboardToTray})
[void](Button $dash 'Open server logs' 636 490 194 {Open-Folder (Join-Path $script:data 'Saved\Logs')})
$themeButton=Button $form 'Light theme' 942 24 160 {if($script:dashTheme -eq 'Dark'){Set-DashboardTheme 'Light'}else{Set-DashboardTheme 'Dark'}};$themeButton.Anchor='Top, Right'
$logTab=Tab 'Live log'
[void](Label $logTab 'SERVER LOG / READ-ONLY PREVIEW' 18 12 810 30 15 $gold)
$logFileLabel=Label $logTab 'No log selected.' 18 47 812 27 10 $muted
$logAuto=Check $logTab 'Refresh while this tab is visible' 18 80 330 $true
[void](Button $logTab 'Refresh now' 365 74 145 {Refresh-DashboardLog -Force})
[void](Button $logTab 'Open log folder' 525 74 190 {Open-Folder (Join-Path $script:data 'Saved\Logs')})
$logView=New-Object Windows.Forms.TextBox;$logView.Multiline=$true;$logView.ReadOnly=$true;$logView.WordWrap=$false;$logView.ScrollBars='Both';$logView.SetBounds(18,122,812,270);$logView.BackColor=$panel;$logView.ForeColor=$ink;$logView.Font=New-Object Drawing.Font('Consolas',9);$logTab.Controls.Add($logView)
[void](Label $logTab 'Latest 64 KiB / 250 lines, UTF-8 preview. Logs may contain private addresses or credentials. Review before sharing.' 18 400 812 40 10 $muted)
$eventsTab=Tab 'Events'
[void](Label $eventsTab 'COMPANION EVENTS / THIS SESSION' 18 12 810 30 15 $gold)
$eventFilter=Check $eventsTab 'Show warnings and recovery events only' 18 52 490 $false
[void](Button $eventsTab 'Copy visible events' 610 46 220 {if($eventsView.Text -and (Ask 'Events may contain local paths or other private information. Copy the visible text?')){[Windows.Forms.Clipboard]::SetText($eventsView.Text)}})
$eventsView=New-Object Windows.Forms.TextBox;$eventsView.Multiline=$true;$eventsView.ReadOnly=$true;$eventsView.ScrollBars='Vertical';$eventsView.SetBounds(18,96,812,300);$eventsView.BackColor=$panel;$eventsView.ForeColor=$ink;$eventsView.Font=New-Object Drawing.Font('Consolas',9);$eventsTab.Controls.Add($eventsView)
[void](Label $eventsTab 'Bounded session history. Filter is keyword-based, not a complete error detector. Full recent activity stays below.' 18 405 812 35 10 $muted)
$eventFilter.Add_CheckedChanged({Refresh-DashboardEvents -Force})
function Test-DashboardVisible {if($script:modernWindow){return $script:modernWindow.IsVisible};return $form.Visible}
function Refresh-DashboardEvents([switch]$Force){
    if(!$Force -and ($tabs.SelectedTab -ne $eventsTab -or !(Test-DashboardVisible))){return}
    $raw=$activity.Text;$key=[string]$eventFilter.Checked+'|'+$raw
    if(!$Force -and $key -ceq $script:dashEventKey){return}
    $script:dashEventKey=$key
    $eventsView.Text=if($eventFilter.Checked){(@($raw -split '\r?\n' | Where-Object {$_ -match '(?i)fail|error|warn|unexpected|unavailable|Guardian|recovery|timed out|cancel|not restored'}) -join "`r`n")}else{$raw}
    $eventsView.SelectionStart=$eventsView.TextLength;$eventsView.ScrollToCaret()
}
function Refresh-DashboardLog([switch]$Force){
    if(!$Force -and (!$logAuto.Checked -or $tabs.SelectedTab -ne $logTab -or !(Test-DashboardVisible))){return}
    try{
        $path=Join-Path $script:data 'Saved\Logs';$f=Get-ChildItem -LiteralPath $path -File -Filter '*.log' -ErrorAction SilentlyContinue | Where-Object{!($_.Attributes -band [IO.FileAttributes]::ReparsePoint)} | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if(!$f){$logFileLabel.Text='No server log found at the applied data path.';$logView.Text='Start the server or verify its UserDir.';$script:dashLogKey='';return}
        $key=$f.FullName+'|'+$f.Length+'|'+$f.LastWriteTimeUtc.Ticks
        if(!$Force -and $key -ceq $script:dashLogKey){return}
        $logFileLabel.Text=$f.Name+' | '+$f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
        $logView.Text=Get-BoundedLogTail $f.FullName;$script:dashLogKey=$key;$logView.SelectionStart=$logView.TextLength;$logView.ScrollToCaret()
    }catch{$logFileLabel.Text='Log preview temporarily unavailable: '+$_.Exception.Message;$script:dashLogKey=''}
}
function Show-SetupChecklist {
    $cfg=Get-Settings $script:config
    $check=Get-SetupChecks $script:exe $script:config $script:worlds $cfg.SessionName $cfg.JoinPassword $cfg.AdminPassword $cfg.LoadProspect
    if($script:modernWindow -and $script:modernWindow.IsVisible){
        $a=if($check.Installed){'Found'}else{'Action needed'};$b=if($check.Configured){'Basic checks passed'}else{'Action needed'};$c=if($check.WorldValid){'Selected save found / lobby selection allowed'}else{'Configured prospect missing'}
        $message="1. Installation: $a`n2. Saved name and passwords: $b`n3. World: $c`n4. Network: run Diagnostics, or configure Playit.`n5. Start the server; verify with a real player join.`n`nRead-only checklist, not proof of readiness. No settings are changed."
        try{
            if(Show-NativeDialog $message $true 'Setup checklist' 'Go to next step' 'Close'){
                if(!$check.Installed){$tabs.SelectedTab=$setup}elseif(!$check.Configured){$tabs.SelectedTab=$settings}elseif(!$check.WorldValid){$tabs.SelectedTab=$worldTab}else{$tabs.SelectedTab=$diag}
            }
            return
        }catch{} # retain existing checklist as a compatibility fallback
    }
    $d=New-Object Windows.Forms.Form;$d.Text='ICARUS / Setup checklist';$d.ClientSize=New-Object Drawing.Size(570,345);$d.StartPosition='CenterParent';$d.BackColor=$bg;$d.ForeColor=$ink;$d.Font=$form.Font;$d.AutoScaleMode='Dpi';$d.FormBorderStyle='FixedDialog';$d.MaximizeBox=$false;$d.MinimizeBox=$false
    try{
        [void](Label $d 'GET YOUR SERVER READY' 18 12 535 32 17 $gold)
        $a=if($check.Installed){'Found'}else{'Action needed'};$b=if($check.Configured){'Basic checks passed'}else{'Action needed'};$c=if($check.WorldValid){'Selected save found / lobby selection allowed'}else{'Configured prospect missing'}
        [void](Label $d "1. Installation: $a`n2. Saved name and passwords: $b`n3. World: $c`n4. Network: run Diagnostics, or configure Playit.`n5. Start the server; verify with a real player join." 18 55 535 150 11)
        [void](Label $d 'This is a read-only checklist, not proof of readiness. No settings are changed.' 18 208 535 50 10 $muted)
        $go=Button $d 'Go to next relevant tab' 18 272 260 {}; $go.DialogResult='OK';$close=Button $d 'Close' 300 272 245 {};$close.DialogResult='Cancel';$d.CancelButton=$close
        if($(if($script:modernWindow){$d.StartPosition='CenterScreen';$d.ShowDialog()}else{$d.ShowDialog($form)}) -eq 'OK'){if(!$check.Installed){$tabs.SelectedTab=$setup}elseif(!$check.Configured){$tabs.SelectedTab=$settings}elseif(!$check.WorldValid){$tabs.SelectedTab=$worldTab}else{$tabs.SelectedTab=$diag}}
    }finally{$d.Dispose()}
}
function Get-DashboardControls($parent){foreach($c in $parent.Controls){$c;Get-DashboardControls $c}}
function Set-DashboardTheme([string]$Theme,[switch]$NoSave){
    if($Theme -notin @('Dark','Light')){return};$script:dashTheme=$Theme
    if($Theme -eq 'Light'){
        $script:bg=[Drawing.Color]::FromArgb(236,241,247);$script:panel=[Drawing.Color]::White;$script:ink=[Drawing.Color]::FromArgb(23,35,51);$script:gold=[Drawing.Color]::FromArgb(133,82,15);$script:muted=[Drawing.Color]::FromArgb(76,94,115);$script:green=[Drawing.Color]::FromArgb(13,111,77);$script:dashGrid=[Drawing.Color]::FromArgb(202,213,225);$script:dashAccent=[Drawing.Color]::FromArgb(29,100,181);$buttonBg=[Drawing.Color]::FromArgb(217,228,241);$startBg=[Drawing.Color]::FromArgb(205,236,225)
    }else{
        $script:bg=[Drawing.Color]::FromArgb(12,20,29);$script:panel=[Drawing.Color]::FromArgb(23,36,48);$script:ink=[Drawing.Color]::FromArgb(230,238,245);$script:gold=[Drawing.Color]::FromArgb(225,180,100);$script:muted=[Drawing.Color]::FromArgb(167,183,199);$script:green=[Drawing.Color]::FromArgb(85,210,157);$script:dashGrid=[Drawing.Color]::FromArgb(56,72,90);$script:dashAccent=[Drawing.Color]::FromArgb(86,218,204);$buttonBg=[Drawing.Color]::FromArgb(29,49,65);$startBg=[Drawing.Color]::FromArgb(30,104,81)
    }
    $form.BackColor=$bg;$form.ForeColor=$ink
    $oldGold=([Drawing.Color]::FromArgb(225,180,100)).ToArgb();$oldMuted=([Drawing.Color]::FromArgb(167,183,199)).ToArgb();$oldGreen=([Drawing.Color]::FromArgb(85,210,157)).ToArgb()
    $allControls=@(Get-DashboardControls $form)
    foreach($c in $allControls){
        if(!$script:dashColors.ContainsKey($c)){$script:dashColors[$c]=$c.ForeColor.ToArgb()}
        $original=$script:dashColors[$c];$c.ForeColor=if($original -eq $oldGold){$gold}elseif($original -eq $oldMuted){$muted}elseif($original -eq $oldGreen){$green}else{$ink}
        if($c -is [Windows.Forms.TabPage]){$c.BackColor=$bg}
        elseif($c -is [Windows.Forms.TextBoxBase] -or $c -is [Windows.Forms.ListBox] -or $c -is [Windows.Forms.ComboBox] -or $c -is [Windows.Forms.Panel]){$c.BackColor=$panel}
        elseif($c -is [Windows.Forms.Button]){$c.BackColor=if($c -eq $startBtn){$startBg}elseif($c -eq $stopBtn){if($Theme -eq 'Light'){[Drawing.Color]::FromArgb(250,225,220)}else{[Drawing.Color]::FromArgb(89,45,48)}}else{$buttonBg};$c.FlatAppearance.BorderColor=$script:dashGrid;$c.FlatAppearance.MouseOverBackColor=if($Theme -eq 'Light'){[Drawing.Color]::FromArgb(197,214,234)}else{[Drawing.Color]::FromArgb(60,83,105)};if($Theme -eq 'Light' -and $c -eq $startBtn){$c.ForeColor=$green}}
        elseif($c -is [Windows.Forms.Label] -or $c -is [Windows.Forms.CheckBox]){$c.BackColor=[Drawing.Color]::Transparent}
    }
    $themeButton.Text=if($Theme -eq 'Dark'){'Light theme'}else{'Dark theme'};$dashChart.Invalidate();$tabs.Invalidate()
    if($script:modernWindow){Set-ModernTheme $Theme}
    if(!$NoSave){try{@{Theme=$Theme}|ConvertTo-Json|Set-Content -LiteralPath $script:dashThemeFile -Encoding UTF8}catch{Log ('Appearance preference not saved: '+$_.Exception.Message)}}
}
function Show-DashboardFromTray {if($script:dashTray){$script:dashTray.Visible=$false};if($script:modernWindow){$script:modernWindow.Show();$script:modernWindow.WindowState='Normal';[void]$script:modernWindow.Activate()}else{$form.Show();$form.WindowState='Normal';$form.Activate()}}
function Hide-DashboardToTray {if(!$script:dashTray){throw 'Tray icon unavailable.'};$script:dashTray.Visible=$true;if($script:modernWindow){$script:modernWindow.Hide()}else{$form.Hide()}}
function Initialize-DashboardUI {
    try{$iconPath=Join-Path $PSScriptRoot 'Companion.ico';$script:dashIcon=New-Object Drawing.Icon -ArgumentList $iconPath;$form.Icon=$script:dashIcon}catch{$script:dashIcon=[Drawing.SystemIcons]::Application.Clone()}
    $script:dashTray=New-Object Windows.Forms.NotifyIcon;$script:dashTray.Icon=$script:dashIcon;$script:dashTray.Text='DediDeck Server Companion';$script:dashTray.Visible=$false
    $script:dashTrayMenu=New-Object Windows.Forms.ContextMenuStrip
    $open=$script:dashTrayMenu.Items.Add('Open Companion');$open.Add_Click({Show-DashboardFromTray})
    $exit=$script:dashTrayMenu.Items.Add('Exit Companion (leave server running)');$exit.Add_Click({Show-DashboardFromTray;if($script:modernWindow){$script:modernWindow.Close()}else{$form.Close()}})
    $script:dashTray.ContextMenuStrip=$script:dashTrayMenu;$script:dashTray.Add_DoubleClick({Show-DashboardFromTray})
    $selected='Dark';try{if(Test-Path -LiteralPath $script:dashThemeFile){$saved=Get-Content -LiteralPath $script:dashThemeFile -Raw|ConvertFrom-Json;if($saved.Theme -in @('Dark','Light')){$selected=$saved.Theme}}}catch{}
    Set-DashboardTheme $selected -NoSave
    $tabs.Add_SelectedIndexChanged({if($tabs.SelectedTab -eq $logTab){Refresh-DashboardLog -Force}elseif($tabs.SelectedTab -eq $eventsTab){Refresh-DashboardEvents -Force}})
}
function Dispose-DashboardUI {if($script:dashTray){$script:dashTray.Visible=$false;$script:dashTray.Dispose()};if($script:dashTrayMenu){$script:dashTrayMenu.Dispose()};if($script:dashIcon){$script:dashIcon.Dispose()}}
function Update-Dashboard([bool]$Running,[bool]$Valid,[double]$Cpu,[double]$Mem,[string]$Ram,[datetime]$Now){
    $dashCpu.Text=if($Valid){'{0:N1}%' -f $Cpu}else{'--'};$dashMem.Text=if($Running){'{0:N2} GB' -f $Mem}else{'--'};$dashRam.Text=$Ram
    $script:dashHistory.Add($(if($Valid){[double]$Cpu}else{[double]::NaN}));if($script:dashHistory.Count -gt 60){$script:dashHistory.RemoveAt(0)};if((Test-DashboardVisible) -and $tabs.SelectedTab -eq $dash){$dashChart.Invalidate()}
    $dashSession.Text=if($script:recoveryDue){'Guardian: recovery pending'}elseif($Running -and $script:launchInfo -and $script:launchInfo.Armed -and $script:trackedServer){'Process running | Guardian tracking'}elseif($Running){'Process running | Players not measured'}else{'Server process not running'}
    $dashAgent.Text=if($agentLabel.Text -like 'Agent process detected*'){'Playit process detected; online status unverified'}else{'Playit process not detected'}
    if($script:dashBackupPath -ne $script:backups -or ($Now-$script:dashLastBackup).TotalSeconds -ge 30){
        $script:dashLastBackup=$Now;$script:dashBackupPath=$script:backups
        try{$last=Get-DashboardBackupInfo $script:backups;$script:dashBackupText=if($last){'Backup manifest found: '+$last.ToString('MM-dd HH:mm')}else{'No completed offline backup found'}}catch{$script:dashBackupText='Backup status unavailable'}
    }
    $dashBackup.Text=$script:dashBackupText
    if($script:dashTray){$script:dashTray.Text=if($Running){'ICARUS Companion - server process running'}else{'ICARUS Companion - server process stopped'}}
    $state=$status.Text;$agent=$dashAgent.Text
    if($script:dashPriorState -and $script:dashPriorState -ne $state){Log ('Server state: '+$state)}
    if($script:dashPriorAgent -and $script:dashPriorAgent -ne $agent){Log $agent}
    $script:dashPriorState=$state;$script:dashPriorAgent=$agent
    Refresh-DashboardLog;Refresh-DashboardEvents
}
