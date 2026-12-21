# Explicit, non-destructive mod copy directions and reviewed server enable/disable changes.
function Get-SimpleServerRows([string]$Active,[string]$Disabled){
    $rows=@(Get-ModCentreInventory $Active $Disabled)
    $seen=@{}
    foreach($r in $rows){
        Assert-ModProfileName $r.Name
        if($seen.ContainsKey($r.Name)){throw "Conflicting active and disabled copies: $($r.Name). Review the folders or restore a backup before changing mods."}
        $seen[$r.Name]=$true
        [pscustomobject]@{Name=$r.Name;Path=$r.Path;Hash=$r.Hash;Length=$r.Length;State=$r.State;Enabled=($r.State -eq 'Enabled')}
    }
}
function New-SimpleModCopyPlan($Sources,[string]$Active,[string]$Disabled,[string]$Client,[string]$Target,[bool]$SkipDisabled=$false){
    Assert-TransferOffline
    if($Target -notin @('Server','Game','Both')){throw 'Choose server, game or both.'}
    $toServer=$Target -in @('Server','Both');$toGame=$Target -in @('Game','Both')
    $server=@{};$groups=@();$rows=@();$entriesByPath=@{}
    if($toServer){
        $Active=Get-SafeTransferPath $Active;$Disabled=Get-SafeTransferPath $Disabled
        foreach($r in @(Get-SimpleServerRows $Active $Disabled)){$server[$r.Name]=$r}
    }
    if($toGame){
        $Client=Get-SafeTransferPath $Client
        if($Active){Assert-ModCentreSeparate $Active $Client}
        if($Disabled){Assert-ModCentreSeparate $Disabled $Client}
        [void]@(Get-ModInventory $Client)
    }
    $seen=@{};$inputRows=@($Sources)
    if(!$inputRows.Count){throw 'There are no source PAK files to copy.'}
    if($inputRows.Count -gt 500){throw 'Too many PAK files in one copy. Select smaller groups.'}
    foreach($f in $inputRows){
        Assert-ModProfileName $f.Name
        if($seen.ContainsKey($f.Name)){throw "Duplicate source PAK name: $($f.Name). Select one version."};$seen[$f.Name]=$true
        $source=Get-SafeTransferPath $f.Path
        if([IO.Path]::GetFileName($source) -ne $f.Name -or !$f.Hash -or (Get-TransferHash $source) -ne $f.Hash){throw "Source changed or is missing: $($f.Name)."}
        $destinations=@()
        if($toServer){
            $old=$server[$f.Name]
            if($old -and !$old.Enabled -and $SkipDisabled){
                $rows+=[pscustomobject]@{Name=$f.Name;Location='Server';Action='Keep disabled'}
            }else{
                $dst=if($old -and !$old.Enabled){$Disabled}else{$Active}
                $location=if($old -and !$old.Enabled){'Server (disabled)'}else{'Server (enabled)'}
                $destinations+= [pscustomobject]@{Path=$dst;Location=$location}
            }
        }
        if($toGame){$destinations+=[pscustomobject]@{Path=$Client;Location='Game / single player'}}
        foreach($dest in $destinations){
            $entry=New-TransferEntry $f.Name $source $dest.Path 'Mods'
            if($entry.New -ne $f.Hash){throw 'Source fingerprint changed.'}
            if(!$entriesByPath.ContainsKey($dest.Path)){$entriesByPath[$dest.Path]=@()}
            $entriesByPath[$dest.Path]+=$entry
            $rows+=[pscustomobject]@{Name=$f.Name;Location=$dest.Location;Action=$entry.Action}
        }
    }
    foreach($path in @($entriesByPath.Keys|Sort-Object)){
        $groups+=[pscustomobject]@{Destination=$path;Entries=@($entriesByPath[$path])}
    }
    $changeCount=@($rows|Where-Object Action -in @('Add','Replace')).Count
    [pscustomobject]@{Target=$Target;Rows=$rows;Groups=$groups;Changes=$changeCount}
}
function Invoke-SimpleModCopyPlan($Sources,[string]$Active,[string]$Disabled,[string]$Client,[string]$Target,[bool]$SkipDisabled,$Preview,[string]$BackupRoot){
    Assert-TransferOffline
    $fresh=New-SimpleModCopyPlan $Sources $Active $Disabled $Client $Target $SkipDisabled
    if(($fresh|ConvertTo-Json -Depth 7 -Compress) -cne ($Preview|ConvertTo-Json -Depth 7 -Compress)){throw 'A source or destination changed since review. Compare again.'}
    $completed=@()
    # Validate all destination plans before changing any folder.
    foreach($g in $fresh.Groups){
        Assert-ModCentreSeparate $g.Destination $BackupRoot
        Assert-TransferPlan $g.Entries $g.Destination 'Mods'
    }
    try{
        foreach($g in $fresh.Groups){
            Assert-TransferOffline
            $b=Invoke-Transfer $g.Entries $g.Destination $BackupRoot 'Mods'
            if($b){$completed+=$b}
        }
    }catch{
        if($completed.Count){throw ("Copy stopped after a completed destination. Review the backup(s) before retrying: "+($completed -join '; ')+". "+$_.Exception.Message)}
        throw
    }
    return $completed
}
function New-SimpleTogglePlan($Requested,[string]$Active,[string]$Disabled){
    Assert-TransferOffline
    $current=@{};foreach($r in @(Get-SimpleServerRows $Active $Disabled)){$current[$r.Name]=$r}
    $seen=@{}
    foreach($r in @($Requested)){
        if(!$r){continue}
        Assert-ModProfileName $r.Name
        if($seen.ContainsKey($r.Name)){throw 'Duplicate mod in enable/disable request.'};$seen[$r.Name]=$true
        $now=$current[$r.Name]
        if(!$now -or $now.Hash -ne $r.Hash -or $now.State -ne $r.State){throw "Mod changed since review: $($r.Name). Refresh and try again."}
        if($r.Enabled -eq $now.Enabled){continue}
        $action=if($r.Enabled){'Enable'}else{'Disable'}
        New-ModCentrePlan $action $r.Name $now.Path $Active $Disabled $now.Hash
    }
}
function Invoke-SimpleTogglePlan($Requested,[string]$Active,[string]$Disabled,$Preview,[string]$BackupRoot){
    $fresh=@(New-SimpleTogglePlan $Requested $Active $Disabled)
    if(($fresh|ConvertTo-Json -Depth 6 -Compress) -cne ($Preview|ConvertTo-Json -Depth 6 -Compress)){throw 'Mod selections changed after review.'}
    $completed=@()
    try{foreach($p in $fresh){$completed+=@(Invoke-ModCentrePlan $p $BackupRoot)}}
    catch{throw ("Enable/disable stopped. Review active and disabled folders and recovery manifests before retrying. Completed backups: "+($completed -join '; ')+". "+$_.Exception.Message)}
    return $completed
}
