# Pure/read-only helpers for the dashboard. No game state writes.
function Get-BoundedLogTail([string]$Path,[int]$MaxBytes=65536,[int]$MaxLines=250){
    if($MaxBytes -lt 1024 -or $MaxBytes -gt 262144 -or $MaxLines -lt 1 -or $MaxLines -gt 1000){throw 'Invalid log preview bounds.'}
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Log preview requires an ordinary file.'}
    $stream=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try{
        $length=$stream.Length;if($length -eq 0){return ''};$offset=[Math]::Max([long]0,($length-$MaxBytes));[void]$stream.Seek($offset,[IO.SeekOrigin]::Begin)
        $buffer=New-Object byte[] ([int]($length-$offset));$read=0
        while($read -lt $buffer.Length){$n=$stream.Read($buffer,$read,$buffer.Length-$read);if(!$n){break};$read+=$n}
        $start=0
        if($offset -gt 0){while($start -lt $read -and $buffer[$start] -ne 10){$start++};if($start -lt $read){$start++}}
        if($read -le $start){return ''}
        $text=[Text.Encoding]::UTF8.GetString($buffer,$start,($read-$start)).TrimStart([char]0xFEFF)
        return ((@($text -split '\r?\n' | Select-Object -Last $MaxLines)) -join "`r`n")
    }finally{$stream.Dispose()}
}
function Get-DashboardBackupInfo([string]$Path){
    if(!(Test-Path -LiteralPath $Path -PathType Container)){return $null}
    $latest=Get-ChildItem -LiteralPath $Path -Directory -Filter 'Worlds_*' -ErrorAction SilentlyContinue | Where-Object{$_.Name -notlike '*.partial' -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Test-Path -LiteralPath (Join-Path $_.FullName '_manifest.json') -PathType Leaf)} | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if($latest){return $latest.LastWriteTime}
    return $null
}
function Get-SetupChecks([string]$Exe,[string]$Config,[string]$Worlds,[string]$Name,[string]$Join,[string]$Admin,[string]$World){
    $installed=Test-Path -LiteralPath $Exe -PathType Leaf
    $configured=(Test-Path -LiteralPath $Config -PathType Leaf) -and $Name -and $Join -and $Admin -and ($Join -cne $Admin)
    $validWorld=$true
    if($World){$validWorld=$World -notmatch '[\\/:*?"<>|\r\n]' -and (Test-Path -LiteralPath (Join-Path $Worlds ($World+'.json')) -PathType Leaf)}
    [pscustomobject]@{Installed=[bool]$installed;Configured=[bool]$configured;WorldValid=[bool]$validWorld}
}
