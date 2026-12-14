# Shared file operations; no GUI dependencies. Windows PowerShell 5.1.
function Get-ServerProcesses {
    @(Get-Process -Name 'IcarusServer','IcarusServer-Win64-Shipping','IcarusServer-Win64-Development','IcarusServer-Win64-Test' -ErrorAction SilentlyContinue)
}
function Assert-Offline { if (@(Get-ServerProcesses).Count) { throw 'Stop all ICARUS dedicated server processes before this operation.' } }
function Get-Settings([string]$Path) {
    $result=@{}; $inside=$false
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        foreach($line in [IO.File]::ReadAllLines($Path)) {
            if ($line -match '^\s*\[(.+)\]\s*$') { $inside=($Matches[1] -eq '/Script/Icarus.DedicatedServerSettings'); continue }
            if ($inside -and $line -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=(.*)$') { $result[$Matches[1]]=$Matches[2] }
        }
    }
    return $result
}
function Set-Settings([string]$Path,[hashtable]$Values) {
    Assert-Offline
    foreach($key in $Values.Keys) {
        if ($key -notmatch '^[A-Za-z][A-Za-z0-9_]*$' -or [string]$Values[$key] -match '[\r\n\x00]') { throw 'Invalid configuration value.' }
    }
    $lines=New-Object 'System.Collections.Generic.List[string]'
    $seen=@{}; $inside=$false; $found=$false
    $old=@(); if(Test-Path -LiteralPath $Path -PathType Leaf){$old=[IO.File]::ReadAllLines($Path)}
    foreach($line in $old) {
        if($line -match '^\s*\[(.+)\]\s*$') {
            if($inside){foreach($k in ($Values.Keys | Sort-Object)){if(!$seen.ContainsKey($k)){$lines.Add("$k=$($Values[$k])");$seen[$k]=$true}}}
            $inside=($Matches[1] -eq '/Script/Icarus.DedicatedServerSettings'); if($inside){$found=$true}
        }
        if($inside -and $line -match '^\s*([A-Za-z][A-Za-z0-9_]*)\s*=') {
            $k=$Matches[1]; if($Values.ContainsKey($k)){if(!$seen.ContainsKey($k)){$lines.Add("$k=$($Values[$k])");$seen[$k]=$true};continue}
        }
        $lines.Add($line)
    }
    if(!$found){$lines.Add('[/Script/Icarus.DedicatedServerSettings]')}
    foreach($k in ($Values.Keys | Sort-Object)){if(!$seen.ContainsKey($k)){$lines.Add("$k=$($Values[$k])")}}
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
    $tmp=$Path+'.'+[guid]::NewGuid()+'.tmp'
    try {
        [IO.File]::WriteAllLines($tmp,$lines.ToArray(),(New-Object Text.UTF8Encoding($false)))
        if(Test-Path -LiteralPath $Path){[IO.File]::Replace($tmp,$Path,[NullString]::Value)}else{[IO.File]::Move($tmp,$Path)}
    } finally {if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}
function Copy-Verified([string]$Source,[string]$Destination) {
    if(Test-Path -LiteralPath $Destination){throw 'Destination already exists; no overwrite performed.'}
    $hash=(Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash
    $tmp=$Destination+'.'+[guid]::NewGuid()+'.tmp'
    try {
        [IO.File]::Copy($Source,$tmp,$false)
        if((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $hash -or (Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne $hash){throw 'File changed or verification failed.'}
        [IO.File]::Move($tmp,$Destination)
        return $hash
    }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
}
function New-WorldBackup([string]$Worlds,[string]$Backups) {
    Assert-Offline
    if(!(Test-Path -LiteralPath $Worlds)){return $null}
    $files=@(Get-ChildItem -LiteralPath $Worlds -File -Recurse -Force)
    if(!$files.Count){return $null}
    New-Item -ItemType Directory -Path $Backups -Force | Out-Null
    $name='Worlds_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+([guid]::NewGuid().ToString('N').Substring(0,6))
    $dest=Join-Path $Backups $name; $temp=$dest+'.partial'
    New-Item -ItemType Directory -Path $temp | Out-Null
    $manifest=@()
    try {
        foreach($f in $files){
            if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked file in worlds directory; backup cancelled.'}
            $rel=$f.FullName.Substring($Worlds.TrimEnd('\').Length).TrimStart('\')
            $target=Join-Path $temp $rel
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            $h=Copy-Verified $f.FullName $target
            $manifest+= [pscustomobject]@{file=$rel;sha256=$h}
        }
        ConvertTo-Json -InputObject @($manifest) -Depth 3 | Set-Content -LiteralPath (Join-Path $temp '_manifest.json') -Encoding UTF8
        Assert-Offline
        [IO.Directory]::Move($temp,$dest)
        return $dest
    }catch{throw ('Backup incomplete; retained as .partial. '+$_.Exception.Message)}
}
function New-Password {
    $rng=[Security.Cryptography.RandomNumberGenerator]::Create(); $bytes=New-Object byte[] 18
    try{$rng.GetBytes($bytes);return [Convert]::ToBase64String($bytes).Replace('+','A').Replace('/','B')}finally{$rng.Dispose()}
}
