# Local WPF tests: no game processes, API access, file transfers, or credentials.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName WindowsBase,PresentationCore,PresentationFramework,System.Xaml
. (Join-Path $PSScriptRoot 'ContextTips.ps1')
function Expect($Condition,[string]$Message){if(!$Condition){throw $Message}}
$files=@('ModernShell.xaml','SimpleModsDialog.xaml','ModProfileDialog.xaml','AppearanceDialog.xaml','BeginnerTutorial.xaml','ModernDialog.xaml','GameLibraryDialog.xaml','ServerMaintenanceDialog.xaml','ValheimWorkspace.xaml','WindroseWorkspace.xaml','MinecraftWorkspace.xaml','BedrockWorkspace.xaml')
$checked=0
foreach($file in $files){
    $path=Join-Path $PSScriptRoot $file
    [xml]$doc=Get-Content -LiteralPath $path -Raw -Encoding UTF8
    $ns=New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $ns.AddNamespace('w','http://schemas.microsoft.com/winfx/2006/xaml/presentation')
    $ns.AddNamespace('x','http://schemas.microsoft.com/winfx/2006/xaml')
    $actions=@($doc.SelectNodes('//w:Button[@x:Name] | //w:CheckBox[@x:Name] | //w:RadioButton[@x:Name]',$ns))
    Expect ($actions.Count -gt 0) "$file must contain named actions"
    foreach($action in $actions){
        $name=$action.GetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml')
        $help=$action.GetAttribute('ToolTip')
        Expect ($help.Length -gt 15) "$file / $name lacks action help"
        Expect ($action.GetAttribute('ToolTipService.ShowOnDisabled') -eq 'True') "$file / $name lacks disabled help"
        Expect ($action.GetAttribute('AutomationProperties.HelpText') -ceq $help) "$file / $name accessibility help mismatch"
        $checked++
    }
    # Main shell runtime is exercised by Test-ModernShell.ps1.
    if($file -eq 'ModernShell.xaml'){continue}
    foreach($theme in @('Dark','Light')){
        $reader=[Xml.XmlReader]::Create($path)
        try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
        try{
            $color=if($theme -eq 'Light'){'#172733'}else{'#E0EDF5'}
            $brush=New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($color))
            $w.Resources['TextBrush']=$brush
            Initialize-ContextTips $w
            foreach($action in $actions){
                $name=$action.GetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml')
                $control=$w.FindName($name)
                Expect ($null -ne $control) "$file / $name missing"
                $control.IsEnabled=$false
                Expect ($control.ToolTip -is [Windows.Controls.ToolTip]) "$file / $name lacks formatted tooltip"
                Expect ($control.ToolTip.Content.Text -ceq $action.GetAttribute('ToolTip')) "$file / $name wrong help"
                Expect ($control.ToolTip.Content.Foreground.Color -eq $brush.Color) "$file / $name wrong theme text"
                Expect ([Windows.Controls.ToolTipService]::GetShowOnDisabled($control)) "$file / $name lacks disabled hover"
                Expect ([Windows.Automation.AutomationProperties]::GetHelpText($control) -ceq $control.ToolTip.Content.Text) "$file / $name accessibility mismatch"
            }
            $row=New-Object Windows.Controls.CheckBox
            Set-DediDeckContextTip $w $row 'Draft only until saved; disabling does not delete a file.'
            Expect ($row.ToolTip.Content.Text -match 'Draft only') 'Dynamic mod row help'
        }finally{$w.Close()}
    }
}
Write-Host "PASS: $checked named actions have contextual help; dialog runtime checks passed in both themes."
