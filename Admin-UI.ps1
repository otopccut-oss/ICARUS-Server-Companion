. (Join-Path $PSScriptRoot 'Admin-Core.ps1')
$script:intelligenceDisk=$null;$script:intelligenceHints=@();$script:intelligenceAt=[datetime]::MinValue
. (Join-Path $PSScriptRoot 'Intelligence-Core.ps1')
$script:adminJob=$null;$script:adminCpuSince=$null;$script:adminHealthAt=[datetime]::MinValue;$script:adminErrorCount=-1;$script:adminIssueCount=-1;$script:adminDisk=-1;$script:adminContext='';$script:adminLastFlags=''
$adminTab=Tab 'Administration'
[void](Label $adminTab 'STEAM BUILD INFORMATION / PUBLIC BRANCH' 18 12 810 30 15 $gold)
[void](Button $adminTab 'Check Steam builds' 18 48 250 {Start-AdminCheck});[void](Button $adminTab 'Update server offline' 282 48 250 {$previous=$script:worker;Start-Install $false;if($script:worker -and ![object]::ReferenceEquals($previous,$script:worker)){$tabs.SelectedTab=$setup}})
$adminBuild=Field $adminTab 'Check Steam builds to compare installed and public server metadata. If unavailable, use Update server offline.' 18 94 810;$adminBuild.Multiline=$true;$adminBuild.ReadOnly=$true;$adminBuild.Height=125;$adminBuild.ScrollBars='Vertical'
[void](Label $adminTab 'ADVANCED SESSION POLICY / OFFLINE ONLY' 18 240 810 30 15 $gold)
[void](Label $adminTab 'No one joins: seconds (-1 = disabled)' 18 278 430 27);$adminJoin=Field $adminTab '-1' 465 278 160
[void](Label $adminTab 'After last player leaves: seconds (-1 = disabled)' 18 314 430 27);$adminEmpty=Field $adminTab '-1' 465 314 160
$adminLaunch=Check $adminTab 'Allow non-admin players to launch prospects' 18 350 790 $false
[void](Label $adminTab 'Deletion stays admin-only. Basic keep-world switch changes both timers when toggled.' 18 385 810 40 10 $muted)
[void](Button $adminTab 'Read saved policy' 18 430 250 {Read-AdminUI});[void](Button $adminTab 'Apply policy offline' 282 430 250 {Save-AdminUI});[void](Button $adminTab 'Preview safe defaults' 546 430 250 {$adminJoin.Text='-1';$adminEmpty.Text='-1';$adminLaunch.Checked=$false})
[void](Button $adminTab 'Export policy profile' 18 476 250 {Export-AdminUI});[void](Button $adminTab 'Import policy preview' 282 476 250 {Import-AdminUI});[void](Button $adminTab 'Validate saved settings' 546 476 250 {Validate-AdminUI})
$adminValidation=Field $adminTab 'Validation checks saved settings, not unsaved edits.' 18 525 810;$adminValidation.Multiline=$true;$adminValidation.ReadOnly=$true;$adminValidation.Height=95;$adminValidation.ScrollBars='Vertical'
[void](Label $adminTab 'SERVER HEALTH / READ-ONLY ADVISORIES' 18 640 810 30 15 $gold)
$adminHealth=Field $adminTab 'Waiting for telemetry.' 18 680 810;$adminHealth.Multiline=$true;$adminHealth.ReadOnly=$true;$adminHealth.Height=170;$adminHealth.ScrollBars='Vertical'
[void](Label $adminTab 'Health thresholds are advisory, not hardware limits. No automatic shutdown.' 18 860 810 35 10 $muted)
$adminTab.AutoScrollMinSize=New-Object Drawing.Size(842,910)
$communityTab=Tab 'Community'
[void](Label $communityTab 'COMMUNITY & FEEDBACK / BETA' 18 12 810 30 15 $gold)
[void](Label $communityTab 'Independent, unofficial community project. All features are free. Public Beta v0.9.1.1 - feedback welcome.' 18 52 810 60 11)
[void](Button $communityTab 'Prepare bug report' 18 124 250 {Make-CommunityReport});[void](Button $communityTab 'Prepare feature suggestion' 282 124 250 {$communityReport.Text="Feature suggestion`r`nWhat would you like to do?`r`nWhat is difficult today?`r`nWhat would improve it?"})
$communityReport=Field $communityTab 'Prepare a report or suggestion, then edit and review it before sharing.' 18 174 810;$communityReport.Multiline=$true;$communityReport.Height=260;$communityReport.ScrollBars='Vertical'
[void](Button $communityTab 'Copy reviewed text' 18 450 250 {if($communityReport.Text){[Windows.Forms.Clipboard]::SetText($communityReport.Text);Msg 'Copied to clipboard. Nothing submitted.'}});[void](Button $communityTab 'Official ICARUS wiki' 282 450 250 {Start-Process 'https://github.com/RocketWerkz/IcarusDedicatedServer/wiki'});[void](Button $communityTab 'Join r/DediDeck' 546 450 250 {Start-Process 'https://www.reddit.com/r/DediDeck/'})
[void](Button $communityTab 'GitHub project' 18 506 250 {Start-Process 'https://github.com/otopccut-oss/ICARUS-Server-Companion'});[void](Button $communityTab 'Report bugs / suggest features' 282 506 250 {Start-Process 'https://github.com/otopccut-oss/ICARUS-Server-Companion/issues'});[void](Button $communityTab 'Community discussions' 546 506 250 {Start-Process 'https://github.com/otopccut-oss/ICARUS-Server-Companion/discussions'})
[void](Label $communityTab 'Review your report before sharing it. Links open your browser; nothing is submitted automatically. No donations required, no advertisements, no subscriptions.' 18 560 810 80 11 $muted)
$communityTab.AutoScrollMinSize=New-Object Drawing.Size(842,660)
function Read-AdminUI {
    $cfg=Get-Settings $script:config
    $adminJoin.Text=if($cfg.ContainsKey('ShutdownIfNotJoinedFor')){[string]$cfg.ShutdownIfNotJoinedFor}else{'300'}
    $adminEmpty.Text=if($cfg.ContainsKey('ShutdownIfEmptyFor')){[string]$cfg.ShutdownIfEmptyFor}else{'300'}
    $adminLaunch.Checked=($cfg.AllowNonAdminsToLaunchProspects -eq 'True')
    $script:adminPolicyPath=$script:config
}
function Save-AdminUI {
    Assert-Idle
    if($script:adminPolicyPath -ne $script:config){throw 'Read saved policy for the current data path first.'}
    if(!(Test-Path -LiteralPath $script:config -PathType Leaf)){throw 'Save basic Settings first.'}
    $policy=New-AdminPolicy $adminJoin.Text $adminEmpty.Text $adminLaunch.Checked
    if(!(Ask 'Apply these session timers and prospect permissions offline? Non-admin deletion remains disabled. Existing passwords and world selection are retained. A private INI backup will be created.')){return}
    Assert-Idle
    $dir=Join-Path $script:backups 'PrivateConfig';New-Item -ItemType Directory -Path $dir -Force|Out-Null
    $dest=Join-Path $dir ('ServerSettings_'+[guid]::NewGuid().ToString('N')+'.ini');[void](Copy-Verified $script:config $dest)
    Set-Settings $script:config $policy
    $keepCheck.Checked=($policy.ShutdownIfEmptyFor -eq '-1.000000');Read-AdminUI
    Log 'Advanced policy saved; private INI backup created.';Msg 'Policy applied. Private configuration backup contains passwords; do not share it.'
}
function Export-AdminUI {
    $p=New-AdminPolicy $adminJoin.Text $adminEmpty.Text $adminLaunch.Checked
    $dialog=New-Object Windows.Forms.SaveFileDialog;$dialog.Filter='Companion policy (*.json)|*.json';$dialog.FileName='Icarus-policy.json';$dialog.OverwritePrompt=$true
    try{if($dialog.ShowDialog() -eq 'OK'){$obj=@{schema=1;kind='IcarusCompanionPolicy';notJoined=$p.ShutdownIfNotJoinedFor;empty=$p.ShutdownIfEmptyFor;allowLaunch=$adminLaunch.Checked};[IO.File]::WriteAllText($dialog.FileName,($obj|ConvertTo-Json));Msg 'Policy exported without passwords, names, paths or addresses.'}}finally{$dialog.Dispose()}
}
function Import-AdminUI {
    $dialog=New-Object Windows.Forms.OpenFileDialog;$dialog.Filter='Companion policy (*.json)|*.json'
    try{if($dialog.ShowDialog() -eq 'OK'){$file=Get-Item -LiteralPath $dialog.FileName;if($file.Length -gt 65536){throw 'Profile is too large.'};$p=Read-AdminPolicy ([IO.File]::ReadAllText($file.FullName)|ConvertFrom-Json);$adminJoin.Text=$p.ShutdownIfNotJoinedFor;$adminEmpty.Text=$p.ShutdownIfEmptyFor;$adminLaunch.Checked=($p.AllowNonAdminsToLaunchProspects -eq 'True');$script:adminPolicyPath=$script:config;Msg 'Preview loaded. Nothing saved until Apply policy offline.'}}finally{$dialog.Dispose()}
}
function Validate-AdminUI {
    $issues=@(Get-AdminValidation (Get-Settings $script:config) $script:worlds $script:savedPorts);$script:adminIssueCount=$issues.Count
    $adminValidation.Text=if($issues.Count){$issues -join "`r`n"}else{'No issues found in supported saved settings. This does not guarantee online connectivity.'}
}
function Start-AdminCheck {
    Assert-Idle
    if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'Close other SteamCMD processes first.'}
    $exe=Join-Path $script:steam 'steamcmd.exe';if(!(Test-Path -LiteralPath $exe -PathType Leaf)){$adminBuild.Text='SteamCMD not found at the applied path. Open Install, apply the correct SteamCMD folder or use Install / Update to download it.';return}
    if(!(Ask 'Contact Steam anonymously to refresh public build metadata? SteamCMD may update itself, but this does not download ICARUS or change server files.')){return}
    Assert-Idle
    if(Get-Process steamcmd -ErrorAction SilentlyContinue){throw 'Another SteamCMD process started. Retry after it exits.'}
    $script:adminBuildContext=$script:install+'|'+$script:steam
    $clientRoot=$clientInstallField.Text
    $script:adminJob=Start-Job -ArgumentList $PSScriptRoot,$exe,$script:install,$clientRoot -ScriptBlock {
        param($root,$exe,$install,$clientRoot)
        $ErrorActionPreference='Stop';. (Join-Path $root 'Admin-Core.ps1')
        $tmp=Join-Path ([IO.Path]::GetTempPath()) ('IcarusBuild_'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Path $tmp|Out-Null
        $process=$null;$installed=$null;$client=$null;$public=$null;$why=''
        try{
            try{$installed=Get-InstalledBuild $install '2089300'}catch{}
            try{$client=Get-InstalledBuild $clientRoot '1149460'}catch{}
            $stdout=Join-Path $tmp 'out.txt';$stderr=Join-Path $tmp 'err.txt'
            $process=Start-Process -FilePath $exe -ArgumentList '+login anonymous +app_info_update 1 +app_info_print 2089300 +quit' -WorkingDirectory (Split-Path -Parent $exe) -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
            $timeout=!$process.WaitForExit(120000)
            if($timeout){try{$process.Kill();[void]$process.WaitForExit(5000)}catch{}}
            $raw='';$err=''
            if((Test-Path -LiteralPath $stdout -PathType Leaf) -and (Get-Item -LiteralPath $stdout).Length -le 8MB){$raw=[IO.File]::ReadAllText($stdout)}
            if((Test-Path -LiteralPath $stderr -PathType Leaf) -and (Get-Item -LiteralPath $stderr).Length -le 1MB){$err=[IO.File]::ReadAllText($stderr)}
            $exitCode=if(!$timeout){$process.ExitCode}else{-1}
            if(!$timeout -and $exitCode -eq 0){$public=Get-PublicBuild $raw}
            if(!$public){$why=Get-SteamMetadataDiagnostic $raw $err $exitCode $timeout}
        }catch{$why='Could not start or read SteamCMD metadata. Verify the applied SteamCMD path and folder access; retry.'}
        finally{if($process){$process.Dispose()};Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
        [pscustomobject]@{Installed=$installed;Public=$public;Client=$client;Diagnostic=$why}
    }
    $adminBuild.Text='Checking Steam metadata in background. Server start and offline maintenance are paused until completion.'
}
function Update-Admin([bool]$Running,[bool]$Valid,[double]$Cpu,[double]$Memory,[datetime]$Now){
    if($script:adminJob -and $script:adminJob.State -in @('Completed','Failed','Stopped')){
        $job=$script:adminJob;$script:adminJob=$null
        try{
            $r=Receive-Job $job -ErrorAction Stop
            if(!$r -or $job.State -ne 'Completed'){throw 'No build result.'}
            if($script:adminBuildContext -ne ($script:install+'|'+$script:steam)){$adminBuild.Text='Installation paths changed while checking. Apply paths and check again.'}
            else{$adminBuild.Text=Get-SteamBuildSummary $r;Log $(if($r.Public){'Steam public server build metadata received.'}else{'Steam public build unknown: '+$r.Diagnostic})}
        }catch{$adminBuild.Text='Steam metadata worker did not complete. Retry or use Update server offline. No server update was performed.';Log 'Steam metadata worker did not complete.'}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
    }
    $context=$script:install+'|'+$script:data
    if($context -ne $script:adminContext){$script:adminContext=$context;$script:intelligenceDisk=$null;$script:intelligenceHints=@();$script:intelligenceAt=[datetime]::MinValue;$script:adminCpuSince=$null;$script:adminHealthAt=[datetime]::MinValue;$script:adminIssueCount=-1;$script:adminErrorCount=-1;$script:adminDisk=-1;Read-AdminUI}
    if($Running -and $Valid -and $Cpu -ge 85){if(!$script:adminCpuSince){$script:adminCpuSince=$Now}}else{$script:adminCpuSince=$null}
    if(($Now-$script:adminHealthAt).TotalSeconds -ge 60){
        $script:adminHealthAt=$Now;$script:adminDisk=-1;$script:adminErrorCount=-1;$script:intelligenceHints=@();$script:intelligenceDisk=Get-IntelligenceDiskSnapshot @($script:install,$script:data,$script:backups);$script:intelligenceAt=$Now
        foreach($volume in @($script:intelligenceDisk.Volumes)){if($script:adminDisk -lt 0 -or $volume.FreeGiB -lt $script:adminDisk){$script:adminDisk=$volume.FreeGiB}}
        try{$f=Get-ChildItem -LiteralPath (Join-Path $script:data 'Saved\Logs') -File -Filter '*.log' -ErrorAction SilentlyContinue|Where-Object{!($_.Attributes -band [IO.FileAttributes]::ReparsePoint)}|Sort-Object LastWriteTime -Descending|Select-Object -First 1;if($f){$tail=Get-BoundedLogTail $f.FullName;if(![string]::IsNullOrWhiteSpace($tail)){$script:adminErrorCount=@($tail -split '\r?\n'|Where-Object{$_ -match '(?i)\b(?:error\s*:|fatal\s+error|fatal\s*:)' }).Count;$script:intelligenceHints=@(Get-IntelligenceLogHints $tail)}}}catch{}
    }
    $seconds=if($script:adminCpuSince){($Now-$script:adminCpuSince).TotalSeconds}else{0}
    $flags=@(Get-AdminHealthFlags $Running $seconds $Memory $script:adminDisk $script:adminErrorCount)
    $disk=if($script:adminDisk -ge 0){'{0:N1} GiB' -f $script:adminDisk}else{'Unknown'}
    $errors=if($script:adminErrorCount -ge 0){[string]$script:adminErrorCount}else{'Unknown'}
    $adminHealth.Text="Minimum free space on selected volumes: $disk`r`nError lines in bounded recent log tail: $errors`r`n"+$(if($flags.Count){$flags -join "`r`n"}else{'No configured advisory threshold reached.'})
    $key=$flags -join '|';if($key -ne $script:adminLastFlags){if($key){Log ('Health advisory: '+($flags -join ' '))};$script:adminLastFlags=$key}
}
function Make-CommunityReport {
    $running=@(Get-ServerProcesses).Count -gt 0;$installed=Test-Path -LiteralPath $script:exe -PathType Leaf
    $build=Get-InstalledBuild $script:install '2089300';$playit=@(Get-Process '*playit*' -ErrorAction SilentlyContinue).Count -gt 0
    $issues=@(Get-AdminValidation (Get-Settings $script:config) $script:worlds $script:savedPorts).Count
    $communityReport.Text=New-CommunityReport $running ([Environment]::ProcessorCount) $installed $build $playit $script:adminErrorCount $issues
}
