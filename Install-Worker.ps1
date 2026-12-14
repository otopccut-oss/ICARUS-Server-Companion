param([Parameter(Mandatory=$true)][string]$Install,[Parameter(Mandatory=$true)][string]$Steam,[switch]$Validate)
$ErrorActionPreference='Stop'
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
    & $exe @argsList
    if ($LASTEXITCODE -ne 0) { throw "SteamCMD returned exit code $LASTEXITCODE" }
    if (!(Test-Path -LiteralPath (Join-Path $Install 'IcarusServer.exe') -PathType Leaf)) { throw 'Server executable missing after install.' }
    Write-Output 'Installation command completed. Check SteamCMD output and start server to verify.'
    exit 0
} catch { Write-Output ('ERROR: '+$_.Exception.Message); exit 1 }
