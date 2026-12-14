# Windows-only isolated fixture for the actual CPU controls. No process affinity writes or server launches.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$script:passed=0
function Expect($condition,[string]$message){if(!$condition){throw "FAIL: $message"};$script:passed++;Write-Host "PASS: $message"}
$perf=New-Object Windows.Forms.TabPage
$gold=$muted=$green=[Drawing.Color]::White
function Label($parent,$text,$x,$y,$w,$h,$size,$color){$c=New-Object Windows.Forms.Label;$c.Text=$text;$c.SetBounds($x,$y,$w,$h);$parent.Controls.Add($c);return $c}
function Button($parent,$text,$x,$y,$w,[scriptblock]$action){$c=New-Object Windows.Forms.Button;$c.Text=$text;$c.SetBounds($x,$y,$w,38);$c.Tag=$action;$parent.Controls.Add($c);return $c}
function Check($parent,$text,$x,$y,$w,$value){$c=New-Object Windows.Forms.CheckBox;$c.Text=$text;$c.SetBounds($x,$y,$w,28);$c.Checked=$value;$parent.Controls.Add($c);return $c}
function Log([string]$text){}
try{
    . (Join-Path $PSScriptRoot 'Performance-UI.ps1')
    Expect (!$profileChoice.Enabled -and !$applyProfileButton.Enabled -and !$applyOnStart.Enabled -and !$restoreProfileButton.Enabled) 'All affinity controls disabled before detection'
    Expect ($profileChoice.SelectedItem -eq 'Default' -and !$applyOnStart.Checked) 'Default and opt-out on startup'
    $script:readinessInventory=[pscustomobject]@{Physical=4;Logical=8;InstalledGiB=16;Cpu='Fixture CPU'}
    Update-HardwareReadinessAssessment
    Expect ($readinessAssessment.Text -match 'High performance risk') 'Combined four-core advisory'
    $readinessMode.SelectedIndex=1
    Expect ($readinessAssessment.Text -match 'Performance caution') 'Server-only mode recomputes advice'
    Expect (!$profileChoice.Enabled -and !$applyOnStart.Checked) 'Readiness does not enable affinity'
    $readinessMode.SelectedIndex=0
    $hybrid=Get-CpuProfiles @(
        [pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]1},
        [pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]4},
        [pscustomobject]@{Group=0;EfficiencyClass=2;Mask=[long]10},
        [pscustomobject]@{Group=0;EfficiencyClass=2;Mask=[long]48}
    )
    $uniform=Get-CpuProfiles @([pscustomobject]@{Group=0;EfficiencyClass=0;Mask=[long]3})
    $script:cpuProfiles=$hybrid
    Set-CpuSchedulingControls (Get-CpuSchedulingSupport $hybrid @('GenuineIntel'))
    Expect ($profileChoice.Enabled -and $applyOnStart.Enabled -and $applyProfileButton.Enabled -and $restoreProfileButton.Enabled) 'Supported hybrid enables optional controls'
    Expect ($profileChoice.SelectedItem -eq 'Default' -and !$applyOnStart.Checked) 'Detection does not opt in'
    foreach($case in @(
        @{Topology=$uniform;Vendor='GenuineIntel'},
        @{Topology=$uniform;Vendor='AuthenticAMD'},
        @{Topology=$hybrid;Vendor='AuthenticAMD'},
        @{Topology=$null;Vendor='GenuineIntel'}
    )){
        # Simulate switching from a previously selected supported topology.
        Set-CpuSchedulingControls (Get-CpuSchedulingSupport $hybrid @('GenuineIntel'))
        $profileChoice.SelectedIndex=2;$applyOnStart.Checked=$true
        $script:cpuProfiles=$case.Topology
        Set-CpuSchedulingControls (Get-CpuSchedulingSupport $case.Topology @($case.Vendor))
        Expect ($profileChoice.SelectedItem -eq 'Default' -and !$applyOnStart.Checked) ('Unsupported selection reset: '+$case.Vendor)
        Expect (!$profileChoice.Enabled -and !$applyProfileButton.Enabled -and !$applyOnStart.Enabled -and !$restoreProfileButton.Enabled) 'Unsupported controls disabled'
        Expect ($schedulingLabel.Text -match 'Windows scheduling') 'Plain language fallback explanation'
        Expect ($guardianCheck.Enabled -and $logCheck.Enabled) 'Guardian and telemetry remain available'
        $blocked=$false;try{Set-ServerProfile $null 'Gaming Priority'}catch{$blocked=$_.Exception.Message -match 'optimization unavailable'}
        Expect $blocked 'Backend rejects unsupported request before touching a process'
    }
    Write-Host "$script:passed CPU UI assertions passed. No process affinity or server state changed." -ForegroundColor Green
}finally{$perf.Dispose()}
