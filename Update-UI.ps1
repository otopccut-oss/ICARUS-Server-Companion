. (Join-Path $PSScriptRoot 'Update-Core.ps1')
$script:updateJob=$null;$script:updateMode='';$script:updateRelease=$null;$script:updateDue=[datetime]::MinValue;$script:updateFolder=''
[void](Label $communityTab (Get-MaintenanceText 'updateHeading' 'COMPANION APPLICATION UPDATES (not Steam server updates)') 18 660 810 30 15 $gold)
$updateAuto=Check $communityTab (Get-MaintenanceText 'autoCheck' 'Check GitHub automatically during this session (once every 6 hours)') 18 700 790 $false
[void](Button $communityTab (Get-MaintenanceText 'checkUpdate' 'Check for Companion update') 18 740 250 {Start-CompanionCheck})
$updateInstall=Button $communityTab (Get-MaintenanceText 'installUpdate' 'Download and install update') 282 740 250 {Request-CompanionInstall};$updateInstall.Enabled=$false
$updateOpen=Button $communityTab (Get-MaintenanceText 'openUpdate' 'Open new version folder') 546 740 250 {if($script:updateFolder){Open-Folder $script:updateFolder}};$updateOpen.Enabled=$false
$updateStatus=Field $communityTab ('Installed: v{0}. Updates are optional; no network check unless requested.' -f $script:companionVersion) 18 790 810;$updateStatus.Multiline=$true;$updateStatus.ReadOnly=$true;$updateStatus.Height=180;$updateStatus.ScrollBars='Vertical'
[void](Label $communityTab 'New version installs in a separate folder. Close Companion before launching it; the old version remains available. Server settings and worlds are not changed.' 18 980 810 65 10 $muted)
# Public Ko-fi URL is supplied by the maintainer; blank means hidden/disabled link, not a guessed recipient.
$script:supportUrl=''
try{$cfg=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Support.json') -Raw -Encoding UTF8|ConvertFrom-Json;if([string]$cfg.koFiUrl -cmatch '^https://ko-fi\.com/[A-Za-z0-9_-]{1,80}/?$'){$script:supportUrl=[string]$cfg.koFiUrl}}catch{}
$supportButton=Button $communityTab (Get-MaintenanceText 'support' 'Support development (optional)') 18 1050 315 {if($script:supportUrl){Start-Process $script:supportUrl}};$supportButton.Enabled=[bool]$script:supportUrl
[void](Label $communityTab 'All features remain free. Donations are never required.' 345 1050 460 42 10 $muted)
$communityTab.AutoScrollMinSize=New-Object Drawing.Size(842,1110)
function Start-CompanionCheck {
    if($script:updateJob){return}
    $script:updateDue=(Get-Date).AddHours(6);$script:updateRelease=$null;$updateInstall.Enabled=$false;$updateStatus.Text='Checking official GitHub releases...';$script:updateMode='Check'
    $script:updateJob=Start-Job -ArgumentList $PSScriptRoot -ScriptBlock {param($root)$ErrorActionPreference='Stop';. (Join-Path $root 'Update-Core.ps1');Find-CompanionRelease}
}
function Request-CompanionInstall {
    if($script:updateJob -or !$script:updateRelease){return}
    Assert-Idle
    if(!(Ask ('Download and install v'+$script:updateRelease.Version+' into a separate folder? It will not start automatically. The previous version and server data stay in place.'))){return}
    $script:updateMode='Install';$updateInstall.Enabled=$false;$updateStatus.Text='Downloading and verifying update...'
    $script:updateJob=Start-Job -ArgumentList $PSScriptRoot,$script:updateRelease,(Join-Path $homeDir 'Updates') -ScriptBlock {param($root,$release,$base)$ErrorActionPreference='Stop';. (Join-Path $root 'Automation-Core.ps1');. (Join-Path $root 'Update-Core.ps1');Install-CompanionSideBySide $release $base}
}
function Update-CompanionUpdater([datetime]$Now){
    if($script:updateJob -and $script:updateJob.State -in @('Completed','Failed','Stopped')){
        $job=$script:updateJob;$script:updateJob=$null
        try{
            $result=Receive-Job $job -ErrorAction Stop
            if($job.State -ne 'Completed'){throw 'Update worker did not complete.'}
            if($script:updateMode -eq 'Check'){
                $script:updateRelease=$result;$updateInstall.Enabled=[bool]$result
                $updateStatus.Text=if($result){'Update available: v'+$result.Version+"`r`n`r`n"+$result.Notes}else{('No newer compatible, hash-verified package found. Current version: v{0}.' -f $script:companionVersion)}
            }else{
                if(!$result){throw 'No installed folder reported.'}
                $script:updateFolder=[string]$result;$updateOpen.Enabled=$true;$updateStatus.Text='Verified update installed. Open new version folder, close this Companion (including tray), then run Start-Companion.bat there. Old version remains usable.'
            }
        }catch{$updateStatus.Text='Update failed safely: '+$_.Exception.Message;$updateInstall.Enabled=($script:updateMode -eq 'Install' -and [bool]$script:updateRelease)}
        finally{Remove-Job $job -Force -ErrorAction SilentlyContinue}
    }
    if($updateAuto.Checked -and !$script:updateJob -and $Now -ge $script:updateDue){Start-CompanionCheck}
}
