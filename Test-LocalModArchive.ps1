# Offline archive fixtures: no API, network, account, or actual game files.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
. (Join-Path $PSScriptRoot 'LocalModArchive-Core.ps1')
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw ('FAIL: '+$message)};$script:passed++;Write-Host ('PASS: '+$message)}
function Reject([scriptblock]$action,[string]$message){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Expect $failed $message}
Reject {Assert-LocalModFilename '../mod.pak'} 'Traversal filename rejected'
Reject {Assert-LocalModFilename 'CON.pak'} 'Device filename rejected'
Reject {Assert-LocalModFilename 'mod.exe'} 'Executable refused'
Reject {Assert-LocalModGame 'another-game'} 'Only ICARUS local mods supported'
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckLocalArchive_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function New-FixtureArchive([string]$name,[string[]]$entries){
    $path=Join-Path $root $name;$a=[IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
    try{foreach($n in $entries){$entry=$a.CreateEntry($n);$writer=New-Object IO.StreamWriter($entry.Open());try{$writer.Write('synthetic package only')}finally{$writer.Dispose()}}}finally{$a.Dispose()}
    return $path
}
try{
    $state=[hashtable]::Synchronized(@{Cancel=$false;Bytes=0L;Total=0L;Message=''})
    $stage=Join-Path $root 'stage'
    $good=New-FixtureArchive 'good.zip' @('mods/Example.pak','readme.txt')
    $before=Get-TransferHash $good
    $saved=Import-LocalModArchive $good $stage 'icarus' $state
    Expect ($saved.Count -eq 1) 'Manual ZIP exposes one PAK'
    $packages=@(Get-LocalStagedPackages $stage)
    Expect ($packages.Count -eq 1 -and $packages[0].Name -eq 'Example.pak') 'Local library enumerates package receipt'
    Expect ($packages[0].Hash -eq (Get-TransferHash $packages[0].Path)) 'Staged SHA-256 matches bytes'
    Expect ($packages[0].ModId -eq 0 -and $packages[0].FileId -eq 0) 'Manual imports never claim Nexus identity'
    Expect ((Get-TransferHash $good) -eq $before) 'Original ZIP unchanged'
    Expect (!(Test-Path -LiteralPath (Join-Path $saved.Folder 'packages/readme.txt'))) 'Non-PAK entry not extracted'
    $raw=Join-Path $root 'Raw.pak';[IO.File]::WriteAllText($raw,'raw fixture')
    Expect ((Import-LocalModArchive $raw $stage 'icarus' $state).Count -eq 1) 'Raw PAK staged'
    [IO.File]::AppendAllText($packages[0].Path,'tampered')
    Expect (@(Get-LocalStagedPackages $stage|Where-Object Name -eq 'Example.pak').Count -eq 0) 'Altered staged PAK not trusted'
    $bad=New-FixtureArchive 'bad.zip' @('../Escape.pak')
    Reject {Import-LocalModArchive $bad $stage 'icarus' $state} 'Traversal ZIP blocked'
    Expect (!(Test-Path -LiteralPath (Join-Path $root 'Escape.pak'))) 'No traversal output'
    $dupe=New-FixtureArchive 'dupe.zip' @('a/Example.pak','b/example.pak')
    Reject {Import-LocalModArchive $dupe $stage 'icarus' $state} 'Duplicate flattened filename blocked'
    $io=New-FixtureArchive 'io.zip' @('Example.pak','Example.ucas')
    Reject {Import-LocalModArchive $io $stage 'icarus' $state} 'IoStore blocked'
    $empty=New-FixtureArchive 'empty.zip' @('readme.txt')
    Reject {Import-LocalModArchive $empty $stage 'icarus' $state} 'No supported PAK blocked'
    $state.Cancel=$true
    Reject {Import-LocalModArchive $good $stage 'icarus' $state} 'Cancellation prevents activation'
    Expect (@(Get-ChildItem -LiteralPath $stage -Directory|Where-Object Name -like '*.partial').Count -eq 0) 'Failed and cancelled imports clean partial folders'
    foreach($f in @('Nexus-Core.ps1','Nexus-Browser-Core.ps1','Nexus-UI.ps1','NexusDialog.xaml')){Expect (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $f))) ('No private API component: '+$f)}
}finally{Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue}
Write-Host "Local archive tests passed: $script:passed"
