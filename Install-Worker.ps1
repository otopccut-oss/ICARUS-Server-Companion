param([Parameter(Mandatory=$true)][string]$Install,[Parameter(Mandatory=$true)][string]$Steam,[switch]$Validate,[ValidateSet('icarus','valheim','windrose')][string]$GameId='icarus',[switch]$RequireFreshWindrose)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Admin-Core.ps1')
$installerMutex=New-Object Threading.Mutex($false,'Local\DediDeckSteamCmdInstaller')
$installerOwned=$false
try {
    try{$installerOwned=$installerMutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$installerOwned=$true}
    if(!$installerOwned){throw 'Another DediDeck SteamCMD installer is active. Wait for it and retry.'}
    $appId='2089300';$serverFile='IcarusServer.exe'
    if($RequireFreshWindrose -and $GameId -cne 'windrose'){throw 'Fresh Windrose guard is only valid for Windrose.'}
    if($GameId -ceq 'valheim'){
        . (Join-Path $PSScriptRoot 'Core.ps1')
        . (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
        . (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
        $layout=Get-ValheimLayout
        Assert-ValheimLayout $layout;Assert-ValheimOffline
        if($Install -cne $layout.Install -or $Steam -cne $layout.Steam){throw 'Valheim installer requires its own isolated folders.'}
        # Pre-existing links are rejected before SteamCMD is allowed to write.
        Get-ValheimFileTree $Install|Out-Null;Get-ValheimFileTree $Steam|Out-Null
        $appId='896660';$serverFile='valheim_server.exe'
    }
    if($GameId -ceq 'windrose'){
        . (Join-Path $PSScriptRoot 'Core.ps1')
        . (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
        . (Join-Path $PSScriptRoot 'Windrose-Core.ps1')
        $layout=Get-WindroseLayout
        Assert-WindroseLayout $layout;Assert-WindroseOffline
        if($Install -cne $layout.Install -or $Steam -cne $layout.Steam){throw 'Windrose installer requires its own isolated folders.'}
        Get-ValheimFileTree $Install|Out-Null;Get-ValheimFileTree $Steam|Out-Null
        if($RequireFreshWindrose -and (Test-WindroseHasBackupData $layout)){throw 'Native data appeared before installation. Retry for a verified backup.'}
        $appId='4129620';$serverFile='WindroseServer.exe'
    }
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    New-Item -ItemType Directory -Force -Path $Install,$Steam | Out-Null
    $exe=Join-Path $Steam 'steamcmd.exe'
    $freshSteam=!(Test-Path -LiteralPath $exe -PathType Leaf)
    if ($freshSteam) {
        $zip=Join-Path $Steam ('steamcmd-'+[guid]::NewGuid()+'.zip')
        try {
            Write-Output 'Downloading SteamCMD from Valve...'
            Invoke-WebRequest -UseBasicParsing -Uri 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile $zip
            Expand-Archive -LiteralPath $zip -DestinationPath $Steam -Force
        } finally { if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force } }
    }
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'SteamCMD executable missing.' }
    function Assert-InstallerSafe {
        if($GameId -ceq 'icarus'){
            if(Get-Process -Name 'IcarusServer','IcarusServer-Win64-Shipping','IcarusServer-Win64-Development','IcarusServer-Win64-Test','steamcmd' -ErrorAction SilentlyContinue){throw 'Stop ICARUS and wait for SteamCMD before continuing.'}
        }
        if($GameId -ceq 'valheim'){Assert-ValheimLayout $layout;Assert-ValheimOffline}
        if($GameId -ceq 'windrose'){Assert-WindroseLayout $layout;Assert-WindroseOffline;if($RequireFreshWindrose -and (Test-WindroseHasBackupData $layout)){throw 'Native data appeared before SteamCMD. Retry for a verified backup.'}}
    }
    if($freshSteam){
        Assert-InstallerSafe
        Write-Output 'Initializing new SteamCMD installation and anonymous login...'
        & $exe '+login' 'anonymous' '+quit' | ForEach-Object {Write-Output $_}
        $initExit=$LASTEXITCODE
        if($initExit -eq 7){Write-Output 'SteamCMD initialization returned 7; proceeding with a bounded install retry if needed.';Start-Sleep -Seconds 3}
        elseif($initExit -ne 0){throw "SteamCMD initialization returned exit code $initExit. Review the output and retry."}
    }
    $argsList=@('+force_install_dir',$Install,'+login','anonymous','+app_update',$appId)
    if ($Validate) { $argsList+='validate' }
    $argsList+='+quit'
    $success=$false
    for($attempt=1;$attempt -le 2;$attempt++){
        Assert-InstallerSafe
        Write-Output "SteamCMD is installing/updating app $appId (attempt $attempt of 2). This may take a while."
        $result=@{Success=$false;MissingConfiguration=$false}
        & $exe @argsList | ForEach-Object {
            $line=[string]$_
            if(Test-SteamInstallSuccessLine $line $appId){$result.Success=$true}
            if($line -match '(?i)Failed to install app.*\(Missing configuration\)'){$result.MissingConfiguration=$true}
            Write-Output $_
        }
        $code=$LASTEXITCODE
        $success=$result.Success
        if($code -eq 0 -and $success){break}
        if(Test-SteamInstallRetry $code $result.MissingConfiguration $attempt){
            Write-Output "SteamCMD did not confirm install (exit $code). Retrying the same official app once; existing data is not deleted."
            Start-Sleep -Seconds 3
            continue
        }
        if($code -ne 0){throw "SteamCMD returned exit code $code (attempt $attempt)."}
        break
    }
    if (!(Test-Path -LiteralPath (Join-Path $Install $serverFile) -PathType Leaf)) { throw 'Server executable missing after install.' }
    if($GameId -ceq 'windrose' -and !(Test-WindroseInstalled $layout)){throw 'Required Windrose foreground launcher or server binary missing.'}
    if(!$success){throw "SteamCMD did not report app $appId fully installed or already up to date. The existing executable alone does not confirm an update. Review output and retry."}
    Write-Output "SteamCMD confirmed app $appId installed or current. Start server to verify game compatibility."
    exit 0
} catch { Write-Output ('ERROR: '+$_.Exception.Message); exit 1 }
finally{if($installerOwned){$installerMutex.ReleaseMutex()};$installerMutex.Dispose()}
