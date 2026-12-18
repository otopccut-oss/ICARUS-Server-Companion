param([Parameter(Mandatory=$true)][string]$Install,[Parameter(Mandatory=$true)][string]$Steam,[switch]$Validate)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Admin-Core.ps1')
try {
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    New-Item -ItemType Directory -Force -Path $Install,$Steam | Out-Null
    $exe=Join-Path $Steam 'steamcmd.exe'
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) {
        $zip=Join-Path $Steam ('steamcmd-'+[guid]::NewGuid()+'.zip')
        try {
            Write-Output 'Downloading SteamCMD from Valve...'
            Invoke-WebRequest -UseBasicParsing -Uri 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile $zip
            Expand-Archive -LiteralPath $zip -DestinationPath $Steam -Force
        } finally { if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force } }
    }
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'SteamCMD executable missing.' }
    Write-Output 'SteamCMD is installing/updating app 2089300. This may take a while.'
    $argsList=@('+force_install_dir',$Install,'+login','anonymous','+app_update','2089300')
    if ($Validate) { $argsList+='validate' }
    $argsList+='+quit'
    $success=$false
    & $exe @argsList | ForEach-Object {if(Test-SteamInstallSuccessLine ([string]$_)){$success=$true};Write-Output $_}
    if ($LASTEXITCODE -ne 0) { throw "SteamCMD returned exit code $LASTEXITCODE" }
    if (!(Test-Path -LiteralPath (Join-Path $Install 'IcarusServer.exe') -PathType Leaf)) { throw 'Server executable missing after install.' }
    if(!$success){throw 'SteamCMD did not report app 2089300 fully installed or already up to date. The existing executable alone does not confirm an update. Review output and retry.'}
    Write-Output 'SteamCMD confirmed app 2089300 installed or current. Start server to verify game compatibility.'
    exit 0
} catch { Write-Output ('ERROR: '+$_.Exception.Message); exit 1 }
