# Local launch milestone tracking. No game progress estimates, no process writes.
function New-StartupMilestones([datetime]$When,[string]$Install,[int]$Port){
    return @{When=$When;Install=$Install;Port=$Port;Stage=2;Key='';State='Waiting';Changed=$When;Dismissed=$false}
}
function Update-StartupMilestones([hashtable]$State,$Server,[bool]$Running,[bool]$Bound,[bool]$Ready,[bool]$Stopping,[datetime]$Now,[string]$Install,[int]$Port){
    if(!$State){return}
    if($State.State -eq 'Ready'){
        if($Stopping -or !$Running -or !$Server -or $Server.Key -ne $State.Key -or $Install -ne $State.Install -or $Port -ne $State.Port){$State.State='Cancelled';$State.Changed=$Now}
        return
    }
    if($State.State -notin @('Waiting','Unconfirmed')){return}
    $previous=$State.State;$oldStage=$State.Stage
    $age=[Math]::Max(0,($Now-$State.When).TotalSeconds)
    if($Stopping -or $Install -ne $State.Install -or $Port -ne $State.Port){$State.State='Cancelled'}
    elseif(!$Running -and $age -ge 30){$State.State='Exited'}
    else{
        # Wrapper processes, previous launches and ambiguous process identities cannot advance readiness.
        $currentWorker=($Running -and $Server -and $Server.IsWorker -eq $true -and $Server.Start -ge $State.When.AddSeconds(-2))
        if($currentWorker){
            if($State.Key -ne $Server.Key){$State.Key=$Server.Key;$State.Stage=3}
            if($Bound -or $Ready){$State.Stage=[Math]::Max(4,$State.Stage)}
            if($Ready){$State.Stage=5;$State.State='Ready'}
        }elseif($Running -and $State.Key){$State.Key='';$State.Stage=2}
        if($State.State -ne 'Ready' -and $age -ge 180){$State.State='Unconfirmed'}
    }
    if($State.State -ne $previous -or $State.Stage -ne $oldStage){$State.Changed=$Now}
}
function Get-StartupMilestoneText([hashtable]$State,[datetime]$Now){
    if(!$State){return $null}
    $elapsed=[int][Math]::Min(86400,[Math]::Max(0,($Now-$State.When).TotalSeconds))
    $stage=$State.Stage
    $message=switch($stage){
        2{'Offline checks and backup step completed. Launch requested; waiting for the dedicated server worker.'}
        3{'Dedicated server process detected. Waiting for its local Steam query port.'}
        4{'Owned query port observed. Waiting for a verified ICARUS discovery response.'}
        5{'Local ICARUS Steam discovery responded. You can try joining the server.'}
    }
    $title='Starting ICARUS dedicated server'
    switch($State.State){
        'Ready'{$title='Server ready for local discovery'}
        'Exited'{$title='Startup not confirmed';$message='No dedicated server process remains after the startup window. Check the server log before retrying.'}
        'Unconfirmed'{$title='Startup is taking longer than expected';$message+=' Readiness is still unverified. Check the server log and query port. Monitoring continues.'}
        'Cancelled'{$title='Startup monitoring ended';$message='Stop requested or installation context changed. No server action was taken by the monitor.'}
    }
    return [pscustomobject]@{Title=$title;Body=$message;Stage=$stage;Detail=("$stage of 5 milestones observed  |  $elapsed s elapsed");State=$State.State}
}
