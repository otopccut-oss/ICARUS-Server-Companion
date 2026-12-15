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
    # Server-info and player-list counts are independent, non-authoritative snapshots.
    # Even agreeing zero counts cannot establish that the world is empty or saved.
    try{
        if($null -ne $Sample -and $null -ne $Sample.At){
            $age=($Now-[datetime]$Sample.At).TotalSeconds
            if($age -ge -1 -and $age -le 10){
                $counts=@()
                foreach($count in @($Sample.Count,$Sample.PlayerCount)){
                    if($count -is [int] -and $count -ge 0 -and $count -le 255){$counts+= $count}
                }
                if($counts.Count){
                    $highest=($counts|Measure-Object -Maximum).Maximum
                    if($highest -gt 0){return ('WARNING: A fresh Steam query reports {0} connected player(s). Other players may also be present. Stopping the server may disconnect them. Wait for everyone to leave and save safely.' -f $highest)}
                    if($counts.Count -eq 2){return 'WARNING: Both Steam queries report zero connected players, but players may still be connected. Verify in game; zero is not proof of an empty or saved world.'}
                    return 'WARNING: One Steam query reports zero connected players; the other count is unavailable. Players may still be connected. Verify in game before stopping.'
                }
            }
        }
    }catch{}
    return 'WARNING: Player status is unavailable. Players may still be connected. Verify in game before stopping.'
}
