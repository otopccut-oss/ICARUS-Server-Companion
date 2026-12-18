# Windows PowerShell 5.1. Synthetic disposable files, not real mod packages.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
. (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
Assert-TransferOffline
$script:passed=0
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:passed++;Write-Host "PASS: $Message"}
function Reject([scriptblock]$Action,[string]$Message){$failed=$false;try{& $Action|Out-Null}catch{$failed=$true};Expect $failed $Message}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckModsTest_'+[guid]::NewGuid().ToString('N'))
try{
    $active=Join-Path $root 'active';$disabled=Join-Path $root 'disabled';$backup=Join-Path $root 'backups';$downloads=Join-Path $root 'downloads'
    New-Item -ItemType Directory -Path $downloads -Force|Out-Null
    $name='Fixture.pak';$src=Join-Path $downloads $name;$a=Join-Path $active $name;$d=Join-Path $disabled $name
    [IO.File]::WriteAllText($src,'fixture only')
    $hash=Get-TransferHash $src
    Expect (@(Get-ModCentreInventory $active $disabled).Count -eq 0) 'Empty inventory'
    Expect (!(Test-Path -LiteralPath $active)) 'Read-only inventory creates no directories'
    Reject {Get-ModCentreInventory $active (Join-Path $active 'disabled')} 'Reject overlapping libraries'
    $p=New-ModCentrePlan 'Import' $name $src $active $disabled $hash
    [void](Invoke-ModCentrePlan $p $backup)
    Expect ((Get-TransferHash $a) -eq $hash -and (Get-TransferHash $src) -eq $hash) 'Import verifies contents and preserves source'
    Reject {New-ModCentrePlan 'Import' $name $src $active $disabled $hash} 'Duplicate import refused'
    $p=New-ModCentrePlan 'Disable' $name $a $active $disabled $hash
    $b=@(Invoke-ModCentrePlan $p $backup)
    Expect ((Get-TransferHash $d) -eq $hash -and !(Test-Path -LiteralPath $a)) 'Disable retains verified copy in separate library'
    Expect ($b.Count -eq 2 -and (Get-TransferHash (Join-Path (Join-Path $b[1] 'before') $name)) -eq $hash) 'Disable creates recovery for original'
    $rows=@(Get-ModCentreInventory $active $disabled);Expect ($rows.Count -eq 1 -and $rows[0].State -eq 'Disabled') 'Disabled inventory state'
    Reject {New-ModCentrePlan 'Import' $name $src $active $disabled $hash} 'Import cannot conflict with disabled library'
    [IO.File]::WriteAllText($a,'other version')
    Reject {New-ModCentrePlan 'Enable' $name $d $active $disabled $hash} 'Conflicting enabled mod refused'
    Remove-Item -LiteralPath $a
    $p=New-ModCentrePlan 'Enable' $name $d $active $disabled $hash
    [void](Invoke-ModCentrePlan $p $backup)
    Expect ((Get-TransferHash $a) -eq $hash -and !(Test-Path -LiteralPath $d)) 'Enable restores active copy'
    $p=New-ModCentrePlan 'Remove' $name $a $active $disabled $hash
    [IO.File]::WriteAllText($a,'changed after preview')
    Reject {Invoke-ModCentrePlan $p $backup} 'Stale selection refused'
    Expect ((Get-Content -LiteralPath $a -Raw) -eq 'changed after preview') 'Changed mod preserved'
    [IO.File]::WriteAllText($a,'fixture only')
    $p=New-ModCentrePlan 'Remove' $name $a $active $disabled $hash
    $b=@(Invoke-ModCentrePlan $p $backup)
    Expect (!(Test-Path -LiteralPath $a)) 'Remove after verified backup'
    $restore=@(Get-TransferRestorePlan (Join-Path $b[0] 'transfer.json') $active 'Mods')
    [void](Invoke-Transfer $restore $active $backup 'Mods')
    Expect ((Get-TransferHash $a) -eq $hash) 'Restore prior active mod'
    Reject {New-ModCentrePlan 'Import' '..\bad.pak' $src $active $disabled $hash} 'Traversal refused'
    # Mock only the guard to verify that a running-server rejection happens before mutation.
    $guard=(Get-Command Assert-TransferOffline).ScriptBlock
    try {
        function Assert-TransferOffline {throw 'Fixture server is running'}
        Reject {New-ModCentrePlan 'Remove' $name $a $active $disabled $hash} 'Offline guard rejects mutation'
        Expect ((Get-TransferHash $a) -eq $hash) 'Offline rejection preserves mod'
    }finally{Set-Item Function:\Assert-TransferOffline $guard}
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
Write-Host "Mod Centre tests passed: $script:passed"
