# Loaded after Network-UI; uses existing WinForms helpers and applied paths.
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
function Transfer-Ready {Assert-Idle;Assert-TransferOffline}
function Transfer-Backups {Join-Path $script:backups 'Transfers'}
function With-TransferCursor([scriptblock]$Action){$form.UseWaitCursor=$true;try{& $Action}finally{$form.UseWaitCursor=$false}}
function Get-LocalAccounts {
    $root=Join-Path $env:LOCALAPPDATA 'Icarus\Saved\PlayerData'
    @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue|Where-Object {$_.Name -match '^\d{17}$' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'Prospects') -PathType Container)}|Sort-Object Name)
}
function Refresh-Accounts {
    $old=[string]$accountBox.SelectedItem;$accountBox.Items.Clear()
    foreach($a in (Get-LocalAccounts)){[void]$accountBox.Items.Add($a.Name)}
    if($old -and $accountBox.Items.Contains($old)){$accountBox.SelectedItem=$old}elseif($accountBox.Items.Count -eq 1){$accountBox.SelectedIndex=0}
}
function Get-SelectedAccountPath {
    $id=[string]$accountBox.SelectedItem
    $a=@(Get-LocalAccounts|Where-Object {$_.Name -eq $id})
    if($a.Count -ne 1){throw 'Select your Steam account from the local account list. Open ICARUS once if no account is listed.'}
    Get-SafeTransferPath (Join-Path $a[0].FullName 'Prospects')
}
function Get-WorldSelection([bool]$ToServer){
    if($ToServer){if($clientList.SelectedIndex -lt 0){throw 'Select a local prospect first.'};$f=$script:clientFiles[$clientList.SelectedIndex];$allowed=@(Get-LocalAccounts|ForEach-Object {Join-Path $_.FullName 'Prospects'});if($f.DirectoryName -notin $allowed){throw 'Select a prospect under a detected Steam account.'};$dest=$script:worlds}
    else{if($serverList.SelectedIndex -lt 0){throw 'Select a server prospect first.'};$f=$script:serverFiles[$serverList.SelectedIndex];$dest=Get-SelectedAccountPath}
    [pscustomobject]@{Source=$f.FullName;Name=$f.Name;Destination=$dest}
}
function World-Details([string]$Path){
    if(!(Test-Path -LiteralPath $Path -PathType Leaf)){return "Missing: $Path"}
    $f=Get-Item -LiteralPath $Path
    return "$($f.FullName)`r`n$($f.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')) | $($f.Length) bytes`r`nSHA256: $(Get-TransferHash $Path)"
}
function Show-WorldTransfer([bool]$ToServer,[bool]$CompareOnly){
    Transfer-Ready
    $s=Get-WorldSelection $ToServer
    $entry=New-TransferEntry $s.Name $s.Source $s.Destination 'World'
    $target=Join-Path $s.Destination $s.Name
    $info="SOURCE (kept unchanged):`r`n$(World-Details $s.Source)`r`n`r`nDESTINATION:`r`n$(World-Details $target)`r`n`r`nResult: $($entry.Action). This copies the whole prospect, not a merge. Character profiles and backup history are not transferred."
    if($CompareOnly -or $entry.Action -eq 'Identical'){Msg $info;return}
    if(!(Ask ($info+"`r`n`r`nProceed? The current destination will be backed up first."))){return}
    Transfer-Ready
    $b=With-TransferCursor {Invoke-Transfer @($entry) $s.Destination (Transfer-Backups) 'World'}
    Refresh-Worlds;Refresh-Accounts;Log ('World transferred: '+$s.Name+' | Backup: '+$b)
    Msg "World transfer verified. Source unchanged.`r`nBackup: $b`r`nCheck the world in-game. Select it in Settings if needed."
}
function Pick-TransferManifest {
    $d=New-Object Windows.Forms.OpenFileDialog;$d.Filter='Transfer manifest (transfer.json)|transfer.json'
    try{$root=Transfer-Backups;if(Test-Path -LiteralPath $root){$d.InitialDirectory=$root};if($d.ShowDialog() -eq 'OK'){return $d.FileName}}finally{$d.Dispose()}
}
function Restore-Transfer([string]$Kind,[string]$Destination){
    Transfer-Ready;$manifest=Pick-TransferManifest;if(!$manifest){return}
    $plan=@(Get-TransferRestorePlan $manifest $Destination $Kind)
    $changes=@($plan|Where-Object {$_.Old -ne $_.New})
    if(!$changes.Count){Msg 'Already matches the selected backup.';return}
    $preview=($changes|ForEach-Object {"$($_.Action): $($_.Name)"}) -join "`r`n"
    if(!(Ask "Restore previous files to $Destination?`r`n`r`n$preview`r`n`r`nThis replaces current progress/mods for the listed files and creates a fresh backup first.")){return}
    Transfer-Ready;if($Kind -eq 'Mods'){[void](Backup)};$b=With-TransferCursor {Invoke-Transfer $plan $Destination (Transfer-Backups) $Kind}
    Refresh-Worlds;Refresh-Accounts;if($Kind -eq 'Mods'){Reset-ModCentre};Log ('Transfer restored; new backup: '+$b);Msg "Restore verified. New backup: $b"
}
function Get-ClientMods {
    $client=Get-ModProfileClientFolder $clientInstallField.Text.Trim()
    Assert-ModCentreSeparate $client (Get-ServerMods)
    Assert-ModCentreSeparate $client (Get-DisabledModsFolder)
    return $client
}
function Get-ServerMods {
    if(!(Test-Path -LiteralPath $script:exe -PathType Leaf)){throw 'Apply a valid server installation path first.'}
    $p=Join-Path $script:install 'Icarus\Content\Paks';if(!(Test-Path -LiteralPath $p -PathType Container)){throw 'Server Paks folder missing.'}
    Get-SafeTransferPath (Join-Path $p 'mods')
}
function Detect-ClientMods {
    $matches=@(Find-ClientInstall)
    if($matches.Count -eq 1){$clientInstallField.Text=$matches[0];$modReport.Text='Game detected. Click Compare mods.'}
    elseif($matches.Count -gt 1){$modReport.Text="Multiple installations detected. Browse to the correct game root:`r`n"+($matches -join "`r`n")}
    else{$modReport.Text='Game not automatically detected. Steam > ICARUS > Properties > Installed Files > Browse. Select that folder here.'}
}
function Sync-Mods([bool]$Apply){
    Invoke-SimpleDirectionalCopy $true $Apply
}
function Save-ModZip {
    Transfer-Ready;$folder=Get-ServerMods
    if(!(Ask 'Export the installed server .pak files only? Share mods only if their authors permit redistribution. No worlds, profiles or passwords are included.')){return}
    $d=New-Object Windows.Forms.SaveFileDialog;$d.Filter='ZIP archive (*.zip)|*.zip';$d.FileName='ICARUS_Server_Mods.zip';$d.OverwritePrompt=$true
    try{if($d.ShowDialog() -eq 'OK'){$p=With-TransferCursor {Export-ModPack $folder $d.FileName};Log ('Verified mod ZIP: '+$p);Msg "Verified mod pack: $p`r`nFriends extract the .pak files into their own Icarus\Content\Paks\mods folder after closing the game."}}finally{$d.Dispose()}
}
# World controls, in the lower part of the existing Worlds tab.
[void](Label $worldTab 'Local account for server-to-local transfers:' 18 288 345 24 10 $muted)
$accountBox=New-Object Windows.Forms.ComboBox;$accountBox.DropDownStyle='DropDownList';$accountBox.SetBounds(365,285,250,28);$accountBox.BackColor=$panel;$accountBox.ForeColor=$ink;$worldTab.Controls.Add($accountBox)
[void](Button $worldTab 'Compare local save > server' 18 321 196 {Show-WorldTransfer $true $true})
[void](Button $worldTab 'Copy local save > server' 222 321 196 {Show-WorldTransfer $true $false})
[void](Button $worldTab 'Compare server > local save' 438 321 196 {Show-WorldTransfer $false $true})
[void](Button $worldTab 'Copy server > local save' 640 321 190 {Show-WorldTransfer $false $false})
[void](Button $worldTab 'Import JSON (no replace)' 18 365 196 {$dlg=New-Object Windows.Forms.OpenFileDialog;$dlg.Filter='Prospect JSON (*.json)|*.json';try{if($dlg.ShowDialog() -eq 'OK'){Import-World (Get-Item -LiteralPath $dlg.FileName)}}finally{$dlg.Dispose()}})
[void](Button $worldTab 'Refresh lists' 222 365 196 {Refresh-Worlds;Refresh-Accounts})
[void](Button $worldTab 'Select for next start' 438 365 196 {if($serverList.SelectedIndex -lt 0){throw 'Select a server prospect.'};$worldField.Text=$script:serverFiles[$serverList.SelectedIndex].BaseName;$tabs.SelectedTab=$settings})
[void](Button $worldTab 'Import selected (safe)' 640 365 190 {if($clientList.SelectedIndex -lt 0){throw 'Select a local prospect.'};Import-World $script:clientFiles[$clientList.SelectedIndex]})
[void](Label $worldTab 'Transfers replace whole prospects, never merge. Close game/server first. Restore in Backups / Help.' 18 412 810 28 10 $muted)
# Mod tab
[void](Label $mods 'ADVANCED MOD TRANSFERS / recovery' 18 12 810 32 14 $gold)
[void](Label $mods 'Normal ICARUS game folder' 18 52 260 25);$clientInstallField=Field $mods '' 18 80 500
[void](Button $mods 'Browse' 528 74 132 {Browse $clientInstallField});[void](Button $mods 'Auto detect' 670 74 160 {Detect-ClientMods})
[void](Label $mods 'Copies retain destination-only PAKs and respect disabled server mods.' 18 116 810 30 10 $muted)
[void](Button $mods 'Compare game > server' 18 151 263 {Sync-Mods $false})
[void](Button $mods 'Copy game > server' 292 151 258 {Invoke-SimpleDirectionalCopy $true})
[void](Button $mods 'Copy server > game' 566 151 264 {Invoke-SimpleDirectionalCopy $false})
[void](Button $mods 'Export server ZIP' 18 200 263 {Save-ModZip})
[void](Button $mods 'Open transfer backups' 292 200 258 {Open-Folder (Transfer-Backups)})
[void](Button $mods 'Open disabled library' 566 200 264 {Transfer-Ready;Open-Folder (Get-DisabledModsFolder)})
[void](Button $mods 'Restore server mods' 18 248 263 {Restore-Transfer 'Mods' (Get-ServerMods);Refresh-ModCentre})
[void](Button $mods 'Restore disabled mods' 292 248 258 {Restore-Transfer 'Mods' (Get-DisabledModsFolder);Refresh-ModCentre})
[void](Button $mods 'Restore game mods' 566 248 264 {Restore-Transfer 'Mods' (Get-ClientMods)})
$modReport=New-ReportBox $mods 18 298 812 178
[void](Label $mods 'Only top-level .pak files. No mod merging or compatibility checks. Close game/server before copying.' 18 481 812 35 10 $muted)

# DediDeck Mod Centre; existing synchronization controls remain intact.
. (Join-Path $PSScriptRoot 'ModCentre-UI.ps1')
