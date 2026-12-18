# DediDeck local Mod Centre. Uses the existing verified transfer engine; no external provider.
function Assert-ModCentreSeparate([string]$First,[string]$Second){
    $a=(Get-SafeTransferPath $First).TrimEnd([char[]]@('\','/'))
    $b=(Get-SafeTransferPath $Second).TrimEnd([char[]]@('\','/'))
    if($a -eq $b -or $a.StartsWith($b+'\',[StringComparison]::OrdinalIgnoreCase) -or $b.StartsWith($a+'\',[StringComparison]::OrdinalIgnoreCase)){
        throw 'Mod Centre folders must be separate and must not contain each other.'
    }
}
function Get-ModCentreInventory([string]$Active,[string]$Disabled){
    Assert-ModCentreSeparate $Active $Disabled
    foreach($pair in @(@('Enabled',$Active),@('Disabled',$Disabled))){
        foreach($f in @(Get-ModInventory $pair[1])){
            [pscustomobject]@{Name=$f.Name;Path=$f.Path;Hash=$f.Hash;Length=$f.Length;State=$pair[0]}
        }
    }
}
function New-ModCentrePlan([string]$Action,[string]$Name,[string]$Source,[string]$Active,[string]$Disabled,[string]$Expected){
    Assert-TransferOffline
    Assert-TransferName $Name 'Mods'
    $Active=Get-SafeTransferPath $Active;$Disabled=Get-SafeTransferPath $Disabled
    $inventory=@(Get-ModCentreInventory $Active $Disabled)
    $source=Get-SafeTransferPath $Source
    if([IO.Path]::GetFileName($source) -ne $Name -or !$Expected -or (Get-TransferHash $source) -ne $Expected){throw 'The mod changed or is no longer available. Refresh and retry.'}
    $enabledPath=Join-Path $Active $Name;$disabledPath=Join-Path $Disabled $Name
    $dest='';$deleteFrom=''
    switch($Action){
        'Import' {
            if($source -eq $enabledPath -or $source -eq $disabledPath -or @($inventory|Where-Object Name -eq $Name).Count){throw 'A mod with this name is already active or disabled. No overwrite performed.'}
            $dest=$Active
        }
        'Enable' {
            if($source -ne $disabledPath){throw 'Select a disabled mod.'}
            $dest=$Active;$deleteFrom=$Disabled
        }
        'Disable' {
            if($source -ne $enabledPath){throw 'Select an enabled mod.'}
            $dest=$Disabled;$deleteFrom=$Active
        }
        'Remove' {
            if($source -eq $enabledPath){$deleteFrom=$Active}elseif($source -eq $disabledPath){$deleteFrom=$Disabled}else{throw 'Select a mod from the server library.'}
        }
        default {throw 'Unknown mod action.'}
    }
    if($dest){
        $existing=Get-TransferHash (Join-Path $dest $Name)
        if($existing -and ($Action -eq 'Import' -or $existing -ne $Expected)){throw 'A different or conflicting mod already exists. No overwrite performed.'}
    }
    [pscustomobject]@{Action=$Action;Name=$Name;Source=$source;Expected=$Expected;Active=$Active;Disabled=$Disabled;Destination=$dest;RemoveFrom=$deleteFrom}
}
function Invoke-ModCentrePlan($Plan,[string]$BackupRoot){
    Assert-TransferOffline
    Assert-ModCentreSeparate $Plan.Active $BackupRoot
    Assert-ModCentreSeparate $Plan.Disabled $BackupRoot
    # Recreate the plan after confirmation. Never trust a stale cached inventory.
    $p=New-ModCentrePlan $Plan.Action $Plan.Name $Plan.Source $Plan.Active $Plan.Disabled $Plan.Expected
    $copies=@()
    if($p.Destination){
        $entry=New-TransferEntry $p.Name $p.Source $p.Destination 'Mods'
        if($entry.New -ne $p.Expected -or ($entry.Old -and $entry.Old -ne $p.Expected) -or ($p.Action -eq 'Import' -and $entry.Old)){throw 'Mod changed since confirmation; no overwrite performed.'}
        if($entry.Old -ne $entry.New){
            $copies+=Invoke-Transfer @($entry) $p.Destination $BackupRoot 'Mods'
        }
        if((Get-TransferHash (Join-Path $p.Destination $p.Name)) -ne $p.Expected){throw 'Destination verification failed. Original retained.'}
    }
    if($p.RemoveFrom){
        # Only remove after verifying the destination. If interrupted, retain the original and/or verified copy.
        try{
            Assert-TransferOffline
            if($p.Destination -and (Get-TransferHash (Join-Path $p.Destination $p.Name)) -ne $p.Expected){throw 'Destination changed; original retained.'}
            $remove=New-TransferEntry $p.Name '' $p.RemoveFrom 'Mods'
            if($remove.Old -ne $p.Expected){throw 'Original changed; no removal performed.'}
            $copies+=Invoke-Transfer @($remove) $p.RemoveFrom $BackupRoot 'Mods'
        }catch{throw ("Mod change could not finish: "+$_.Exception.Message+". Refresh the library. A verified copy may exist in both folders; no conflicting files are overwritten. Recovery: "+$BackupRoot)}
    }
    return $copies
}
