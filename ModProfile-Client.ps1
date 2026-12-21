# Client-only entry point: no dedicated server configuration is loaded or created.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml,System.Windows.Forms
$mutex=New-Object Threading.Mutex($false,'Local\IcarusServerCompanionBeta')
$owned=$false
try{
    try{$owned=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
    if(!$owned){[void][Windows.MessageBox]::Show('Close DediDeck first, or use Mod Profiles inside its Mod Centre.','DediDeck Mod Profiles');return}
    . (Join-Path $PSScriptRoot 'Core.ps1')
    . (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
    . (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
    . (Join-Path $PSScriptRoot 'LocalModArchive-Core.ps1')
    . (Join-Path $PSScriptRoot 'ModProfile-UI.ps1')
    Show-ModProfile $false
}catch{[void][Windows.MessageBox]::Show($_.Exception.Message,'DediDeck Mod Profiles')}
finally{if($owned){$mutex.ReleaseMutex()};$mutex.Dispose()}
