# Optional Windows smoke test. Run only while no ICARUS dedicated server is running.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
Assert-Offline
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusCompanionTest_'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
try {
    $ini=Join-Path $root 'ServerSettings.ini'
    @('[OtherSection]','Keep=unchanged','[/Script/Icarus.DedicatedServerSettings]','SessionName=old','UnknownSetting=preserved','[LaterSection]','Other=untouched') | Set-Content -LiteralPath $ini -Encoding UTF8
    Set-Settings $ini @{SessionName='Test Server';JoinPassword='TestJoin';AdminPassword='TestAdmin'}
    $cfg=Get-Settings $ini
    if($cfg.SessionName -ne 'Test Server' -or $cfg.UnknownSetting -ne 'preserved' -or $cfg.JoinPassword -ne 'TestJoin'){throw 'INI merge failed'}
    if((Get-Content -LiteralPath $ini -Raw) -notmatch 'Other=untouched'){throw 'Other section lost'}
    Set-Settings $ini @{SessionName='Again'}
    if((Get-Settings $ini).SessionName -ne 'Again'){throw 'INI replace failed'}
    $worlds=Join-Path $root 'Prospects';$backups=Join-Path $root 'Backups'
    New-Item -ItemType Directory -Path $worlds|Out-Null
    $source=Join-Path $root 'Test World.json';'{"example":true}'|Set-Content -LiteralPath $source -Encoding UTF8
    $target=Join-Path $worlds 'Test World.json';$hash=Copy-Verified $source $target
    if((Get-FileHash -LiteralPath $target).Hash -ne $hash){throw 'Copy hash differs'}
    $blocked=$false;try{[void](Copy-Verified $source $target)}catch{$blocked=$true};if(!$blocked){throw 'Overwrite not blocked'}
    $b=New-WorldBackup $worlds $backups
    if(!(Test-Path -LiteralPath (Join-Path $b '_manifest.json'))){throw 'Manifest missing'}
    if((Get-FileHash -LiteralPath (Join-Path $b 'Test World.json')).Hash -ne $hash){throw 'Backup hash differs'}
    if((New-Password) -notmatch '^[A-Za-z0-9]{24}$'){throw 'Password generator failed'}
    Write-Host 'PASS: INI merge, atomic replacement, verified copy, overwrite guard, backup, password generator.' -ForegroundColor Green
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
