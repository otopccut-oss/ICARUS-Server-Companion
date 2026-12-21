# Offline disposable fixtures only. No real game files or Nexus requests.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Core.ps1')
. (Join-Path $PSScriptRoot 'Transfer-Core.ps1')
. (Join-Path $PSScriptRoot 'ModCentre-Core.ps1')
. (Join-Path $PSScriptRoot 'ModProfile-Core.ps1')
Assert-TransferOffline
$script:checks=0
function Expect($Condition,[string]$Message){if(!$Condition){throw "FAIL: $Message"};$script:checks++;Write-Host "PASS: $Message"}
function Reject([scriptblock]$Action,[string]$Message){$rejected=$false;try{& $Action|Out-Null}catch{$rejected=$true};Expect $rejected $Message}
function Put([string]$Path,[string]$Text){[IO.File]::WriteAllText($Path,$Text)}
function Clone-Profile($p){return ($p|ConvertTo-Json -Depth 6|ConvertFrom-Json)}
$root=Join-Path ([IO.Path]::GetTempPath()) ('DediDeckProfileTest_'+[guid]::NewGuid().ToString('N'))
try{
    $source=Join-Path $root 'source';$game=Join-Path $root 'client';$target=Join-Path $game 'Icarus\Content\Paks\mods';$backups=Join-Path $root 'backups'
    [void][IO.Directory]::CreateDirectory($source);[void][IO.Directory]::CreateDirectory($target)
    Put (Join-Path $game 'Icarus.exe') 'synthetic launcher - never executed'
    Put (Join-Path $source 'Alpha.pak') 'same';Put (Join-Path $source 'Beta.pak') 'new version';Put (Join-Path $source 'Gamma.pak') 'missing version'
    Put (Join-Path $target 'Alpha.pak') 'same';Put (Join-Path $target 'Beta.pak') 'old version';Put (Join-Path $target 'Extra.pak') 'extra';Put (Join-Path $target 'notes.txt') 'untouched'
    $receipt=[pscustomobject]@{Name='Beta.pak';Hash=(Get-TransferHash (Join-Path $source 'Beta.pak'));ModId=42;FileId=77;Path=(Join-Path $source 'Beta.pak')}
    $profile=New-ModProfile $source @($receipt)
    Expect ($profile.Mods.Count -eq 3 -and $profile.Mods[1].NexusModId -eq 42 -and !$profile.Mods[0].NexusModId) 'Profile includes accurate hashes and only matched optional Nexus reference'
    $path=Join-Path $root 'profile.json';[void](Save-ModProfile $profile $path);$loaded=Read-ModProfile $path
    Expect (($loaded|ConvertTo-Json -Depth 5 -Compress) -ceq ($profile|ConvertTo-Json -Depth 5 -Compress)) 'Profile round-trip preserves metadata'
    $raw=Get-Content -LiteralPath $path -Raw
    Expect (!$raw.Contains($root) -and $raw -notmatch '(?i)password|apikey|token|path|https?://') 'Metadata export omits local paths, credentials and URLs'
    Reject {Save-ModProfile $profile $path} 'Existing profile is never overwritten'
    $invalid=Clone-Profile $profile;$invalid.Game='other';Reject {ConvertTo-ValidatedModProfile $invalid} 'Wrong game rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0].Name='..\outside.pak';Reject {ConvertTo-ValidatedModProfile $invalid} 'Traversal rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0].Name='NUL .pak';Reject {ConvertTo-ValidatedModProfile $invalid} 'Reserved device name rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0].SHA256='garbage';Reject {ConvertTo-ValidatedModProfile $invalid} 'Invalid SHA-256 rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0].Bytes=-1;Reject {ConvertTo-ValidatedModProfile $invalid} 'Invalid length rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0].NexusModId=42;Reject {ConvertTo-ValidatedModProfile $invalid} 'Incomplete Nexus link rejected'
    $invalid=Clone-Profile $profile;$invalid.Mods[0]|Add-Member NoteProperty URL 'https://example.com/payload';Reject {ConvertTo-ValidatedModProfile $invalid} 'Arbitrary incoming URL field refused'
    $invalid=Clone-Profile $profile;$invalid.Mods+=@($invalid.Mods[0]);Reject {ConvertTo-ValidatedModProfile $invalid} 'Duplicate name rejected'
    Put (Join-Path $game 'IcarusServer.exe') 'dedicated server marker';Reject {Get-ModProfileClientFolder $game} 'Server installation rejected as client target';Remove-Item -LiteralPath (Join-Path $game 'IcarusServer.exe')
    $plan=New-ModProfilePlan $loaded $game '' @() $false
    Expect ($plan.Matches -eq 1 -and $plan.MissingSources -eq 2 -and $plan.Extras -eq 1 -and !$plan.CanApply) 'Missing/version mismatch and extras distinguished; incomplete plan blocked'
    $plan=New-ModProfilePlan $loaded $game '' @($receipt) $false
    Expect ($plan.MissingSources -eq 1 -and !$plan.CanApply) 'Verified staged source resolves only its own PAK'
    $plan=New-ModProfilePlan $loaded $game $source @() $false
    Expect ($plan.CanApply -and $plan.Changes -eq 2 -and $plan.Extras -eq 1) 'Trusted source resolves both changes; extra kept'
    Put (Join-Path $source 'Gamma.pak') 'changed'
    Reject {Invoke-ModProfilePlan $loaded $game $source @() $false $plan $backups} 'Changed source rejected after preview'
    Expect (!(Test-Path -LiteralPath (Join-Path $target 'Gamma.pak'))) 'No partial changes on source mismatch'
    Put (Join-Path $source 'Gamma.pak') 'missing version'
    $plan=New-ModProfilePlan $loaded $game $source @() $false
    $backup=Invoke-ModProfilePlan $loaded $game $source @() $false $plan $backups
    Expect ((Get-TransferHash (Join-Path $target 'Beta.pak')) -eq $profile.Mods[1].SHA256) 'Replacement fingerprint verified'
    Expect ((Test-Path -LiteralPath (Join-Path $target 'Extra.pak')) -and (Get-Content -LiteralPath (Join-Path $target 'notes.txt') -Raw) -eq 'untouched') 'Extra PAK and non-PAK stay untouched by default'
    $after=New-ModProfilePlan $loaded $game $source @() $false
    Expect ($after.Matches -eq 3 -and !$after.AllMatch -and !$after.CanApply) 'Not an exact match while extras remain'
    $mirror=New-ModProfilePlan $loaded $game $source @() $true
    Expect ($mirror.Changes -eq 1 -and $mirror.CanApply) 'Explicit exact mirror selects extra only'
    $mirrorBackup=Invoke-ModProfilePlan $loaded $game $source @() $true $mirror $backups
    Expect ((New-ModProfilePlan $loaded $game '' @() $false).AllMatch) 'Exact PAK match verified after opt-in cleanup'
    Expect (Test-Path -LiteralPath (Join-Path $mirrorBackup 'before\Extra.pak')) 'Extra retained in backup'
    $restore=@(New-ModProfileRestorePlan (Join-Path $mirrorBackup 'transfer.json') $game $backups)
    [void](Invoke-Transfer $restore $target $backups 'Mods')
    Expect (Test-Path -LiteralPath (Join-Path $target 'Extra.pak')) 'Restore returns removed extra'
    Put (Join-Path $target 'Beta.pak') 'later edit'
    Reject {New-ModProfileRestorePlan (Join-Path $backup 'transfer.json') $game $backups} 'Restore refuses to overwrite later changes'
    $empty=[pscustomobject]@{Schema=1;Game='icarus';Mods=@()}
    Reject {New-ModProfilePlan $empty $game '' @() $true} 'Empty profile cannot clear client'
    $normal=New-ModProfilePlan $empty $game '' @() $false
    Expect (!$normal.CanApply -and $normal.Extras -gt 0) 'Empty profile compares without changes'
    Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'ModProfileDialog.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    foreach($id in @('ExportProfile','OpenProfile','ClientRoot','StageFile','Compare','Results','ExactMirror','Apply','Restore','Status')){Expect ($null -ne $w.FindName($id)) "WPF control $id"}
    $w.Close()
    Write-Host "PASS: $script:checks mod profile assertions."
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
