# Local UI preferences and stop confirmation wording. No server or network writes.
function New-CompanionAppearance { [pscustomobject]@{Language='en';Scale=100;HighContrast=$false;Chosen=$false} }
function ConvertTo-CompanionAppearance($Value){
    $r=New-CompanionAppearance
    if($null -eq $Value){return $r}
    if($Value.Language -is [string] -and $Value.Language -cin @('en','af','de','es','fr')){$r.Language=$Value.Language}
    # Legacy zoom preferences are intentionally ignored until responsive scaling is ready.
    if($Value.HighContrast -is [bool]){$r.HighContrast=$Value.HighContrast}
    if($Value.Chosen -is [bool] -and $Value.Language -ceq $r.Language){$r.Chosen=$Value.Chosen}
    return $r
}
function Read-CompanionAppearance([string]$Path){
    try{if($Path -and (Test-Path -LiteralPath $Path -PathType Leaf)){return (ConvertTo-CompanionAppearance (Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json))}}catch{}
    return (New-CompanionAppearance)
}
function Save-CompanionAppearance([string]$Path,$Value){
    if(!$Path){throw 'Appearance preference path unavailable.'}
    $value=ConvertTo-CompanionAppearance $Value
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllText($temp,($value|ConvertTo-Json -Compress),(New-Object Text.UTF8Encoding($false)))
        if([IO.File]::Exists($Path)){[IO.File]::Replace($temp,$Path,[NullString]::Value)}else{[IO.File]::Move($temp,$Path)}
    }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function Get-StopOccupancyText($Sample,[datetime]$Now){
    try{
        if($null -ne $Sample -and $null -ne $Sample.Count -and $Sample.Count -is [int] -and $Sample.Count -ge 0 -and $Sample.Count -le 255 -and $null -ne $Sample.At){
            $age=($Now-[datetime]$Sample.At).TotalSeconds
            if($age -ge -1 -and $age -le 10){
                if($Sample.Count -gt 0){return ('WARNING: The server reports {0} connected player(s). Stopping it may disconnect them. Wait for everyone to leave and save safely.' -f $Sample.Count)}
                return 'The server reports zero connected players. Steam queries can omit players; this is not proof that the world is saved or empty.'
            }
        }
    }catch{}
    return 'WARNING: Player status is unavailable. Players may still be connected. Verify in game before stopping.'
}
