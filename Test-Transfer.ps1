# Tests only synthetic files under a unique temporary directory. Close game/server/SteamCMD first.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
Assert-TransferOffline
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusTransferTest_'+[guid]::NewGuid().ToString('N'))
$script:checks=0
function Expect($actual,$expected){if($actual -cne $expected){throw "Expected '$expected', got '$actual'."};$script:checks++}
function Reject([scriptblock]$action){$rejected=$false;try{& $action|Out-Null}catch{$rejected=$true};if(!$rejected){throw 'Expected operation to fail.'};$script:checks++}
function Put([string]$path,[string]$text){[IO.File]::WriteAllText($path,$text)}
function Hash([string]$path){Get-TransferHash $path}
try {
    $local=Join-Path $root 'local';$server=Join-Path $root 'server';$backups=Join-Path $root 'backups'
    $cm=Join-Path $root 'clientmods';$sm=Join-Path $root 'servermods'
    New-Item -ItemType Directory -Path $local,$server,$cm,$sm -Force|Out-Null
    # Case, slash and trailing separator variants are one Windows installation.
    $variants=@($local,$local.ToUpperInvariant(),$local.Replace('\','/'),($local+'\'),(Join-Path $local '.'))
    $unique=@(Select-UniqueSteamPath $variants)
    Expect $unique.Count 1;Expect $unique[0] ([IO.Path]::GetFullPath($local))
    Expect (@(Select-UniqueSteamPath ($variants+@($server,$server.ToUpperInvariant()))).Count) 2
    Expect (@(Select-UniqueSteamPath @('', '   ', $local)).Count) 1
    $l=Join-Path $local 'A World.json';$s=Join-Path $server 'A World.json'
    Put $l '{"version":"local"}';Put $s '{"version":"server"}'
    $lh=Hash $l;$sh=Hash $s
    $e=New-TransferEntry 'A World.json' $l $server 'World'
    Expect $e.Action 'Replace'
    $b=Invoke-Transfer @($e) $server $backups 'World'
    Expect (Hash $l) $lh;Expect (Hash $s) $lh;Expect (Hash (Join-Path (Join-Path $b 'before') 'A World.json')) $sh
    $m=Join-Path $b 'transfer.json'
    $p=@(Get-TransferRestorePlan $m $server 'World');[void](Invoke-Transfer $p $server $backups 'World')
    Expect (Hash $s) $sh;Expect (Hash $l) $lh
    $e=New-TransferEntry 'A World.json' $s $local 'World';$b2=Invoke-Transfer @($e) $local $backups 'World';Expect (Hash $l) $sh
    [void](Invoke-Transfer @(Get-TransferRestorePlan (Join-Path $b2 'transfer.json') $local 'World') $local $backups 'World');Expect (Hash $l) $lh
    Reject {Get-TransferRestorePlan $m $local 'World'}
    $other=Join-Path $local 'Other.json';Put $other '{}'
    $e=New-TransferEntry 'Other.json' $other $server 'World';Expect $e.Action 'Add';$b3=Invoke-Transfer @($e) $server $backups 'World'
    Expect (Hash (Join-Path $server 'Other.json')) (Hash $other)
    [void](Invoke-Transfer @(Get-TransferRestorePlan (Join-Path $b3 'transfer.json') $server 'World') $server $backups 'World');Expect (Test-Path -LiteralPath (Join-Path $server 'Other.json')) $false
    $e=New-TransferEntry 'A World.json' $l $server 'World';Put $l '{"changed":true}';Reject {Invoke-Transfer @($e) $server $backups 'World'};Expect (Hash $s) $sh
    Put (Join-Path (Join-Path $b 'before') 'A World.json') 'tampered';Reject {Get-TransferRestorePlan $m $server 'World'}
    Reject {Assert-TransferName '..\x.json' 'World'};Reject {Assert-TransferName 'base.exe' 'Mods'};Reject {Assert-TransferName 'NUL.pak' 'Mods'}
    Put (Join-Path $cm 'same.pak') 'same';Put (Join-Path $sm 'same.pak') 'same'
    Put (Join-Path $cm 'replace.pak') 'new';Put (Join-Path $sm 'replace.pak') 'old'
    Put (Join-Path $cm 'add.pak') 'add';Put (Join-Path $sm 'extra.pak') 'extra';Put (Join-Path $sm 'notes.txt') 'untouched'
    $p=@(Get-ModPlan $cm $sm $false);Expect (@($p|Where-Object Action -eq 'Identical').Count) 1;Expect (@($p|Where-Object Action -eq 'Server only (keep)').Count) 1
    $b4=Invoke-Transfer $p $sm $backups 'Mods'
    Expect (Hash (Join-Path $sm 'replace.pak')) (Hash (Join-Path $cm 'replace.pak'));Expect (Test-Path -LiteralPath (Join-Path $sm 'extra.pak')) $true
    Expect (Get-Content -LiteralPath (Join-Path $sm 'notes.txt') -Raw) 'untouched'
    $p=@(Get-ModPlan $cm $sm $true);Expect (@($p|Where-Object Action -eq 'Remove').Count) 1
    $b5=Invoke-Transfer $p $sm $backups 'Mods';Expect (Test-Path -LiteralPath (Join-Path $sm 'extra.pak')) $false
    Expect (@(Get-ModPlan $cm $sm $true|Where-Object {$_.Old -ne $_.New}).Count) 0
    $zip=Join-Path $root 'mods.zip';[void](Export-ModPack $sm $zip);Expect (Test-Path -LiteralPath $zip) $true
    $z=[IO.Compression.ZipFile]::OpenRead($zip);try{Expect $z.Entries.Count 3;Expect ($null -eq $z.GetEntry('notes.txt')) $true}finally{$z.Dispose()}
    Reject {Export-ModPack $sm $zip}
    [void](Invoke-Transfer @(Get-TransferRestorePlan (Join-Path $b5 'transfer.json') $sm 'Mods') $sm $backups 'Mods');Expect (Test-Path -LiteralPath (Join-Path $sm 'extra.pak')) $true
    [void](Invoke-Transfer @(Get-TransferRestorePlan (Join-Path $b4 'transfer.json') $sm 'Mods') $sm $backups 'Mods');Expect (Get-Content -LiteralPath (Join-Path $sm 'replace.pak') -Raw) 'old';Expect (Test-Path -LiteralPath (Join-Path $sm 'add.pak')) $false
    Reject {Get-ModPlan $sm $sm $true}
    Put (Join-Path $cm 'unsupported.utoc') 'unsupported';Reject {Get-ModPlan $cm $sm $true}
    Remove-Item -LiteralPath (Join-Path $cm 'unsupported.utoc')
    # Inject a failure after the first commit to exercise automatic rollback.
    $script:originalSetter=${function:Set-TransferFile};$script:injected=$false
    function Set-TransferFile([string]$Target,[string]$Source,[string]$Expected){
        if(!$script:injected -and [IO.Path]::GetFileName($Target) -eq 'replace.pak'){$script:injected=$true;throw 'Injected failure'}
        & $script:originalSetter $Target $Source $Expected
    }
    try{$p=@(Get-ModPlan $cm $sm $false);Reject {Invoke-Transfer $p $sm $backups 'Mods'};Expect $script:injected $true;Expect (Test-Path -LiteralPath (Join-Path $sm 'add.pak')) $false;Expect (Get-Content -LiteralPath (Join-Path $sm 'replace.pak') -Raw) 'old'}finally{Set-Item -Path Function:Set-TransferFile -Value $script:originalSetter}
    Write-Host "PASS: $script:checks transfer assertions (temporary files only)." -ForegroundColor Green
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
