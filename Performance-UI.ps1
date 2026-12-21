# Dot-sourced by Companion.ps1; all controls are session-only opt-ins.
. (Join-Path $PSScriptRoot 'Performance-Core.ps1')
. (Join-Path $PSScriptRoot 'Readiness-Core.ps1')
$script:cpuProfiles=$null;$script:cpuSchedulingSupport=$null;$script:affinityRecords=@{};$script:launchInfo=$null;$script:trackedServer=$null
$script:recoveryDue=$null;$script:recoveryAttempts=0;$script:recovering=$false;$script:applyAttempted=$false
$script:previousRunning=$false;$script:perfLogPath=$null;$script:perfLogSamples=0;$script:perfLastWrite=[datetime]::MinValue
$script:perfRam='--';$script:perfRamAt=[datetime]::MinValue
[void](Label $perf 'PERFORMANCE INTELLIGENCE' 18 12 810 30 15 $gold)
$hardwareLabel=Label $perf 'Hardware: checking...' 18 48 810 48 10
$topologyLabel=Label $perf 'CPU topology: checking...' 18 98 810 42 10 $muted
$perfLive=Label $perf 'Server: stopped' 18 143 810 46 12 $green
$profileChoice=New-Object Windows.Forms.ComboBox;$profileChoice.DropDownStyle='DropDownList';$profileChoice.SetBounds(18,195,225,29);$profileChoice.Items.AddRange([object[]]@('Default','Balanced','Gaming Priority'));$profileChoice.SelectedIndex=0;$profileChoice.Enabled=$false;$perf.Controls.Add($profileChoice)
$applyProfileButton=Button $perf 'Apply to running server' 257 188 228 {Apply-SelectedProfile};$applyProfileButton.Enabled=$false
$restoreProfileButton=Button $perf 'Restore original affinity' 499 188 232 {Restore-ServerAffinity};$restoreProfileButton.Enabled=$false
$applyOnStart=Check $perf 'Apply selected profile on Companion launches (this session)' 18 236 810 $false;$applyOnStart.Enabled=$false
$schedulingLabel=Label $perf 'Checking CPU support. Standard Windows scheduling is the default.' 18 267 810 41 10 $muted
$guardianCheck=Check $perf 'Guardian: restart a verified abnormal exit (max 2 attempts per launch session)' 18 313 810 $false
$guardianLabel=Label $perf 'Guardian: off. Enable before starting the server.' 18 344 810 38 10
[void](Button $perf 'Cancel recovery' 18 388 180 {Cancel-Recovery 'Cancelled by user';$guardianCheck.Checked=$false})
$logCheck=Check $perf 'Record CSV samples' 211 394 190 $false
[void](Button $perf 'Open performance logs' 410 388 220 {Open-Folder (Join-Path $homeDir 'PerformanceLogs')})
# Separate advisory panel; never gates server launch or changes settings.
foreach($control in $perf.Controls){$control.Top+=450}
$script:readinessInventory=[pscustomobject]@{Physical=0;Logical=0;InstalledGiB=0;Cpu='Unknown'}
$script:readinessSummary='Hardware check pending.'
$script:readinessAvailableGiB=-1.0;$script:readinessVisibleGiB=-1.0
[void](Label $perf 'HARDWARE READINESS / OPTIONAL GUIDANCE' 18 12 810 30 15 $gold)
$readinessMode=New-Object Windows.Forms.ComboBox;$readinessMode.DropDownStyle='DropDownList';$readinessMode.SetBounds(18,52,430,29);$readinessMode.Items.AddRange([object[]]@('Host and play on this PC','Dedicated server only'));$readinessMode.SelectedIndex=0;$perf.Controls.Add($readinessMode)
[void](Button $perf 'Recheck hardware' 465 47 260 {Refresh-HardwareReadiness})
$readinessAssessment=Label $perf 'Waiting for local hardware inventory.' 18 92 810 174 10
$readinessLive=Label $perf 'Waiting for current telemetry.' 18 274 810 114 10 $muted
[void](Button $perf 'Official ICARUS game requirements' 18 398 385 {Start-Process 'https://store.steampowered.com/app/1149460/'})
[void](Label $perf 'Advisory only - no hardware lockout or automatic changes.' 418 402 390 38 10 $muted)
$perf.AutoScrollMinSize=New-Object Drawing.Size(842,900)
function Get-ReadinessMode {if($readinessMode.SelectedIndex -eq 1){'ServerOnly'}else{'Combined'}}
function Update-HardwareReadinessAssessment {
    $i=$script:readinessInventory;$mode=Get-ReadinessMode
    $r=Get-HardwareReadiness $i.Physical $i.InstalledGiB $mode
    $cores=if($i.Physical -gt 0){[string]$i.Physical}else{'Unknown'};$logical=if($i.Logical -gt 0){[string]$i.Logical}else{'Unknown'}
    $memory=if($i.InstalledGiB -gt 0){'{0:N1} GiB' -f $i.InstalledGiB}else{'Unknown'}
    $script:readinessSummary="$($r.Status) | $cores cores | $memory installed RAM"
    $readinessAssessment.Text="$($r.Status)`r`n$($i.Cpu) | $cores physical / $logical logical | $memory installed RAM`r`n"+($r.Notes -join "`r`n")
    if($script:modernNodes -and $script:modernNodes.ContainsKey('ReadinessValue')){
        $script:modernNodes.ReadinessValue.Text=$script:readinessSummary+' - '+[string]$readinessMode.SelectedItem
        $brush=if($r.Severity -gt 0){'GoldBrush'}else{'TextBrush'}
        $script:modernNodes.ReadinessValue.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,$brush)
    }
}
function Refresh-HardwareReadiness($Cpu) {
    # Reuse the initial processor inventory; explicit recheck may query it again.
    $physical=0;$logical=0;$installed=0.0;$name='Unknown CPU'
    try{
        if(!$PSBoundParameters.ContainsKey('Cpu')){$Cpu=@(Get-CimInstance Win32_Processor -ErrorAction Stop)}
        $items=@($Cpu|Where-Object{$_})
        if($items.Count){
            $name=($items.Name -join '; ')
            if(!@($items|Where-Object{[int]$_.NumberOfCores -le 0}).Count){$physical=[int](($items|Measure-Object NumberOfCores -Sum).Sum)}
            if(!@($items|Where-Object{[int]$_.NumberOfLogicalProcessors -le 0}).Count){$logical=[int](($items|Measure-Object NumberOfLogicalProcessors -Sum).Sum)}
        }
    }catch{}
    try{
        $modules=@(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        if($modules.Count -gt 0 -and !@($modules|Where-Object{[double]$_.Capacity -le 0}).Count){$installed=[double](($modules|Measure-Object Capacity -Sum).Sum)/1GB}
    }catch{}
    $script:readinessInventory=[pscustomobject]@{Physical=$physical;Logical=$logical;InstalledGiB=$installed;Cpu=$name}
    Update-HardwareReadinessAssessment
}
function Update-HardwareReadinessLive([datetime]$Now){
    $seconds=if($script:adminCpuSince){[Math]::Max(0,($Now-$script:adminCpuSince).TotalSeconds)}else{0}
    $disk=if($null -ne $script:adminDisk){[double]$script:adminDisk}else{-1}
    $readinessLive.Text=Get-ReadinessLiveAdvice $script:readinessAvailableGiB $script:readinessVisibleGiB $seconds $disk (Get-ReadinessMode)
}
$readinessMode.Add_SelectedIndexChanged({Update-HardwareReadinessAssessment;Update-HardwareReadinessLive (Get-Date)})
function Get-SelectedServerProcess {
    $expected=Join-Path $script:install 'Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe'
    $matches=@(Get-Process -Name 'IcarusServer-Win64-Shipping' -ErrorAction SilentlyContinue|Where-Object{try{[string]::Equals($_.Path,$expected,[StringComparison]::OrdinalIgnoreCase)}catch{$false}})
    if($matches.Count -eq 1){return $matches[0]};return $null
}
function Set-CpuSchedulingControls($Support) {
    $script:cpuSchedulingSupport=$Support
    $enabled=($null -ne $Support -and $Support.Supported)
    if(!$enabled){$profileChoice.SelectedIndex=0;$applyOnStart.Checked=$false}
    $profileChoice.Enabled=$enabled;$applyProfileButton.Enabled=$enabled;$restoreProfileButton.Enabled=$enabled;$applyOnStart.Enabled=$enabled
    $schedulingLabel.Text=if($enabled){'Default: standard Windows scheduling. Balanced: E-cores + half the P-cores. Gaming Priority: use E-cores for the server only. Optional; test for lag.'}elseif($Support){$Support.Reason}else{'CPU support unknown. Standard Windows scheduling; no affinity changes.'}
}
function Initialize-Performance {
    $cpu=@();$script:cpuProfiles=$null
    Set-CpuSchedulingControls $null
    try{$cpu=@(Get-CimInstance Win32_Processor -ErrorAction Stop);$sys=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop;$hardwareLabel.Text=($cpu.Name -join '; ')+' | '+('{0:N1} GB installed RAM' -f ($sys.TotalPhysicalMemory/1GB))}catch{$hardwareLabel.Text='Hardware inventory unavailable.'}
    try{
        $script:cpuProfiles=Get-CpuProfiles @(Get-CompanionTopology)
        $t=$script:cpuProfiles
        $support=Get-CpuSchedulingSupport $t @($cpu | ForEach-Object {$_.Manufacturer})
        $desc=if($support.Supported){"P-cores: $($t.FastCores) / $(Get-BitCount $t.Fast) threads; E-cores: $($t.EfficientCores) / $(Get-BitCount $t.Efficient) threads"}else{'Default scheduling only. CPU optimization unavailable.'}
        $topologyLabel.Text="$($t.Physical) physical / $($t.Logical) logical processors | $desc"
        Set-CpuSchedulingControls $support
    }catch{$script:cpuProfiles=$null;Set-CpuSchedulingControls (Get-CpuSchedulingSupport $null @());$topologyLabel.Text='CPU affinity unavailable; default scheduling only. '+$_.Exception.Message;try{$physical=($cpu|Measure-Object NumberOfCores -Sum).Sum;$logical=($cpu|Measure-Object NumberOfLogicalProcessors -Sum).Sum;if($physical -and $logical){$hardwareLabel.Text+=" | $physical physical / $logical logical"}}catch{}}
    try{Refresh-HardwareReadiness -Cpu $cpu}catch{$readinessAssessment.Text="Hardware readiness unavailable. Hosting remains allowed."}
}
function Set-ServerProfile($p,[string]$profile){
    if($profile -eq 'Default'){return}
    if(!$script:cpuProfiles -or !$script:cpuSchedulingSupport -or !$script:cpuSchedulingSupport.Supported){throw 'CPU optimization unavailable; scheduling left unchanged.'}
    if(!$p -or $p.HasExited){throw 'Start the server and wait for the shipping process.'}
    $key=Get-ProcessKey $p;$current=$p.ProcessorAffinity.ToInt64();$rec=$script:affinityRecords[$key]
    if($rec -and $current -ne $rec.Applied){throw 'Affinity changed outside Companion; refusing to overwrite external settings.'}
    $original=if($rec){[long]$rec.Original}else{$current}
    $mask=Get-ProfileMask $script:cpuProfiles $profile $original
    $p.ProcessorAffinity=[IntPtr]$mask
    $script:affinityRecords[$key]=@{Original=$original;Applied=$mask}
    $p.Refresh();if($p.ProcessorAffinity.ToInt64() -ne $mask){throw 'Affinity readback differs; use Restore original affinity to recover.'}
    Log ('Applied '+$profile+' to server only; '+(Get-BitCount $mask)+' logical CPUs.')
}
function Restore-ServerAffinity {
    $p=Get-SelectedServerProcess;if(!$p){throw 'No unique running server at the applied installation.'};$key=Get-ProcessKey $p;$rec=$script:affinityRecords[$key]
    if(!$rec){Log 'No original affinity recorded for this process; left unchanged.';return}
    if($p.ProcessorAffinity.ToInt64() -ne $rec.Applied){throw 'Affinity changed externally; no restore performed.'}
    $p.ProcessorAffinity=[IntPtr][long]$rec.Original;$p.Refresh();if($p.ProcessorAffinity.ToInt64() -ne $rec.Original){throw 'Affinity restore verification failed.'};$script:affinityRecords.Remove($key);Log 'Original server affinity restored.'
}
function Apply-SelectedProfile {
    if(!$script:cpuSchedulingSupport -or !$script:cpuSchedulingSupport.Supported){throw 'CPU optimization unavailable; scheduling left unchanged.'}
    $profile=[string]$profileChoice.SelectedItem
    if($profile -eq 'Default'){Restore-ServerAffinity;return}
    $p=Get-SelectedServerProcess;if(!$p){throw 'No unique running shipping process at the applied installation.'}
    if(Ask "Apply $profile to the server only? This can reduce server throughput. Restore original affinity to undo."){Set-ServerProfile $p $profile}
}
function Get-LaunchContext {
    if(!(Test-Path -LiteralPath $script:config -PathType Leaf)){throw 'Server config missing.'}
    $hash=(Get-FileHash -LiteralPath $script:config -Algorithm SHA256).Hash
    return ('{0}|{1}|{2}|{3}|{4}' -f $script:install,$script:data,$script:savedPorts[0],$script:savedPorts[1],$hash)
}
function Cancel-Recovery([string]$reason){
    if($script:recoveryDue -or $script:launchInfo){Log ('Guardian disarmed: '+$reason)}
    $script:recoveryDue=$null;$script:launchInfo=$null
    if($script:trackedServer){$script:trackedServer.Dispose();$script:trackedServer=$null}
    $guardianLabel.Text='Guardian: '+$reason
}
function Register-ServerLaunch($launcher,[datetime]$when){
    if(!$script:recovering){$script:recoveryAttempts=0}
    if($script:trackedServer){$script:trackedServer.Dispose();$script:trackedServer=$null}
    $script:recoveryDue=$null;$script:applyAttempted=$false;$script:launchInfo=$null
    $autoAffinity=($script:cpuSchedulingSupport -and $script:cpuSchedulingSupport.Supported -and $applyOnStart.Checked)
    if(!$guardianCheck.Checked -and (!$autoAffinity -or [string]$profileChoice.SelectedItem -eq 'Default')){$guardianLabel.Text='Guardian: off.';return}
    $script:launchInfo=@{Pid=$launcher.Id;When=$when;Context=(Get-LaunchContext);Armed=$guardianCheck.Checked;AutoProfile=if($autoAffinity){[string]$profileChoice.SelectedItem}else{'Default'}}
    $guardianLabel.Text=if($guardianCheck.Checked){'Guardian: waiting for verified shipping process.'}else{'Guardian: off.'}
}
function Test-LaunchContext {
    try{return ($script:launchInfo -and $script:launchInfo.Context -ceq (Get-LaunchContext))}catch{return $false}
}
function Update-Guardian([bool]$running,[bool]$installing,[datetime]$now){
    if($script:previousRunning -and !$running -and !$script:stopPending){Log 'Server processes disappeared; check logs if unexpected.'};$script:previousRunning=$running
    if(!$script:launchInfo){return}
    if($script:recoveryDue){
        if($running -or $installing -or !$guardianCheck.Checked -or !(Test-LaunchContext)){Cancel-Recovery 'Recovery cancelled: server/settings/state changed.';return}
        $left=[Math]::Ceiling(($script:recoveryDue-$now).TotalSeconds)
        if($left -gt 0){$guardianLabel.Text="Guardian: restart in $left s (Cancel recovery to stop).";return}
        if((Get-Command Get-DediDeckFleetTransition -ErrorAction SilentlyContinue) -and (Get-DediDeckFleetTransition 'icarus')){$guardianLabel.Text='Guardian: waiting for another workspace operation to finish.';return}
        $script:recoveryAttempts++;$script:recoveryDue=$null;$script:recovering=$true
        try{Log "Guardian recovery attempt $script:recoveryAttempts of 2; normal offline backup and startup.";Start-Server}catch{Cancel-Recovery ('Recovery failed: '+$_.Exception.Message);$guardianCheck.Checked=$false}finally{$script:recovering=$false};return
    }
    if(!$script:trackedServer){
        $p=Get-SelectedServerProcess
        if($p){
            try{
                $info=Get-CimInstance Win32_Process -Filter ('ProcessId='+$p.Id) -ErrorAction Stop
                if($info.ParentProcessId -eq $script:launchInfo.Pid -and $p.StartTime -ge $script:launchInfo.When.AddSeconds(-2)){
                    [void]$p.Handle # Keep a real handle for reliable exit code after termination.
                    $script:trackedServer=$p
                    if(!$script:applyAttempted){$script:applyAttempted=$true;try{if($applyOnStart.Checked){Set-ServerProfile $p $script:launchInfo.AutoProfile}}catch{Log ('Startup affinity skipped: '+$_.Exception.Message)}}
                    if($script:launchInfo.Armed -and $guardianCheck.Checked){$guardianLabel.Text='Guardian: monitoring verified server process.'}
                }
            }catch{Log ('Guardian process verification unavailable: '+$_.Exception.Message)}
        }
        if(!$script:trackedServer -and ($now-$script:launchInfo.When).TotalSeconds -gt 90){Cancel-Recovery 'No verified child process; automatic recovery unavailable.'}
        return
    }
    if(!$script:trackedServer.HasExited){return}
    if($running){return} # Never restart while wrapper or another server is still present.
    $known=$false;$exitCode=0;try{$exitCode=$script:trackedServer.ExitCode;$known=$true}catch{}
    $decision=Get-RecoveryDecision ($guardianCheck.Checked -and $script:launchInfo.Armed) $script:stopPending $true $known $exitCode $script:recoveryAttempts (Test-LaunchContext)
    $script:trackedServer.Dispose();$script:trackedServer=$null
    Log "Server exit: known=$known, code=$exitCode; Guardian decision: $decision."
    if($decision -eq 'Schedule' -and !$installing){$script:recoveryDue=$now.AddSeconds(30);$guardianLabel.Text='Guardian: abnormal exit; recovery in 30 seconds.'}
    else{Cancel-Recovery ('No automatic restart: '+$decision);if($decision -eq 'Limit'){$guardianCheck.Checked=$false}}
}
function Update-Performance($procs,[string]$cpu,[double]$mem,[string]$ram,[datetime]$now){
    $uptime='--';$aff='--';$maskText='';$p=Get-SelectedServerProcess
    $keys=@($procs|ForEach-Object{try{Get-ProcessKey $_}catch{}});foreach($key in @($script:affinityRecords.Keys)){if($key -notin $keys){$script:affinityRecords.Remove($key)}}
    if($p){try{$uptime=($now-$p.StartTime).ToString('d\.hh\:mm\:ss');$actualMask=$p.ProcessorAffinity.ToInt64();$aff=''+(Get-BitCount $actualMask)+' logical CPUs';$maskText='0x'+$actualMask.ToString('X')}catch{}}
    $perfLive.Text="CPU: $cpu | Working set: $('{0:N2}' -f $mem) GB | Uptime: $uptime`nAffinity: $aff | System RAM: $ram"
    if(!$logCheck.Checked){return}
    if(($now-$script:perfLastWrite).TotalSeconds -lt 5){return};$script:perfLastWrite=$now
    try{
        if(!$script:perfLogPath){$dir=Join-Path $homeDir 'PerformanceLogs';New-Item -ItemType Directory -Path $dir -Force|Out-Null;$script:perfLogPath=Join-Path $dir ('Performance_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'.csv');$script:perfLogSamples=0}
        if($script:perfLogSamples -ge 10000){$logCheck.Checked=$false;Log 'CSV logging stopped at 10,000 samples; enable again to start a new file.';return}
        [pscustomobject]@{Utc=$now.ToUniversalTime().ToString('o');Running=(@($procs).Count -gt 0);CpuPercent=$cpu;WorkingSetGB=$mem.ToString('F3',[Globalization.CultureInfo]::InvariantCulture);SystemRAM=$ram;Uptime=$uptime;Affinity=$aff;AffinityMask=$maskText;SelectedProfile=[string]$profileChoice.SelectedItem}|Export-Csv -LiteralPath $script:perfLogPath -Append -NoTypeInformation -Encoding UTF8
        $script:perfLogSamples++
    }catch{$logCheck.Checked=$false;Log ('CSV logging stopped: '+$_.Exception.Message)}
}
$logCheck.Add_CheckedChanged({if(!$logCheck.Checked){$script:perfLogPath=$null;$script:perfLogSamples=0}})
$guardianCheck.Add_CheckedChanged({if(!$guardianCheck.Checked){Cancel-Recovery 'Disabled'}else{$guardianLabel.Text='Guardian enabled for next Companion launch.'}})
