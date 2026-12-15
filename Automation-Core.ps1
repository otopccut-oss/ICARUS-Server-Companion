# Read-only player queries and capped, offline-only automatic backups.
function Read-AutoString([IO.BinaryReader]$Reader) {
    $bytes=New-Object 'System.Collections.Generic.List[byte]'
    while($true){$b=$Reader.ReadByte();if($b -eq 0){break};if($bytes.Count -ge 1024){throw 'Oversized query string.'};$bytes.Add($b)}
    return [Text.Encoding]::UTF8.GetString($bytes.ToArray())
}
function Read-AutoQuery([byte[]]$Packet,[string]$Kind) {
    $s=New-Object IO.MemoryStream(,$Packet);$r=New-Object IO.BinaryReader($s)
    try {
        if($r.ReadInt32() -ne -1){throw 'Split or unsupported Steam packet.'}
        $type=$r.ReadByte()
        if($Kind -eq 'Info'){
            if($type -ne 73){throw 'Not an A2S_INFO reply.'}
            [void]$r.ReadByte();$name=Read-AutoString $r;[void](Read-AutoString $r);$folder=Read-AutoString $r;$game=Read-AutoString $r
            [void]$r.ReadUInt16();$count=$r.ReadByte();$max=$r.ReadByte();$bots=$r.ReadByte()
            if($count -gt $max -or $bots -gt $count){throw 'Invalid occupancy fields.'}
            return [pscustomobject]@{Name=$name;Folder=$folder;Game=$game;Count=[int]$count;Max=[int]$max;Bots=[int]$bots}
        }
        if($type -ne 68){throw 'Not an A2S_PLAYER reply.'}
        $count=$r.ReadByte();$names=@();$sessions=@()
        for($i=0;$i -lt $count;$i++){
            [void]$r.ReadByte();$n=Read-AutoString $r;[void]$r.ReadInt32();$duration=[double]$r.ReadSingle()
            $n=$n -replace '[\p{C}]',' ';$names+=$n
            $seconds=$null;if(![double]::IsNaN($duration) -and ![double]::IsInfinity($duration) -and $duration -ge 0 -and $duration -le 315360000){$seconds=$duration}
            $sessions+=[pscustomobject]@{Name=$n;Seconds=$seconds}
        }
        return [pscustomobject]@{Count=[int]$count;Names=@($names);Sessions=@($sessions)}
    }finally{$r.Dispose();$s.Dispose()}
}
function Invoke-AutoQuery([string]$Address,[int]$Port,[string]$Kind){
    $udp=New-Object Net.Sockets.UdpClient
    try{
        $udp.Client.ReceiveTimeout=1200;$udp.Connect($Address,$Port)
        [byte[]]$req=if($Kind -eq 'Info'){@(255,255,255,255,84)+[Text.Encoding]::ASCII.GetBytes('Source Engine Query')+@(0)}else{@(255,255,255,255,85,255,255,255,255)}
        $remote=New-Object Net.IPEndPoint([Net.IPAddress]::Any,0)
        for($i=0;$i -lt 3;$i++){
            [void]$udp.Send($req,$req.Length);[byte[]]$reply=$udp.Receive([ref]$remote)
            if($reply.Length -eq 9 -and $reply[0] -eq 255 -and $reply[1] -eq 255 -and $reply[2] -eq 255 -and $reply[3] -eq 255 -and $reply[4] -eq 65){
                if($Kind -eq 'Info'){[byte[]]$req=@(255,255,255,255,84)+[Text.Encoding]::ASCII.GetBytes('Source Engine Query')+@(0)+$reply[5..8]}
                else{[byte[]]$req=@(255,255,255,255,85)+$reply[5..8]};continue
            }
            return (Read-AutoQuery $reply $Kind)
        }
        throw 'Repeated query challenge.'
    }finally{$udp.Close()}
}
function Get-AutoPlayerSample([string]$Install,[int]$Port,[switch]$InfoOnly){
    # Do not query another program or a remote host. Check local UDP ownership first.
    $procs=@(Get-ServerProcesses | Where-Object {try{$_.Path -and $_.Path.StartsWith($Install.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)}catch{$false}})
    $endpoints=@(Get-NetUDPEndpoint -LocalPort $Port -ErrorAction Stop | Where-Object{$_.OwningProcess -in $procs.Id -and $_.LocalAddress -match '^\d+\.\d+\.\d+\.\d+$'})
    if(!$endpoints.Count){throw 'No verified local IPv4 server query socket.'}
    $ep=@($endpoints|Where-Object{$_.LocalAddress -in @('0.0.0.0','127.0.0.1')}|Select-Object -First 1)
    if(!$ep.Count){if($endpoints.Count -ne 1){throw 'Multiple query bindings; occupancy unknown.'};$ep=@($endpoints[0])}
    $address=if($ep[0].LocalAddress -eq '0.0.0.0'){'127.0.0.1'}else{$ep[0].LocalAddress}
    $info=Invoke-AutoQuery $address $Port 'Info'
    if(($info.Folder+' '+$info.Game) -notmatch 'icarus'){throw 'Query response does not identify ICARUS.'}
    $names=@();$sessions=@();$complete=$false;$playerCount=$null
    if(!$InfoOnly){try{$players=Invoke-AutoQuery $address $Port 'Players';$playerCount=$players.Count;$names=@($players.Names);$sessions=@($players.Sessions);$complete=($players.Count -eq $info.Count -and @($names|Where-Object{!$_.Trim()}).Count -eq 0 -and @($names|Sort-Object -Unique).Count -eq $names.Count)}catch{}}
    return [pscustomobject]@{Count=$info.Count;PlayerCount=$playerCount;Max=$info.Max;Bots=$info.Bots;Names=$names;Sessions=$sessions;Complete=$complete;At=[datetime]::Now;Pid=[int]$ep[0].OwningProcess}
}
function Assert-AutoOrdinaryAncestors([string]$Path){
    $p=[IO.Path]::GetFullPath($Path)
    while($p){
        if(Test-Path -LiteralPath $p){$item=Get-Item -LiteralPath $p -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked ancestor in backup path.'}}
        $parent=[IO.Directory]::GetParent($p);if(!$parent){break};$p=$parent.FullName
    }
}
function Get-AutoTree([string]$Root){
    $item=Get-Item -LiteralPath $Root -Force -ErrorAction Stop
    if(!$item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Backup requires ordinary directories, not links.'}
    foreach($entry in Get-ChildItem -LiteralPath $Root -Force -ErrorAction Stop){
        if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked entry in backup tree.'}
        if($entry.PSIsContainer){Get-AutoTree $entry.FullName}else{$entry}
    }
}
function Get-AutoBackupDecision([bool]$Enabled,[datetime]$Now,[datetime]$Due,[bool]$Busy,[bool]$Online){
    if(!$Enabled){return 'Disabled'};if($Now -lt $Due){return 'Waiting'};if($Busy -or $Online){return 'Deferred'};return 'Ready'
}
# Only complete, strictly named, hash-verified automatic copies are eligible.
function Test-AutoRotationCandidate($Directory){
    try{
        if($Directory.Name -cnotmatch '^Worlds_Auto_\d{8}_\d{6}_\d{3}_[0-9a-f]{8}$'){return $false}
        Assert-AutoOrdinaryAncestors $Directory.FullName
        $files=@(Get-AutoTree $Directory.FullName)
        $manifestPath=Join-Path $Directory.FullName '_manifest.json'
        if(!(Test-Path -LiteralPath $manifestPath -PathType Leaf)){return $false}
        $parsed=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8|ConvertFrom-Json;$manifest=@($parsed)
        if(!$manifest.Count -or $manifest.Count -ne ($files.Count-1)){return $false}
        $actual=@{};foreach($f in $files){if($f.FullName -ne $manifestPath){$actual[$f.FullName.Substring($Directory.FullName.Length).TrimStart('\')]=$f}}
        $seen=@{}
        foreach($m in $manifest){
            $rel=[string]$m.file
            if(!$actual.ContainsKey($rel) -or $seen.ContainsKey($rel) -or [string]$m.sha256 -notmatch '^[0-9a-fA-F]{64}$'){return $false}
            $seen[$rel]=$true
            if((Get-FileHash -LiteralPath $actual[$rel].FullName -Algorithm SHA256).Hash -ne $m.sha256){return $false}
        }
        return $true
    }catch{return $false}
}
function Get-AutoRotationPlan($Existing,[double]$NewBytes,[int]$MaxCopies,[double]$MaxBytes,[int]$MinCopies){
    $count=@($Existing).Count+1;$used=$NewBytes
    foreach($item in $Existing){$used+=$item.Bytes}
    $eligible=@($Existing|Where-Object{$_.Verified}|Sort-Object Name)
    $verified=$eligible.Count+1;$remove=@()
    foreach($item in $eligible){
        if($count -le $MaxCopies -and $used -le $MaxBytes){break}
        if($verified -le $MinCopies){break}
        $remove+= $item;$count--;$verified--;$used-=$item.Bytes
    }
    if($count -gt $MaxCopies -or $used -gt $MaxBytes){throw 'Safe rotation cannot meet limits while protecting the minimum verified copies and incomplete/unrecognized folders. Increase limits or review backups manually.'}
    return $remove
}
function New-CappedAutoBackup([string]$Worlds,[string]$Backups,[int]$MaxCopies,[double]$MaxBytes,[bool]$Rotate=$false,[int]$MinCopies=2){
    Assert-Offline
    if($MaxCopies -lt 1 -or $MaxCopies -gt 100 -or $MaxBytes -le 0 -or [double]::IsNaN($MaxBytes) -or [double]::IsInfinity($MaxBytes)){throw 'Invalid automatic backup limits.'}
    if($Rotate -and ($MinCopies -lt 2 -or $MinCopies -gt $MaxCopies)){throw 'Rotation requires at least two retained verified backups and a maximum at least as large as the minimum.'}
    $Worlds=[IO.Path]::GetFullPath($Worlds).TrimEnd('\');$Backups=[IO.Path]::GetFullPath($Backups).TrimEnd('\')
    if($Worlds -eq $Backups -or $Worlds.StartsWith($Backups+'\',[StringComparison]::OrdinalIgnoreCase) -or $Backups.StartsWith($Worlds+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Backup and world folders must be separate.'}
    if(!(Test-Path -LiteralPath $Worlds -PathType Container)){throw 'No prospect folder found.'}
    Assert-AutoOrdinaryAncestors $Worlds;Assert-AutoOrdinaryAncestors $Backups
    $source=@(Get-AutoTree $Worlds);if(!$source.Count){throw 'No prospect files to back up.'}
    if(Test-Path -LiteralPath (Join-Path $Worlds '_manifest.json')){throw 'Reserved manifest filename found in source; backup paused.'}
    New-Item -ItemType Directory -Path $Backups -Force|Out-Null
    $root=Get-Item -LiteralPath $Backups -Force;if($root.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked backup root.'}
    $existing=@(Get-ChildItem -LiteralPath $Backups -Directory -Filter 'Worlds_Auto_*' -Force)
    if(!$Rotate -and $existing.Count -ge $MaxCopies){throw 'Automatic backup count limit reached. Review old copies manually; nothing deleted.'}
    $used=0.0;$inventory=@();foreach($d in $existing){$bytes=0.0;foreach($f in @(Get-AutoTree $d.FullName)){$bytes+=$f.Length};$used+=$bytes;$inventory+=[pscustomobject]@{Name=$d.Name;Path=$d.FullName;Bytes=$bytes;Verified=($Rotate -and (Test-AutoRotationCandidate $d))}}
    $size=0.0;foreach($f in $source){$size+=$f.Length}
    $estimate=$size+65536+($source.Count*2048)
    if($Rotate){$null=@(Get-AutoRotationPlan $inventory $estimate $MaxCopies $MaxBytes $MinCopies)}
    if(!$Rotate -and $used+$estimate -gt $MaxBytes){throw 'Automatic backup storage limit reached. Nothing deleted.'}
    $dest=Join-Path $Backups ('Worlds_Auto_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'_'+[guid]::NewGuid().ToString('N').Substring(0,8));$temp=$dest+'.partial'
    New-Item -ItemType Directory -Path $temp|Out-Null;$manifest=@()
    foreach($f in $source){
        Assert-Offline
        $rel=$f.FullName.Substring($Worlds.Length).TrimStart('\');$target=Join-Path $temp $rel
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target)|Out-Null
        $hash=Copy-Verified $f.FullName $target;$manifest+=[pscustomobject]@{file=$rel;sha256=$hash}
    }
    ConvertTo-Json -InputObject @($manifest) -Depth 3 | Set-Content -LiteralPath (Join-Path $temp '_manifest.json') -Encoding UTF8
    # Recheck original tree after copying; no published backup if it changed.
    $after=@(Get-AutoTree $Worlds);if($after.Count -ne $manifest.Count){throw 'World tree changed; partial copy retained.'}
    foreach($m in $manifest){Assert-Offline;if((Get-FileHash -LiteralPath (Join-Path $Worlds $m.file)).Hash -ne $m.sha256){throw 'World changed; partial copy retained.'}}
    $actual=0.0;foreach($f in @(Get-AutoTree $temp)){$actual+=$f.Length}
    if(!$Rotate -and $used+$actual -gt $MaxBytes){throw 'Storage cap exceeded; partial copy retained for manual review.'}
    $remove=@();if($Rotate){$remove=@(Get-AutoRotationPlan $inventory $actual $MaxCopies $MaxBytes $MinCopies)}
    Assert-Offline;[IO.Directory]::Move($temp,$dest)
    # Never delete before the replacement is published and independently verified.
    if($remove.Count){
        if(!(Test-AutoRotationCandidate (Get-Item -LiteralPath $dest -Force))){throw 'Replacement verification failed; old copies retained.'}
        foreach($old in $remove){
            Assert-Offline;Assert-AutoOrdinaryAncestors $Backups
            $remaining=@(Get-ChildItem -LiteralPath $Backups -Directory -Filter 'Worlds_Auto_*' -Force | Where-Object {Test-AutoRotationCandidate $_})
            if($remaining.Count -le $MinCopies){throw 'Minimum verified copy count reached; rotation paused. New backup retained.'}
            $d=Get-Item -LiteralPath $old.Path -Force -ErrorAction Stop
            if($d.Parent.FullName -ne $Backups -or !(Test-AutoRotationCandidate $d)){throw 'Old copy changed; rotation paused. New backup retained.'}
            Assert-Offline
            Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop
        }
    }
    return $dest
}
