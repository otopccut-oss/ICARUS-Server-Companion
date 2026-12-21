# Offline, disposable PAK fixtures only. No actual game files or network calls.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
. (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
. (Join-Path $PSScriptRoot 'ModProfile-Core.ps1')
. (Join-Path $PSScriptRoot 'SimpleMods-Core.ps1')
Assert-TransferOffline
$script:checks=0
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:checks++;Write-Host "PASS: $Message"}
function Reject([scriptblock]$Action,[string]$Message){$ok=$false;try{& $Action|Out-Null}catch{$ok=$true};Expect $ok $Message}
function Put([string]$Path,[string]$Text){[IO.File]::WriteAllText($Path,$Text)}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckSimpleMods_'+[guid]::NewGuid().ToString('N'))
try{
    $game=Join-Path $root 'game';$server=Join-Path $root 'server';$disabled=Join-Path $root 'disabled';$backups=Join-Path $root 'backups';$download=Join-Path $root 'download'
    foreach($p in @($game,$server,$disabled,$download)){[void][IO.Directory]::CreateDirectory($p)}
    Put (Join-Path $server 'ServerOnly.pak') 'server only'
    Put (Join-Path $disabled 'Disabled.pak') 'disabled old'
    Put (Join-Path $game 'GameOnly.pak') 'game only'
    Put (Join-Path $game 'Disabled.pak') 'game newer'
    Put (Join-Path $download 'Imported.pak') 'imported'
    $src=@(Get-ModInventory $download)
    $plan=New-SimpleModCopyPlan $src $server $disabled $game 'Server'
    Expect ($plan.Changes -eq 1 -and $plan.Groups.Count -eq 1) 'Server-only install planned'
    [void]@(Invoke-SimpleModCopyPlan $src $server $disabled $game 'Server' $false $plan $backups)
    Expect ((Test-Path -LiteralPath (Join-Path $server 'Imported.pak')) -and !(Test-Path -LiteralPath (Join-Path $game 'Imported.pak'))) 'Server-only import leaves client untouched'
    $src=@(Get-ModInventory $game)
    $plan=New-SimpleModCopyPlan $src $server $disabled '' 'Server' $true
    Expect (@($plan.Rows|Where-Object Action -eq 'Keep disabled').Count -eq 1) 'Game-to-server respects disabled library'
    Expect (@($plan.Groups.Entries|Where-Object Action -eq 'Remove').Count -eq 0) 'No destructive mirror plan'
    [void]@(Invoke-SimpleModCopyPlan $src $server $disabled '' 'Server' $true $plan $backups)
    Expect ((Test-Path -LiteralPath (Join-Path $server 'Imported.pak')) -and (Test-Path -LiteralPath (Join-Path $server 'ServerOnly.pak'))) 'Previously imported and server-only PAKs retained'
    Expect (!(Test-Path -LiteralPath (Join-Path $server 'Disabled.pak'))) 'Disabled PAK not re-enabled by sync'
    $src=@(Get-ModInventory $server)
    $plan=New-SimpleModCopyPlan $src $server $disabled $game 'Game'
    [void]@(Invoke-SimpleModCopyPlan $src $server $disabled $game 'Game' $false $plan $backups)
    Expect ((Test-Path -LiteralPath (Join-Path $game 'Imported.pak')) -and (Test-Path -LiteralPath (Join-Path $game 'GameOnly.pak')) -and (Test-Path -LiteralPath (Join-Path $game 'Disabled.pak'))) 'Server-to-game copy keeps game-only files'
    Put (Join-Path $download 'Imported.pak') 'updated version'
    $src=@(Get-ModInventory $download)
    $plan=New-SimpleModCopyPlan $src $server $disabled $game 'Both'
    Expect ($plan.Changes -eq 2 -and @($plan.Rows|Where-Object Action -eq 'Replace').Count -eq 2) 'Both destinations show explicit replacement'
    $b=@(Invoke-SimpleModCopyPlan $src $server $disabled $game 'Both' $false $plan $backups)
    Expect ($b.Count -eq 2 -and (Get-TransferHash (Join-Path $game 'Imported.pak')) -eq $src[0].Hash -and (Get-TransferHash (Join-Path $server 'Imported.pak')) -eq $src[0].Hash) 'Both verified with independent backups'
    foreach($path in $b){Expect ((Get-Content -LiteralPath (Join-Path $path 'before\Imported.pak') -Raw) -eq 'imported') 'Prior mod version backed up'}
    Put (Join-Path $download 'Disabled.pak') 'updated disabled'
    $src=@(Get-ModInventory $download)
    $plan=New-SimpleModCopyPlan $src $server $disabled $game 'Server'
    Expect (@($plan.Rows|Where-Object {$_.Name -eq 'Disabled.pak' -and $_.Location -eq 'Server (disabled)' -and $_.Action -eq 'Replace'}).Count -eq 1) 'Explicit import updates disabled library without enabling'
    [void]@(Invoke-SimpleModCopyPlan $src $server $disabled $game 'Server' $false $plan $backups)
    Expect ((Get-Content -LiteralPath (Join-Path $disabled 'Disabled.pak') -Raw) -eq 'updated disabled' -and !(Test-Path -LiteralPath (Join-Path $server 'Disabled.pak'))) 'Disabled replacement stays disabled'
    $rows=@(Get-SimpleServerRows $server $disabled)
    $r=$rows|Where-Object Name -eq 'Imported.pak'
    $request=[pscustomobject]@{Name=$r.Name;Hash=$r.Hash;State=$r.State;Enabled=$false}
    $toggle=@(New-SimpleTogglePlan @($request) $server $disabled)
    Expect ($toggle.Count -eq 1 -and $toggle[0].Action -eq 'Disable') 'Unchecked box plans disable'
    [void]@(Invoke-SimpleTogglePlan @($request) $server $disabled $toggle $backups)
    Expect (!(Test-Path -LiteralPath (Join-Path $server 'Imported.pak')) -and (Test-Path -LiteralPath (Join-Path $disabled 'Imported.pak'))) 'Disabled PAK retained outside active folder'
    $r=@(Get-SimpleServerRows $server $disabled|Where-Object Name -eq 'Imported.pak')[0]
    $request=[pscustomobject]@{Name=$r.Name;Hash=$r.Hash;State=$r.State;Enabled=$true}
    $toggle=@(New-SimpleTogglePlan @($request) $server $disabled)
    [void]@(Invoke-SimpleTogglePlan @($request) $server $disabled $toggle $backups)
    Expect ((Test-Path -LiteralPath (Join-Path $server 'Imported.pak')) -and !(Test-Path -LiteralPath (Join-Path $disabled 'Imported.pak'))) 'Checked box returns verified PAK to active folder'
    $src=@(Get-ModInventory $download);$plan=New-SimpleModCopyPlan $src $server $disabled $game 'Both'
    Put (Join-Path $download 'Imported.pak') 'changed after preview'
    Reject {Invoke-SimpleModCopyPlan $src $server $disabled $game 'Both' $false $plan $backups} 'Stale source rejected before modification'
    Expect ((Get-Content -LiteralPath (Join-Path $server 'Imported.pak') -Raw) -eq 'updated version') 'Failed source validation preserves installed version'
    $src=@(Get-ModInventory $download)
    Reject {New-SimpleModCopyPlan ($src+@($src[0])) $server $disabled $game 'Both'} 'Duplicate package names rejected'
    Reject {New-SimpleModCopyPlan @() $server $disabled $game 'Both'} 'Empty source refused'
    Put (Join-Path $server 'Disabled.pak') 'conflict'
    Reject {Get-SimpleServerRows $server $disabled} 'Ambiguous active/disabled same-name inventory refused'
    Remove-Item -LiteralPath (Join-Path $server 'Disabled.pak')
    $guard=(Get-Command Assert-TransferOffline).ScriptBlock
    try{
        function Assert-TransferOffline {throw 'Fixture server running'}
        Reject {New-SimpleModCopyPlan $src $server $disabled $game 'Both'} 'Running server blocks copy'
        Reject {New-SimpleTogglePlan @($request) $server $disabled} 'Running server blocks checkbox apply'
    }finally{Set-Item Function:\Assert-TransferOffline $guard}
    Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'SimpleModsDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    foreach($id in @('Target','DropZone','BrowsePackages','ServerList','ApplyToggles','NextList','GameToServer','ServerToGame','Worlds','InstallStaged','Status')){Expect ($null -ne $w.FindName($id)) "WPF control $id"}
    $w.Close()
    Write-Host "PASS: $script:checks simplified mod centre assertions."
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
