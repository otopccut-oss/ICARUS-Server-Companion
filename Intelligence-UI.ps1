# Dashboard-only local advisory presentation. Existing actions remain unchanged.
. (Join-Path $PSScriptRoot 'Intelligence-Core.ps1')
$script:intelligenceNodes=@{};$script:intelligenceRam=-1.0;$script:intelligenceRamAt=[datetime]::MinValue
foreach($prefix in @('Easy','Advanced')){
    foreach($suffix in @('HealthSummary','HealthBody','HealthDiagnostics','HealthBackups','HealthLog')){
        $id=$prefix+$suffix;$node=$script:modernWindow.FindName($id)
        if(!$node){throw "Missing intelligence control: $id"};$script:intelligenceNodes[$id]=$node
    }
    foreach($pair in @(@('HealthDiagnostics','Diagnostics'),@('HealthBackups','Backups / Help'),@('HealthLog','Live log'))){
        $b=$script:intelligenceNodes[$prefix+$pair[0]];$b.Tag=$pair[1]
        $b.Add_Click({param($sender,$e)try{Open-EasyTask ([string]$sender.Tag)}catch{Msg $_.Exception.Message}})
    }
}
function Update-IntelligenceDashboard([double]$RamPercent=-1){
    if($PSBoundParameters.ContainsKey('RamPercent')){$script:intelligenceRam=$RamPercent;$script:intelligenceRamAt=Get-Date}
    elseif(((Get-Date)-$script:intelligenceRamAt).TotalSeconds -le 15){$RamPercent=$script:intelligenceRam}
    if($script:modernPage -cne 'Dashboard'){return}
    $prefix=if($script:companionMode -ceq 'Easy'){'Easy'}else{'Advanced'}
    $disk=$null;$errors=-1;$hints=@();$cpuSeconds=0
    # A missing or stale sample is unknown, not a pass. Never reuse another server's observations.
    if($script:intelligenceAt -and ((Get-Date)-$script:intelligenceAt).TotalSeconds -ge 0 -and ((Get-Date)-$script:intelligenceAt).TotalSeconds -le 120 -and $script:adminContext -ceq ($script:install+'|'+$script:data)){
        $disk=$script:intelligenceDisk;$errors=$script:adminErrorCount;$hints=@($script:intelligenceHints)
        if($script:adminCpuSince){$cpuSeconds=((Get-Date)-$script:adminCpuSince).TotalSeconds}
    }
    $backup='Unknown'
    if($script:dashLastBackup -and $script:dashBackupPath -ceq $script:backups -and ((Get-Date)-$script:dashLastBackup).TotalSeconds -le 90){$backup=$script:dashBackupText}
    $r=Get-IntelligenceReport (Get-EasyLiveChecks) $status.Text $disk $backup ([bool]$script:autoArmed) ([bool]$script:autoOneShot) $errors $hints $RamPercent $cpuSeconds
    $summary=$script:intelligenceNodes[$prefix+'HealthSummary'];$summary.Text=$r.Summary
    $summary.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, $(if($r.Severity -eq 'Warning'){'StatusYellow'}elseif($r.Severity -eq 'OK'){'StatusGreen'}else{'MutedBrush'}))
    $script:intelligenceNodes[$prefix+'HealthBody'].Text=$r.Body
}
