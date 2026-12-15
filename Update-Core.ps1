# Official GitHub beta release discovery and side-by-side installation. No credentials or telemetry.
$script:companionVersion=[version]'0.9.0.24'
$script:companionRepo='https://github.com/otopccut-oss/ICARUS-Server-Companion'
function Select-CompanionRelease($Releases,[version]$Current){
    $candidates=@()
    foreach($r in $Releases){
        if($r.draft -ne $false){continue}
        if(!([string]$r.tag_name -cmatch '^v(\d+\.\d+\.\d+(?:\.\d+)?)(?:-beta)?$')){continue}
        try{$v=[version]$Matches[1]}catch{continue}
        if($v -le $Current){continue}
        $name='ICARUS_Server_Companion_v'+$v.ToString()+'_Public_Beta.zip'
        $expected=$script:companionRepo+'/releases/download/'+$r.tag_name+'/'+$name
        $assets=@($r.assets|Where-Object{$_.name -ceq $name -and $_.state -eq 'uploaded' -and $_.browser_download_url -ceq $expected -and [string]$_.digest -match '^sha256:[a-f0-9]{64}$' -and $_.size -gt 0 -and $_.size -le 25MB})
        if($assets.Count -ne 1){continue}
        $a=$assets[0];$notes=[string]$r.body;if($notes.Length -gt 3500){$notes=$notes.Substring(0,3500)+' ...'}
        $candidates+=[pscustomobject]@{Version=$v.ToString();Tag=[string]$r.tag_name;Url=[string]$a.browser_download_url;Hash=([string]$a.digest).Substring(7);Bytes=[long]$a.size;Notes=$notes}
    }
    return ($candidates|Sort-Object { [version]$_.Version } -Descending|Select-Object -First 1)
}
function Find-CompanionRelease {
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    # List releases, not /latest, because public betas are prereleases.
    $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/otopccut-oss/ICARUS-Server-Companion/releases?per_page=30' -Headers @{'User-Agent'='ICARUS-Server-Companion';Accept='application/vnd.github+json'} -TimeoutSec 20
    return (Select-CompanionRelease $r $script:companionVersion)
}
function Expand-CompanionVerifiedZip([string]$Zip,[string]$Destination,[string]$Hash){
    if($Hash -notmatch '^[a-fA-F0-9]{64}$' -or (Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash -ne $Hash){throw 'Update SHA-256 mismatch; no installation performed.'}
    if(Test-Path -LiteralPath $Destination){throw 'Update destination already exists; no overwrite performed.'}
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive=[IO.Compression.ZipFile]::OpenRead($Zip)
    try{
        $seen=@{};$total=0L
        if($archive.Entries.Count -lt 1 -or $archive.Entries.Count -gt 150){throw 'Unexpected update archive entry count.'}
        foreach($entry in $archive.Entries){
            $n=$entry.FullName
            # Distribution packages have flat, ordinary files only. No directory, alternate stream, traversal or duplicate paths.
            if($n -notmatch '^(?:\.gitignore|kofi-support\.svg|[A-Za-z0-9][A-Za-z0-9._-]{0,120}\.(?:ps1|bat|json|xaml|cs|md|ico|txt)|LICENSE)\z' -or $n -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])\.' -or $seen.ContainsKey($n)){throw 'Unexpected or duplicate update archive path.'}
            $seen[$n]=$true;$total+=$entry.Length
            if($entry.Length -gt 10MB -or $total -gt 50MB){throw 'Update archive exceeds expansion limits.'}
        }
        foreach($required in @('Companion.ps1','Start-Companion.bat','Core.ps1','ModernShell.xaml','NativePages.cs','Update-Core.ps1')){if(!$seen.ContainsKey($required)){throw 'Update archive is missing required application files.'}}
        New-Item -ItemType Directory -Path $Destination -ErrorAction Stop|Out-Null
        foreach($entry in $archive.Entries){[IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $Destination $entry.FullName),$false)}
    }finally{$archive.Dispose()}
}
function Install-CompanionSideBySide($Release,[string]$Base){
    if([string]$Release.Tag -cnotmatch '^v\d+\.\d+\.\d+(?:\.\d+)?(?:-beta)?$' -or [version]$Release.Version -le $script:companionVersion){throw 'Invalid update version.'}
    $name='ICARUS_Server_Companion_v'+$Release.Version+'_Public_Beta.zip'
    if($Release.Url -cne ($script:companionRepo+'/releases/download/'+$Release.Tag+'/'+$name) -or $Release.Bytes -le 0 -or $Release.Bytes -gt 25MB){throw 'Invalid official update asset.'}
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    Assert-AutoOrdinaryAncestors $Base
    New-Item -ItemType Directory -Path $Base -Force|Out-Null
    $dest=Join-Path $Base ('v'+$Release.Version+'_'+[guid]::NewGuid().ToString('N').Substring(0,8));$zip=$dest+'.zip.partial';$stage=$dest+'.partial'
    try{
        Invoke-WebRequest -UseBasicParsing -Uri $Release.Url -OutFile $zip -TimeoutSec 120 -MaximumRedirection 5
        if((Get-Item -LiteralPath $zip).Length -ne $Release.Bytes){throw 'Update size mismatch.'}
        Expand-CompanionVerifiedZip $zip $stage $Release.Hash
        [IO.Directory]::Move($stage,$dest)
        return $dest
    }finally{if(Test-Path -LiteralPath $zip){Remove-Item -LiteralPath $zip -Force};# Failed partial staging is never launched or reused.
    }
}
