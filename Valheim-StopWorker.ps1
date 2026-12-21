param([Parameter(Mandatory=$true)][int]$ServerPid,[Parameter(Mandatory=$true)][long]$StartedTicks)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'GameCatalog-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Core.ps1')
. (Join-Path $PSScriptRoot 'Valheim-Native.ps1')
try{
    $layout=Get-ValheimLayout
    Assert-ValheimLayout $layout
    $identity=Get-ValheimProcessIdentity $ServerPid $layout.Exe
    if(!$identity -or $identity.Ticks -ne $StartedTicks){throw 'Process identity changed. No signal sent.'}
    Initialize-ValheimNative
    if(!(Test-ValheimProcessIdentity $identity $layout.Exe)){throw 'Process identity changed. No signal sent.'}
    [DediDeckValheimNative]::RequestCtrlC($ServerPid,$StartedTicks,$layout.Exe)
    Write-Output 'Ctrl+C request sent; wait for actual process exit.'
    exit 0
}catch{Write-Output ('Graceful request unavailable: '+$_.Exception.Message);exit 1}
