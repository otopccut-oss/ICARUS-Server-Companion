# Portable ICARUS mod profiles: metadata only. No remote commands, paths, credentials, or mod binaries.
$script:modProfileMaxFiles=500
$script:modProfileMaxBytes=1MB
function Assert-ModProfileName([string]$Name){
    Assert-TransferName $Name 'Mods'
    if($Name.Length -gt 180 -or $Name -ne $Name.Trim() -or [IO.Path]::GetFileNameWithoutExtension($Name).TrimEnd([char[]]@(' ','.')) -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){throw 'Unsafe mod profile filename.'}
}
function Test-ModProfileInteger($Value){return ($Value -is [int] -or $Value -is [long])}
function Assert-ModProfileFields($Object,[string[]]$Allowed){
    if($null -eq $Object -or $Object -isnot [pscustomobject]){throw 'Invalid mod profile object.'}
    foreach($p in $Object.PSObject.Properties){if($p.Name -cnotin $Allowed){throw 'Unsupported field in mod profile.'}}
}
function ConvertTo-ValidatedModProfile($Profile){
    Assert-ModProfileFields $Profile @('Schema','Game','Mods')
    if(!(Test-ModProfileInteger $Profile.Schema) -or $Profile.Schema -ne 1 -or $Profile.Game -cne 'icarus' -or $Profile.Mods -isnot [array] -or $Profile.Mods.Count -gt $script:modProfileMaxFiles){throw 'Unsupported mod profile format or game.'}
    $seen=@{}
    $rows=@(foreach($m in $Profile.Mods){
        Assert-ModProfileFields $m @('Name','SHA256','Bytes','NexusModId','NexusFileId')
        if($m.Name -isnot [string] -or $m.SHA256 -isnot [string] -or $m.SHA256 -notmatch '^[0-9a-fA-F]{64}$' -or !(Test-ModProfileInteger $m.Bytes) -or $m.Bytes -le 0){throw 'Invalid mod fingerprint or size.'}
        Assert-ModProfileName $m.Name
        if($seen.ContainsKey($m.Name)){throw 'Duplicate mod name in profile.'};$seen[$m.Name]=$true
        $modId=$null;$fileId=$null
        if($null -ne $m.NexusModId -or $null -ne $m.NexusFileId){
            if(!(Test-ModProfileInteger $m.NexusModId) -or !(Test-ModProfileInteger $m.NexusFileId) -or $m.NexusModId -lt 1 -or $m.NexusModId -gt [int]::MaxValue -or $m.NexusFileId -lt 1 -or $m.NexusFileId -gt [int]::MaxValue){throw 'Invalid optional Nexus mod/file reference.'}
            $modId=[long]$m.NexusModId;$fileId=[long]$m.NexusFileId
        }
        [pscustomobject][ordered]@{Name=$m.Name;SHA256=$m.SHA256.ToUpperInvariant();Bytes=[long]$m.Bytes;NexusModId=$modId;NexusFileId=$fileId}
    })
    return [pscustomobject][ordered]@{Schema=1;Game='icarus';Mods=@($rows|Sort-Object Name)}
}
function Read-ModProfile([string]$Path){
    $p=Get-SafeTransferPath $Path
    if([IO.Path]::GetExtension($p) -ne '.json' -or !(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-Item -LiteralPath $p).Length -gt $script:modProfileMaxBytes){throw 'Choose a valid mod profile JSON file (up to 1 MiB).'}
    $json=Get-Content -LiteralPath $p -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    return (ConvertTo-ValidatedModProfile $json)
}
function New-ModProfile([string]$Folder,$Receipts=@()){
    Assert-TransferOffline
    $inventory=@(Get-ModInventory $Folder)
    if($inventory.Count -gt $script:modProfileMaxFiles){throw 'Too many mods for one profile.'}
    $mods=@(foreach($f in $inventory){
        Assert-ModProfileName $f.Name
        $modId=$null;$fileId=$null
        # Only link an unambiguous receipt with the same filename and bytes. No account data is copied.
        $links=@($Receipts|Where-Object {$_ -and $_.Name -eq $f.Name -and $_.Hash -eq $f.Hash -and $_.ModId -gt 0 -and $_.FileId -gt 0}|ForEach-Object {"$($_.ModId):$($_.FileId)"}|Sort-Object -Unique)
        if($links.Count -eq 1){$pair=$links[0].Split(':');$modId=[long]$pair[0];$fileId=[long]$pair[1]}
        [pscustomobject]@{Name=$f.Name;SHA256=$f.Hash;Bytes=[long]$f.Length;NexusModId=$modId;NexusFileId=$fileId}
    })
    return (ConvertTo-ValidatedModProfile ([pscustomobject]@{Schema=1;Game='icarus';Mods=$mods}))
}
function Save-ModProfile($Profile,[string]$Path){
    $p=Get-SafeTransferPath $Path
    if([IO.Path]::GetExtension($p) -ne '.json' -or (Test-Path -LiteralPath $p)){throw 'Choose a new .json profile filename. Existing files are not overwritten.'}
    $valid=ConvertTo-ValidatedModProfile $Profile
    $json=$valid|ConvertTo-Json -Depth 5
    if([Text.Encoding]::UTF8.GetByteCount($json) -gt $script:modProfileMaxBytes){throw 'Profile exceeds the size limit.'}
    $tmp=$p+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllText($tmp,$json,[Text.UTF8Encoding]::new($false))
        [IO.File]::Move($tmp,$p)
        return $p
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}
function Get-ModProfileClientFolder([string]$Install){
    if([string]::IsNullOrWhiteSpace($Install)){throw 'Select the normal ICARUS game installation first.'}
    $root=Get-SafeTransferPath $Install
    if((Test-Path -LiteralPath (Join-Path $root 'IcarusServer.exe')) -or (Test-Path -LiteralPath (Join-Path $root 'Icarus\Binaries\Win64\IcarusServer-Win64-Shipping.exe'))){throw 'Select the normal ICARUS client, not a dedicated server.'}
    $launcher=Get-SafeTransferPath (Join-Path $root 'Icarus.exe')
    $shipping=Get-SafeTransferPath (Join-Path $root 'Icarus\Binaries\Win64\Icarus-Win64-Shipping.exe')
    if(!(Test-Path -LiteralPath $launcher -PathType Leaf) -and !(Test-Path -LiteralPath $shipping -PathType Leaf)){throw 'ICARUS client executable not found. Select the Steam game installation root.'}
    $paks=Get-SafeTransferPath (Join-Path $root 'Icarus\Content\Paks')
    if(!(Test-Path -LiteralPath $paks -PathType Container)){throw 'ICARUS Paks folder not found.'}
    return (Get-SafeTransferPath (Join-Path $paks 'mods'))
}
function Find-ModProfileSource($Mod,[string]$SourceFolder,$Receipts,[string]$Destination){
    $paths=@()
    if($SourceFolder){$paths+=Join-Path $SourceFolder $Mod.Name}
    foreach($r in @($Receipts|Where-Object {$_ -and $_.Name -eq $Mod.Name -and $_.Hash -eq $Mod.SHA256})){if($r.Path){$paths+=[string]$r.Path}}
    foreach($p in $paths){
        try{
            $p=Get-SafeTransferPath $p
            if($p -eq (Join-Path $Destination $Mod.Name) -or !(Test-Path -LiteralPath $p -PathType Leaf)){continue}
            if([IO.Path]::GetFileName($p) -ne $Mod.Name -or (Get-Item -LiteralPath $p).Length -ne $Mod.Bytes){continue}
            if((Get-TransferHash $p) -eq $Mod.SHA256){return $p}
        }catch{continue}
    }
    return $null
}
function New-ModProfilePlan($Profile,[string]$Install,[string]$SourceFolder,$Receipts=@(),[bool]$Exact=$false){
    Assert-TransferOffline
    $p=ConvertTo-ValidatedModProfile $Profile
    $dst=Get-ModProfileClientFolder $Install
    if($SourceFolder){
        $SourceFolder=Get-SafeTransferPath $SourceFolder
        if(!(Test-Path -LiteralPath $SourceFolder -PathType Container) -or $SourceFolder -eq $dst){throw 'Choose a separate folder containing trusted source .pak files.'}
    }
    if($Exact -and !$p.Mods.Count){throw 'An empty profile cannot automatically clear client mods. Review them manually.'}
    $inventory=@(Get-ModInventory $dst)
    if($inventory.Count -gt $script:modProfileMaxFiles){throw 'Too many client PAKs for this profile checker. Review the installation manually.'}
    $current=@{};foreach($f in $inventory){$current[$f.Name]=$f}
    $rows=@();$entries=@();$unresolved=0;$extras=0;$matches=0
    foreach($m in $p.Mods){
        $f=$current[$m.Name];$old=if($f){$f.Hash}else{$null};$state='';$source=''
        if($f -and $f.Hash -eq $m.SHA256 -and $f.Length -eq $m.Bytes){
            $state='Match';$matches++
        }else{
            if($f -and $f.Hash -eq $m.SHA256){throw 'Profile size conflicts with matching file hash. Obtain a new profile.'}
            $source=Find-ModProfileSource $m $SourceFolder $Receipts $dst
            if($source){$state=if($f){'Replace ready'}else{'Add ready'}}
            else{$state=if($f){'Different version - needs file'}else{'Missing - needs file'};$unresolved++}
        }
        $rows+=[pscustomobject]@{Name=$m.Name;State=$state;Expected=$m.SHA256;NexusModId=$m.NexusModId;NexusFileId=$m.NexusFileId;Bytes=$m.Bytes}
        if($state -eq 'Match'){$entries+=[pscustomobject]@{Name=$m.Name;Source='';Old=$old;New=$old;Action='Identical'}}
        elseif($source){$entries+=[pscustomobject]@{Name=$m.Name;Source=$source;Old=$old;New=$m.SHA256;Action=$(if($f){'Replace'}else{'Add'})}}
        [void]$current.Remove($m.Name)
    }
    foreach($f in @($current.Values|Sort-Object Name)){
        $extras++
        $rows+=[pscustomobject]@{Name=$f.Name;State=$(if($Exact){'Extra - remove with backup'}else{'Extra - keep'});Expected='';NexusModId=$null;NexusFileId=$null;Bytes=$f.Length}
        $entries+=[pscustomobject]@{Name=$f.Name;Source='';Old=$f.Hash;New=$(if($Exact){$null}else{$f.Hash});Action=$(if($Exact){'Remove'}else{'Keep extra'})}
    }
    $changes=@($entries|Where-Object {$_.Old -ne $_.New})
    return [pscustomobject]@{Destination=$dst;Rows=$rows;Entries=$entries;MissingSources=$unresolved;Extras=$extras;Matches=$matches;Required=$p.Mods.Count;Changes=$changes.Count;Exact=$Exact;AllMatch=($matches -eq $p.Mods.Count -and !$extras);CanApply=(!$unresolved -and $changes.Count -gt 0)}
}
function Invoke-ModProfilePlan($Profile,[string]$Install,[string]$SourceFolder,$Receipts,[bool]$Exact,$Preview,[string]$BackupRoot){
    Assert-TransferOffline
    $fresh=New-ModProfilePlan $Profile $Install $SourceFolder $Receipts $Exact
    if(!$fresh.CanApply -or ($fresh|ConvertTo-Json -Depth 6 -Compress) -cne ($Preview|ConvertTo-Json -Depth 6 -Compress)){throw 'Profile, source or client files changed since preview. Compare again.'}
    Assert-ModCentreSeparate $fresh.Destination $BackupRoot
    # Existing verified transfer engine backs up and stages every changed file before committing.
    return (Invoke-Transfer $fresh.Entries $fresh.Destination $BackupRoot 'Mods')
}
function New-ModProfileRestorePlan([string]$Manifest,[string]$Install,[string]$BackupRoot){
    Assert-TransferOffline
    $dst=Get-ModProfileClientFolder $Install
    $manifest=Get-SafeTransferPath $Manifest;$root=(Get-SafeTransferPath $BackupRoot).TrimEnd([char[]]@('\','/'))
    if(!$manifest.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($manifest) -ne 'transfer.json' -or (Get-Item -LiteralPath $manifest -ErrorAction Stop).Length -gt 1MB){throw 'Select a completed client transfer backup in the DediDeck client backup folder.'}
    $m=Get-Content -LiteralPath $manifest -Raw -Encoding UTF8|ConvertFrom-Json
    if($m.Schema -ne 1 -or $m.Kind -ne 'Mods' -or $m.Destination -ne $dst -or !$m.Files -or @($m.Files).Count -gt (2*$script:modProfileMaxFiles)){throw 'Backup does not match this client.'
    }
    foreach($e in $m.Files){
        Assert-ModProfileName $e.Name
        if($e.After -and $e.After -notmatch '^[0-9a-fA-F]{64}$'){throw 'Invalid backup fingerprint.'}
        if((Get-TransferHash (Join-Path $dst $e.Name)) -ne $e.After){throw 'Client changed after this backup. Automatic restore refused to avoid overwriting newer changes.'}
    }
    return @(Get-TransferRestorePlan $manifest $dst 'Mods')
}
