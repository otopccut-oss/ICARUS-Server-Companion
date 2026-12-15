# Loaded after existing Automation, Performance and Network controls.
. (Join-Path $PSScriptRoot 'Quality-Core.ps1')
[void](Label $protect 'AUTOMATED BACKUPS' 18 455 810 32 15 $gold)
[void](Label $protect 'Scheduled backups and rotation are configured in Automation. The manual backup and restore tools above remain here.' 18 492 810 45 10 $muted)
$backupShortcut=Button $protect 'Open automated backup settings' 18 545 385 {
    $tabs.SelectedTab=$automationTab
    if($script:modernWindow){Show-ModernPage $automationTab;$script:modernNodes.AdvancedView.UpdateLayout(); $native=$script:modernPanels['Automation'];foreach($binding in $native.Bindings){if($binding.Source.Text -eq 'SCHEDULED OFFLINE BACKUPS'){$binding.Element.BringIntoView();break}}}
    else{$automationTab.AutoScrollPosition=New-Object Drawing.Point(0,565)}
}
$protect.AutoScrollMinSize=New-Object Drawing.Size(842,600)
# Windows power management: no elevation, no new schemes, no tuning of voltage/frequency.
$script:qualityPowerJournal=Join-Path $homeDir 'power-plan-restore.json'
$script:qualityPowerPlans=@();$script:qualityPowerOwned=$null;$script:qualityPowerAt=[datetime]::MinValue;$script:qualityPowerKey='';$script:qualityPowerBusy=$false
[void](Label $perf 'WINDOWS POWER MANAGEMENT' 18 910 810 32 15 $gold)
$qualityPowerStatus=Label $perf 'Active plan: not checked yet.' 18 950 810 50 11
$qualityPowerChoice=New-Object Windows.Forms.ComboBox;$qualityPowerChoice.DropDownStyle='DropDownList';$qualityPowerChoice.SetBounds(18,1008,410,30);$perf.Controls.Add($qualityPowerChoice)
$qualityPowerApply=Button $perf 'Apply selected plan' 445 1003 185 {Set-QualityManualPower};$qualityPowerApply.Enabled=$false
[void](Button $perf 'Refresh plans' 645 1003 165 {Refresh-QualityPowerPlans})
$qualityPowerAuto=Check $perf 'Automatic maximum performance while the selected local server is running' 18 1054 810 $false;$qualityPowerAuto.Enabled=$false
$qualityPowerNote=Label $perf 'Automatic switching is off. Changes affect the entire PC; higher power draw, heat and laptop battery use are possible.' 18 1092 810 72 10 $muted
$qualityPowerRestore=Button $perf 'Restore previous automatic plan' 18 1172 320 {if($qualityPowerAuto.Checked){$qualityPowerAuto.Checked=$false}else{[void](Restore-QualityPower);Refresh-QualityPowerPlans}};$qualityPowerRestore.Enabled=$false
[void](Label $perf 'Only installed standard Ultimate/High performance plans are selected automatically. Custom plans remain available manually. No new plans are created. Auto mode resets when Companion closes.' 18 1220 810 70 10 $muted)
$perf.AutoScrollMinSize=New-Object Drawing.Size(842,1300)
function Read-QualityPowerJournal {
    if(!(Test-Path -LiteralPath $script:qualityPowerJournal)){return $null}
    $j=Get-Content -LiteralPath $script:qualityPowerJournal -Raw -ErrorAction Stop|ConvertFrom-Json
    if($j.Schema -ne 1 -or !$j.Previous -or !$j.Applied){throw 'Unrecognized power restore record; review it manually.'}
    return [pscustomobject]@{Schema=1;Previous=([guid]$j.Previous).ToString();Applied=([guid]$j.Applied).ToString()}
}
function Restore-QualityPower {
    try{
        $j=Read-QualityPowerJournal
        if(!$j){$script:qualityPowerOwned=$null;$qualityPowerRestore.Enabled=$false;return $true}
        $active=Get-CompanionActivePowerPlan;$decision=Get-PowerRestoreDecision $active $j.Previous $j.Applied
        if($decision -eq 'Restore'){Set-CompanionPowerPlan $j.Previous;$qualityPowerNote.Text='Previous Windows power plan restored.'}
        elseif($decision -eq 'ExternalChange'){$qualityPowerNote.Text='Windows power plan changed outside Companion. Your new selection was left untouched.'}
        elseif($decision -eq 'AlreadyRestored'){$qualityPowerNote.Text='Previous Windows power plan is already active.'}
        else{throw 'Unable to verify current power plan.'}
        Remove-Item -LiteralPath $script:qualityPowerJournal -Force -ErrorAction Stop
        $script:qualityPowerOwned=$null;$qualityPowerRestore.Enabled=$false;return $true
    }catch{$qualityPowerNote.Text='Power plan restoration unavailable: '+$_.Exception.Message;$qualityPowerRestore.Enabled=$true;return $false}
}
function Refresh-QualityPowerPlans {
    try{
        $active=Get-CompanionActivePowerPlan;$plans=@(ConvertFrom-PowerPlanList (Invoke-CompanionPowerCfg '/list'))
        if(!$plans.Count){throw 'No Windows power plans returned.'}
        $selected=if($qualityPowerChoice.SelectedIndex -ge 0 -and $qualityPowerChoice.SelectedIndex -lt $script:qualityPowerPlans.Count){$script:qualityPowerPlans[$qualityPowerChoice.SelectedIndex].Id}else{$active}
        $script:qualityPowerPlans=$plans;$qualityPowerChoice.Items.Clear();$index=0;$chosen=-1
        foreach($p in $plans){[void]$qualityPowerChoice.Items.Add($p.Name+'  ['+$p.Id.Substring(0,8)+']');if($p.Id -eq $selected){$chosen=$index};$index++}
        $qualityPowerChoice.SelectedIndex=if($chosen -ge 0){$chosen}else{0}
        $name=@($plans|Where-Object {$_.Id -eq $active}|Select-Object -First 1);$qualityPowerStatus.Text='Active Windows plan: '+$(if($name.Count){$name[0].Name}else{$active})
        $pending=Test-Path -LiteralPath $script:qualityPowerJournal;$qualityPowerRestore.Enabled=$pending
        $target=Select-MaximumPowerPlan $plans
        $qualityPowerAuto.Enabled=([bool]$target -and (!$pending -or $null -ne $script:qualityPowerOwned))
        $qualityPowerApply.Enabled=(!$pending -and !$qualityPowerAuto.Checked)
        if(!$target){$qualityPowerNote.Text='No standard Ultimate or High performance plan is installed. Manual plan selection is still available.'}
    }catch{$qualityPowerStatus.Text='Windows power plans unavailable: '+$_.Exception.Message;$qualityPowerApply.Enabled=$false;$qualityPowerAuto.Enabled=$false;$qualityPowerRestore.Enabled=(Test-Path -LiteralPath $script:qualityPowerJournal)}
}
function Set-QualityManualPower {
    if($qualityPowerAuto.Checked -or (Test-Path -LiteralPath $script:qualityPowerJournal)){throw 'Disable automatic switching and resolve any pending restoration first.'}
    $i=$qualityPowerChoice.SelectedIndex;if($i -lt 0 -or $i -ge $script:qualityPowerPlans.Count){throw 'Select an installed Windows power plan.'}
    $p=$script:qualityPowerPlans[$i];if(!(Ask ('Switch the entire PC to the Windows power plan '+$p.Name+'?'))){return}
    Set-CompanionPowerPlan $p.Id;Refresh-QualityPowerPlans;$qualityPowerNote.Text='Manual plan applied. This selection remains until you change it.'
}
function Stop-QualityAutomaticPower {
    $script:qualityPowerKey='';if(Test-Path -LiteralPath $script:qualityPowerJournal){[void](Restore-QualityPower)}
}
$qualityPowerAuto.Add_CheckedChanged({
    if($script:qualityPowerBusy){return};$script:qualityPowerBusy=$true
    try{if($qualityPowerAuto.Checked){
        if(!$qualityPowerAuto.Enabled -or !(Ask 'Enable automatic maximum performance for this Companion session? This changes the whole PC and can increase heat and battery use. The previous plan will be restored when the server stops or Companion exits.')){$qualityPowerAuto.Checked=$false;return}
        $qualityPowerApply.Enabled=$false;$qualityPowerNote.Text='Automatic mode armed; waiting for a verified local server.';$script:qualityPowerAt=[datetime]::MinValue
    }else{Stop-QualityAutomaticPower;Refresh-QualityPowerPlans}}finally{$script:qualityPowerBusy=$false}
})
function Update-QualityPower($Server,[datetime]$Now){
    if(!$qualityPowerAuto.Checked){if($tabs.SelectedTab -eq $perf -and ($Now-$script:qualityPowerAt).TotalSeconds -ge 15){$script:qualityPowerAt=$Now;Refresh-QualityPowerPlans};return}
    if(!$Server){if($script:qualityPowerKey){Stop-QualityAutomaticPower;Refresh-QualityPowerPlans};return}
    if(($Now-$script:qualityPowerAt).TotalSeconds -lt 10){return};$script:qualityPowerAt=$Now
    try{
        if($script:qualityPowerKey -and $script:qualityPowerKey -ne $Server.Key){Stop-QualityAutomaticPower}
        $active=Get-CompanionActivePowerPlan
        if($script:qualityPowerOwned -and $active -ne $script:qualityPowerOwned.Applied){[void](Restore-QualityPower);$qualityPowerAuto.Checked=$false;$qualityPowerNote.Text='External power plan change detected. Automatic switching was disabled; your selection was kept.';return}
        if($script:qualityPowerKey -eq $Server.Key){if(!$script:qualityPowerOwned){$currentTarget=Select-MaximumPowerPlan $script:qualityPowerPlans;if($currentTarget -and $active -ne $currentTarget.Id){$qualityPowerAuto.Checked=$false;$qualityPowerNote.Text='External power plan change detected; automatic switching disabled.'}};return}
        if(Test-Path -LiteralPath $script:qualityPowerJournal){throw 'Resolve the previous power plan restoration first.'}
        $target=Select-MaximumPowerPlan @(ConvertFrom-PowerPlanList (Invoke-CompanionPowerCfg '/list'))
        if(!$target){throw 'No supported maximum performance plan is installed.'}
        $script:qualityPowerKey=$Server.Key
        if($active -eq $target.Id){$qualityPowerNote.Text='Maximum performance is already active; no change made.';return}
        $record=@{Schema=1;Previous=$active;Applied=$target.Id};$temp=$script:qualityPowerJournal+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        try{[IO.File]::WriteAllText($temp,($record|ConvertTo-Json -Compress));[IO.File]::Move($temp,$script:qualityPowerJournal)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
        $script:qualityPowerOwned=$record;Set-CompanionPowerPlan $target.Id;Refresh-QualityPowerPlans;$qualityPowerNote.Text='Automatic maximum performance active: '+$target.Name+'. Previous plan recorded for restoration.'
    }catch{$message=$_.Exception.Message;$qualityPowerAuto.Checked=$false;$qualityPowerNote.Text='Automatic switching stopped: '+$message}
}
# Local IP baseline: only adapter IDs, addresses and gateways stored locally; no MAC history or telemetry.
$script:qualityLanFile=Join-Path $homeDir 'lan-baseline.json';$script:qualityLanBaseline=@();$script:qualityLanCurrent=@();$script:qualityLanAt=[datetime]::MinValue;$script:qualityLanWarn=''
[void](Label $net 'LAN ADDRESS STABILITY / DHCP RESERVATION' 18 440 810 32 15 $gold)
$qualityLanStatus=Label $net 'Waiting for network adapter inventory.' 18 480 810 115 11
$qualityLanDetail=New-ReportBox $net 18 603 810 130
[void](Button $net 'Check LAN addresses' 18 744 245 {Update-QualityLan (Get-Date) -Force})
[void](Button $net 'Accept current addresses' 276 744 245 {if(!$script:qualityLanCurrent.Count){throw 'No usable LAN adapters detected.'};if(Ask 'Use the current LAN addresses as the baseline for future change warnings?'){Save-QualityLanBaseline;Update-QualityLan (Get-Date) -Force}})
[void](Button $net 'Open router gateway' 534 744 276 {Open-QualityRouter})
[void](Button $net 'Copy adapter details' 18 796 245 {if($qualityLanDetail.Text){[Windows.Forms.Clipboard]::SetText($qualityLanDetail.Text)}})
[void](Label $net 'Keep Windows IPv4 on automatic (DHCP). In the router, reserve an unused address for the correct adapter MAC. Check forwarding and Playit local targets after an address change. Companion does not edit your router or Windows network settings. MAC/IP details are private; redact screenshots.' 18 845 810 95 10 $muted)
$net.AutoScrollMinSize=New-Object Drawing.Size(842,950)
function Save-QualityLanBaseline {
    $script:qualityLanBaseline=@($script:qualityLanCurrent|Select-Object Id,IPs,Gateway)
    $temp=$script:qualityLanFile+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{[IO.File]::WriteAllText($temp,(ConvertTo-Json -InputObject @($script:qualityLanBaseline) -Compress));if(Test-Path -LiteralPath $script:qualityLanFile){[IO.File]::Replace($temp,$script:qualityLanFile,[NullString]::Value)}else{[IO.File]::Move($temp,$script:qualityLanFile)}}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
}
function Update-QualityLan([datetime]$Now,[switch]$Force){
    if(!$Force -and ($Now-$script:qualityLanAt).TotalSeconds -lt 30){return};$script:qualityLanAt=$Now
    try{
        $script:qualityLanCurrent=@(Get-CompanionLanSnapshot)
        if(!$script:qualityLanCurrent.Count){$qualityLanStatus.Text='No active IPv4 adapter with a default gateway. Previous baseline retained.';$qualityLanDetail.Text='';return}
        if(!$script:qualityLanBaseline.Count -and !(Test-Path -LiteralPath $script:qualityLanFile)){Save-QualityLanBaseline}
        $changes=@(Compare-CompanionLanSnapshot $script:qualityLanBaseline $script:qualityLanCurrent)
        $qualityLanDetail.Text=(@($script:qualityLanCurrent|ForEach-Object {"$($_.Name) | IPv4: $($_.IPs) | Gateway: $($_.Gateway) | DHCP: $($_.Dhcp) | MAC: $($_.Mac)"}) -join "`r`n")
        $localLabel.Text='LAN IPv4: '+(@($script:qualityLanCurrent|ForEach-Object {$_.IPs}) -join ', ')
        if($changes.Count){$warning=(@($changes|ForEach-Object {"$($_.Name): $($_.Old) -> $($_.New); gateway $($_.OldGateway) -> $($_.NewGateway)"}) -join "`r`n");$qualityLanStatus.Text="Address changed. Check router forwarding and Playit targets before accepting.`r`n"+$warning;if($warning -ne $script:qualityLanWarn){Log 'LAN address changed. Review Network for DHCP reservation and tunnel guidance.';$script:qualityLanWarn=$warning}}
        else{$known=@($script:qualityLanCurrent|Where-Object {$id=$_.Id;@($script:qualityLanBaseline|Where-Object {$_.Id -eq $id}).Count -gt 0});$qualityLanStatus.Text=if($known.Count -lt $script:qualityLanCurrent.Count){'New adapter or baseline unavailable. Review details and accept current addresses if correct.'}else{'No address changes detected against the saved baseline. DHCP reservation must be configured in your router.'};$script:qualityLanWarn=''}
    }catch{$qualityLanStatus.Text='LAN stability check unavailable: '+$_.Exception.Message}
}
function Open-QualityRouter {
    $gateways=@($script:qualityLanCurrent|ForEach-Object {$_.Gateway -split ', '}|Sort-Object -Unique)
    if($gateways.Count -ne 1){throw 'Multiple or no gateways detected. Open the appropriate router address manually using the adapter details.'}
    $address=(ConvertTo-IPv4 $gateways[0]).ToString();if(!(Ask ('Open your local router administration page at '+$address+'?'))){return};Start-Process ('http://'+$address)
}
# Readiness check in separate process, bounded and independent of optional player queries.
$script:qualityReadyJob=$null;$script:qualityReadyKey='';$script:qualityReadySample=$null;$script:qualityReadyDue=[datetime]::MinValue;$script:qualityReadyStarted=[datetime]::MinValue
function Stop-QualityReadyJob {if($script:qualityReadyJob){try{Stop-Job $script:qualityReadyJob -ErrorAction SilentlyContinue;Remove-Job $script:qualityReadyJob -Force -ErrorAction SilentlyContinue}catch{};$script:qualityReadyJob=$null}}
function Update-QualityReadiness($Server,[datetime]$Now){
    $key=if($Server){$Server.Key+'|'+$script:install+'|'+$script:savedPorts[1]}else{''}
    if($key -ne $script:qualityReadyKey){Stop-QualityReadyJob;$script:qualityReadyKey=$key;$script:qualityReadySample=$null;$script:qualityReadyDue=[datetime]::MinValue}
    if(!$Server){return $false}
    if($script:qualityReadyJob){
        if($script:qualityReadyJob.State -in @('Completed','Failed','Stopped')){try{$result=Receive-Job $script:qualityReadyJob -ErrorAction Stop;if($result -and $result.Key -eq $Server.Key -and $result.Port -eq $script:savedPorts[1] -and $result.Install -eq $script:install){$script:qualityReadySample=$result}else{$script:qualityReadySample=$null}}catch{$script:qualityReadySample=$null}finally{Stop-QualityReadyJob}}
        elseif(($Now-$script:qualityReadyStarted).TotalSeconds -gt 20){Stop-QualityReadyJob;$script:qualityReadySample=$null}
    }
    if(!$script:qualityReadyJob -and $Now -ge $script:qualityReadyDue){$script:qualityReadyDue=$Now.AddSeconds(20);$script:qualityReadyStarted=$Now;try{$script:qualityReadyJob=Start-Job -ArgumentList $PSScriptRoot,$script:install,$script:savedPorts[1] -ScriptBlock {param($root,$install,$port)$ErrorActionPreference='Stop';foreach($file in @('Core.ps1','Automation-Core.ps1','Session-Core.ps1','Quality-Core.ps1')){. (Join-Path $root $file)};Get-CompanionLocalReadiness $install $port}}catch{$script:qualityReadySample=$null}}
    return ([bool]$script:qualityReadySample -and ($Now-[datetime]$script:qualityReadySample.At).TotalSeconds -ge -5 -and ($Now-[datetime]$script:qualityReadySample.At).TotalSeconds -le 45)
}
function Initialize-QualityUI {
    if(Test-Path -LiteralPath $script:qualityLanFile){try{$script:qualityLanBaseline=@(Get-Content -LiteralPath $script:qualityLanFile -Raw|ConvertFrom-Json)}catch{$script:qualityLanBaseline=@()}}
    if(Test-Path -LiteralPath $script:qualityPowerJournal){[void](Restore-QualityPower)}
    Refresh-QualityPowerPlans;Update-QualityLan (Get-Date) -Force
}
