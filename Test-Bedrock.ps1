# Offline fixtures. Never launch an executable or access actual Minecraft paths.
$ErrorActionPreference='Stop'
foreach($file in @('Core.ps1','GameCatalog-Core.ps1','Fleet-Core.ps1','Valheim-Core.ps1','Minecraft-Core.ps1','Bedrock-Core.ps1')){. (Join-Path $PSScriptRoot $file)}
function Expect($ok,[string]$message){if(!$ok){throw ('FAIL: '+$message)};Write-Host ('PASS: '+$message)}
function Expect-Throw([scriptblock]$action,[string]$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Expect $failed $message}
function Get-Process {param($Name,$ErrorAction) return $null}
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
function Make-FixtureZip([string]$Path,[switch]$Unsafe){
    $z=[IO.Compression.ZipFile]::Open($Path,[IO.Compression.ZipArchiveMode]::Create)
    try{
        $data=New-Object byte[] 1024;$data[0]=77;$data[1]=90
        $e=$z.CreateEntry('bedrock_server.exe');$stream=$e.Open();try{$stream.Write($data,0,$data.Length)}finally{$stream.Dispose()}
        $entries=@{'server.properties'='server-name=Fixture';'allowlist.json'='[]';'permissions.json'='[]';'behavior_packs/vanilla/manifest.json'='{}'}
        if($Unsafe){$entries['../escape.txt']='unsafe'}
        foreach($key in $entries.Keys){$e=$z.CreateEntry($key);$stream=$e.Open();try{$bytes=[Text.Encoding]::UTF8.GetBytes($entries[$key]);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}}
    }finally{$z.Dispose()}
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckBedrock_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $layout=Get-BedrockLayout $root
    Expect (!(Test-Path -LiteralPath $layout.Root)) 'Layout calculation creates no files'
    Expect (!(Test-BedrockTerms $layout)) 'No implicit terms acceptance'
    Expect-Throw {Set-BedrockTerms $layout $false} 'Explicit terms required'
    $s=New-BedrockSettings
    Expect ($s.Port -eq 19132 -and $s.PortV6 -eq 19133 -and $s.LAN) 'Native defaults'
    $s.Port=22000;$s.PortV6=22001
    Expect (@(Get-BedrockReservedPorts $s).Count -eq 4) 'LAN discovery reserves default and custom ports'
    $s.LAN=$false;Expect (@(Get-BedrockReservedPorts $s).Count -eq 2) 'Custom ports with LAN disabled'
    $bad=New-BedrockSettings;$bad.World='..';Expect-Throw {ConvertTo-BedrockSettings $bad} 'Unsafe world folder rejected'
    $bad=New-BedrockSettings;$bad.PortV6=$bad.Port;Expect-Throw {ConvertTo-BedrockSettings $bad} 'Duplicate port rejected'
    $bad=New-BedrockSettings;$bad.AllowList=$true;Expect-Throw {ConvertTo-BedrockSettings $bad} 'Empty enabled allowlist rejected'
    $s.AllowList=$true;$s.Gamertags=@('Fixture Player','fixture player');$s=ConvertTo-BedrockSettings $s
    Expect ($s.Gamertags.Count -eq 1) 'Gamertags deduplicated'
    $props=Get-BedrockPropertiesText @('custom-property=keep','online-mode=false','server-port=99') $s
    Expect ($props -match 'custom-property=keep' -and $props -match 'online-mode=true' -and $props -match 'transport=nethernet' -and $props -notmatch 'server-port=99') 'Native properties preserved and managed safety applied'
    $url='https://www.minecraft.net/bedrockdedicatedserver/bin-win/bedrock-server-1.26.71.1.zip'
    $release=ConvertFrom-BedrockLinks @{result=@{links=@(@{downloadType='serverBedrockWindows';downloadUrl=$url})}}
    Expect ($release.Version -eq '1.26.71.1') 'Official stable metadata fixture'
    Expect-Throw {ConvertTo-BedrockRelease ($url.Replace('www.minecraft.net','example.org'))} 'Foreign source rejected'
    Expect-Throw {ConvertTo-BedrockRelease ($url.Replace('bin-win','bin-linux'))} 'Linux archive rejected'
    Expect-Throw {Get-BedrockZipRelativePath '../escape.txt'} 'ZIP traversal rejected'
    Expect-Throw {Get-BedrockZipRelativePath 'dir/CON.txt'} 'Windows device path rejected'
    Expect-Throw {Get-BedrockZipRelativePath 'file.txt:ads'} 'Alternate stream rejected'
    $zip=Join-Path $root 'bedrock-server-1.26.71.1.zip';Make-FixtureZip $zip
    Set-BedrockTerms $layout $true;Expect (Test-BedrockTerms $layout) 'Explicit terms recorded'
    $m=Install-BedrockRelease $layout $release $zip
    Expect ($m.Version -eq '1.26.71.1' -and $m.Source -eq 'User supplied ZIP') 'Staged fixture activated'
    Write-BedrockConfiguration $layout $m $s
    $s=Save-BedrockProfile $layout $s
    Expect ((Read-BedrockProfile $layout).Port -eq 22000) 'Independent profile round trip'
    $world=Join-Path $m.Directory 'worlds\Fixture';[void][IO.Directory]::CreateDirectory((Join-Path $world 'db'))
    [IO.File]::WriteAllText((Join-Path $world 'level.dat'),'test-world')
    [IO.File]::WriteAllText((Join-Path $world 'db\001.ldb'),'fixture-db')
    $backup=New-BedrockBackup $layout
    Expect (Test-Path -LiteralPath (Join-Path $backup '_manifest.json')) 'Verified world backup manifest'
    $nextZip=Join-Path $root 'bedrock-server-1.26.72.1.zip';Make-FixtureZip $nextZip
    $next=Install-BedrockRelease $layout @{Version='1.26.72.1'} $nextZip
    Expect ($next.Version -eq '1.26.72.1' -and $next.Directory -cne $m.Directory -and (Test-Path -LiteralPath (Join-Path $next.Directory 'worlds\Fixture\db\001.ldb')) -and (Test-Path -LiteralPath (Join-Path $m.Directory 'worlds\Fixture\db\001.ldb'))) 'Upgrade migrates worlds without touching previous release'
    Expect-Throw {Install-BedrockRelease $layout $release $zip} 'Downgrade prevented'
    $badZip=Join-Path $root 'bedrock-server-1.26.73.1.zip';Make-FixtureZip $badZip -Unsafe
    Expect-Throw {Install-BedrockRelease $layout @{Version='1.26.73.1'} $badZip} 'Unsafe archive refused'
    Expect ((Read-BedrockInstalled $layout -Verify).Directory -ceq $next.Directory) 'Failed update keeps active installation'
    $source=Join-Path $root 'localworld';[void][IO.Directory]::CreateDirectory((Join-Path $source 'db'));[IO.File]::WriteAllText((Join-Path $source 'level.dat'),'local')
    [IO.File]::WriteAllText((Join-Path $source 'db\001.ldb'),'data')
    $copied=Import-BedrockWorld $layout $source 'Imported'
    Expect ((Test-Path -LiteralPath (Join-Path $copied 'level.dat')) -and (Test-Path -LiteralPath (Join-Path $source 'level.dat'))) 'Import copies source without removing it'
    Expect-Throw {Import-BedrockWorld $layout $source 'Imported'} 'Existing world never overwritten'
    [IO.File]::AppendAllText((Join-Path $next.Directory 'behavior_packs\vanilla\manifest.json'),'changed')
    Expect-Throw {Assert-BedrockStockPacks $next} 'Custom shared packs block automatic update'
    [IO.File]::AppendAllText($next.Exe,'changed')
    Expect-Throw {Read-BedrockInstalled $layout -Verify} 'Changed binary rejected'
    if(!('DediDeckBedrockProcess' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'BedrockProcess.cs')}
    Expect ([DediDeckBedrockProcess]::IsReadyLine('[2026-12-21 10:05:00:000 INFO] Server started.')) 'Native ready marker'
    Expect (![DediDeckBedrockProcess]::IsReadyLine('Server starting')) 'Starting is not ready'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host 'PASS: Bedrock offline fixtures.'
