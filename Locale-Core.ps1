# English resource foundation for new maintenance controls. Full UI translation is future work.
$script:maintenanceStrings=[pscustomobject]@{}
try{$script:maintenanceStrings=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Locale-en.json') -Raw -Encoding UTF8|ConvertFrom-Json}catch{}
function Get-MaintenanceText([string]$Key,[string]$Fallback){
    $entry=$script:maintenanceStrings.PSObject.Properties[$Key]
    if($entry -and $entry.Value -is [string] -and $entry.Value.Trim()){return $entry.Value}
    return $Fallback
}
