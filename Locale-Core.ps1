# English resource foundation for new maintenance controls. Full UI translation is future work.
$script:maintenanceStrings=[pscustomobject]@{}
try{$script:maintenanceStrings=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Locale-en.json') -Raw -Encoding UTF8|ConvertFrom-Json}catch{}
function Get-MaintenanceText([string]$Key,[string]$Fallback){
    $entry=$script:maintenanceStrings.PSObject.Properties[$Key]
    if($entry -and $entry.Value -is [string] -and $entry.Value.Trim()){return $entry.Value}
    return $Fallback
}

# The English source strings remain authoritative. Preview resources never change internal page IDs.
function Get-CompanionLocale([string]$Code){
    if($Code -cnotin @('af','de','es','fr')){return @{} }
    $map=@{}
    try{$raw=Get-Content -LiteralPath (Join-Path $PSScriptRoot ('Locale-'+$Code+'.json')) -Raw -Encoding UTF8|ConvertFrom-Json;foreach($item in $raw.PSObject.Properties){if($item.Value -is [string] -and $item.Value.Trim()){$map[$item.Name]=$item.Value}}}catch{}
    return $map
}
function Get-CompanionText([string]$English){
    if($English -ceq 'Mods'){$English='Mod Centre'}
    if($script:companionLocale -and $script:companionLocale.ContainsKey($English)){return [string]$script:companionLocale[$English]}
    return $English
}
