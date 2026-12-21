# No network requests, no live installation; disposable ZIP fixtures only.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Update-Core.ps1')
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$uiSource=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Update-UI.ps1') -Raw -Encoding UTF8
Expect ($uiSource.Contains("'Installed: v{0}. Updates are optional; no network check unless requested.' -f "+'$script:companionVersion')) 'Installed version label uses current version'
Expect ($uiSource.Contains("'No newer compatible, hash-verified package found. Current version: v{0}.' -f "+'$script:companionVersion')) 'No-update version label uses current version'
function Expect-Throw([scriptblock]$action,[string]$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Expect $failed $message}
function Fixture([string]$v){$tag='v'+$v+'-beta';$name='ICARUS_Server_Companion_v'+$v+'_Public_Beta.zip';[pscustomobject]@{draft=$false;prerelease=$true;tag_name=$tag;body='Fixture notes';assets=@([pscustomobject]@{name=$name;state='uploaded';browser_download_url=$script:companionRepo+'/releases/download/'+$tag+'/'+$name;digest='sha256:'+('a'*64);size=100})}}
$bridge=Fixture '0.9.1.0';Expect ((Select-CompanionRelease @($bridge) ([version]'0.9.0.24')).Version -eq '0.9.1.0') 'Legacy release asset naming retained for transition';
$rc=Fixture '0.9.5.0';Expect ((Select-CompanionRelease @($rc) ([version]'0.9.0.21')).Version -eq '0.9.5.0') 'Legacy v0.9.0.21 discovers public multi-game package';
$next=Fixture '0.9.1.1';Expect ((Select-CompanionRelease @($next) ([version]'0.9.1.0')).Version -eq '0.9.1.1') 'Previous DediDeck version accepts the legacy v0.9.1.1 asset name'
$old=Fixture '0.9.0';$same=Fixture ([string]$script:companionVersion);$new=Fixture '0.9.5.1';$newest=Fixture '0.9.5.2'
Expect ((Select-CompanionRelease @($old,$same,$new,$newest) $script:companionVersion).Version -eq '0.9.5.2') 'Numeric version comparison including four-part beta versions'
Expect (!(Select-CompanionRelease @($old,$same) $script:companionVersion)) 'No downgrade or reinstall'
$newest.draft=$true;Expect ((Select-CompanionRelease @($new,$newest) $script:companionVersion).Version -eq '0.9.5.1') 'Draft ignored'
$new.assets[0].digest='';Expect (!(Select-CompanionRelease @($new) $script:companionVersion)) 'Missing digest rejected'
$new=Fixture '0.9.5.1';$new.assets[0].browser_download_url='https://example.com/file.zip';Expect (!(Select-CompanionRelease @($new) $script:companionVersion)) 'Foreign download rejected'
$new=Fixture '0.9.5.1';$new.assets[0].name='source.zip';Expect (!(Select-CompanionRelease @($new) $script:companionVersion)) 'Source archive rejected'
$private=Fixture '0.9.5.1';$private.assets[0].name='DediDeck_v0.9.5.1_Nexus_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Private test package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Contextual_Help_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Contextual help private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Multi_Game_Foundation_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Multi-game private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Visual_Library_Maintenance_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Maintenance private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Dashboard_Theme_Polish_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Dashboard polish private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Valheim_Integration_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Valheim private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Windrose_Integration_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Windrose private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Windrose_Startup_Hotfix_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Windrose hotfix private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Windrose_Install_Setup_Hotfix_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Windrose install/setup private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Stability_Connectivity_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Stability/connectivity private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Multi_Server_Foundation_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Fleet private package cannot be auto-discovered'
$private.assets[0].name='DediDeck_v0.9.5.1_Minecraft_Java_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Minecraft private package cannot be auto-discovered'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=Join-Path ([IO.Path]::GetTempPath()) ('IcarusUpdateTest_'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root|Out-Null
function New-FixtureZip([string]$path,[string[]]$names){$a=[IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create);try{foreach($n in $names){$e=$a.CreateEntry($n);$w=[IO.StreamWriter]::new($e.Open());try{$w.Write('fixture')}finally{$w.Dispose()}}}finally{$a.Dispose()}}
try{
    $names=@('Companion.ps1','Start-Companion.bat','Core.ps1','ModernShell.xaml','NativePages.cs','Update-Core.ps1','kofi-support.svg','GameLibraryArtwork.txt','MinecraftLibraryArtwork.txt','BedrockLibraryArtwork.txt')
    $zip=Join-Path $root 'good.zip';New-FixtureZip $zip $names;$h=(Get-FileHash -LiteralPath $zip).Hash;$dest=Join-Path $root 'new'
    Expect-Throw {Expand-CompanionVerifiedZip $zip $dest ('0'*64)} 'Bad digest refused'
    Expect (!(Test-Path -LiteralPath $dest)) 'Bad digest makes no installation'
    Expand-CompanionVerifiedZip $zip $dest $h
    Expect (Test-Path -LiteralPath (Join-Path $dest 'Start-Companion.bat')) 'Verified fixture extracted to separate folder'
    Expect-Throw {Expand-CompanionVerifiedZip $zip $dest $h} 'Existing destination never overwritten'
    $bad=Join-Path $root 'bad.zip';New-FixtureZip $bad ($names+@('../escape.ps1'))
    $other=Join-Path $root 'bad';Expect-Throw {Expand-CompanionVerifiedZip $bad $other (Get-FileHash -LiteralPath $bad).Hash} 'Archive traversal refused'
    Expect (!(Test-Path -LiteralPath $other)) 'Traversal does not create destination'
    $dup=Join-Path $root 'duplicate.zip';New-FixtureZip $dup ($names+@('CORE.PS1'))
    Expect-Throw {Expand-CompanionVerifiedZip $dup $other (Get-FileHash -LiteralPath $dup).Hash} 'Case-insensitive duplicate refused'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
$private.assets[0].name='DediDeck_v0.9.5.1_Minecraft_Bedrock_Private_Test.zip'
Expect (!(Select-CompanionRelease @($private) $script:companionVersion)) 'Private Bedrock archive rejected'

Write-Host "Passed $script:passed checks. No network traffic generated."
