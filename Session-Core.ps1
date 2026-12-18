# Read-only current-session metrics. No player history, no shutdown actions.
function Format-SessionDuration($Seconds){
    if($null -eq $Seconds){return 'Unavailable'}
    $n=[double]$Seconds
    if([double]::IsNaN($n) -or [double]::IsInfinity($n) -or $n -lt 0 -or $n -gt 315360000){return 'Unavailable'}
    $t=[TimeSpan]::FromSeconds([Math]::Floor($n))
    if($t.Days -gt 0){return ('{0}d {1:00}h {2:00}m {3:00}s' -f $t.Days,$t.Hours,$t.Minutes,$t.Seconds)}
    return ('{0:00}h {1:00}m {2:00}s' -f $t.Hours,$t.Minutes,$t.Seconds)
}
function Get-SessionServer($Processes,[string]$Install,[datetime]$Now){
    if(!$Install){return $null}
    $prefix=$Install.TrimEnd([char[]]@('\','/'))+'\';$candidates=@()
    foreach($p in @($Processes)){
        try{if($p.Path -and $p.Path.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){$candidates+= $p}}catch{}
    }
    $workers=@($candidates|Where-Object{$_.ProcessName -match '^IcarusServer-Win64-(Shipping|Development|Test)$'})
    if($workers.Count -eq 1){$p=$workers[0]}elseif($workers.Count -eq 0 -and $candidates.Count -eq 1){$p=$candidates[0]}else{return $null}
    try{$start=[datetime]$p.StartTime;$seconds=($Now.ToUniversalTime()-$start.ToUniversalTime()).TotalSeconds;if($seconds -lt 0){return $null};return [pscustomobject]@{Key=('{0}:{1}' -f $p.Id,$start.ToUniversalTime().Ticks);Start=$start;Seconds=$seconds;IsWorker=($p.ProcessName -match '^IcarusServer-Win64-(Shipping|Development|Test)$')}}catch{return $null}
}
function Get-SessionPlayerText($Sample,[datetime]$Now){
    if(!$Sample -or !$Sample.Complete){return 'Connection durations unavailable: player names are incomplete.'}
    $age=($Now-[datetime]$Sample.At).TotalSeconds
    if($age -lt 0 -or $age -gt 75){return 'Sample expired; connection durations unavailable.'}
    if($Sample.Count -eq 0){return 'No players reported in the latest sample.'}
    if(@($Sample.Sessions).Count -ne $Sample.Count){return 'Connection durations unavailable.'}
    return ((@($Sample.Sessions|ForEach-Object{('{0}  |  {1}' -f $_.Name,(Format-SessionDuration $_.Seconds))}) -join "`r`n"))
}
function New-SessionReminderState {return @{Key='';Seen=$false;Misses=0}}
function Update-SessionReminderState([hashtable]$State,[bool]$Enabled,[string]$ServerKey,[string]$GameState){
    # Two consecutive absent samples. Unknown observations reset arming.
    if(!$Enabled -or !$ServerKey -or $GameState -notin @('Present','Absent')){$State.Key='';$State.Seen=$false;$State.Misses=0;return $false}
    if($State.Key -ne $ServerKey){$State.Key=$ServerKey;$State.Seen=$false;$State.Misses=0}
    if($GameState -eq 'Present'){$State.Seen=$true;$State.Misses=0;return $false}
    if(!$State.Seen){return $false}
    $State.Misses++
    if($State.Misses -lt 2){return $false}
    $State.Seen=$false;$State.Misses=0;return $true
}
