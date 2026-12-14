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
        $count=$r.ReadByte();$names=@()
        for($i=0;$i -lt $count;$i++){
            [void]$r.ReadByte();$n=Read-AutoString $r;[void]$r.ReadInt32();[void]$r.ReadSingle()
            $names+=($n -replace '[\p{C}]',' ')
        }
        return [pscustomobject]@{Count=[int]$count;Names=@($names)}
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
function Get-AutoPlayerSample([string]$Install,[int]$Port){
    # Do not query another program or a remote host. Check local UDP ownership first.
    $procs=@(Get-ServerProcesses | Where-Object {try{$_.Path -and $_.Path.StartsWith($Install.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)}catch{$false}})
    $endpoints=@(Get-NetUDPEndpoint -LocalPort $Port -ErrorAction Stop | Where-Object{$_.OwningProcess -in $procs.Id -and $_.LocalAddress -match '^\d+\.\d+\.\d+\.\d+$'})
    if(!$endpoints.Count){throw 'No verified local IPv4 server query socket.'}
    $ep=@($endpoints|Where-Object{$_.LocalAddress -in @('0.0.0.0','127.0.0.1')}|Select-Object -First 1)
    if(!$ep.Count){if($endpoints.Count -ne 1){throw 'Multiple query bindings; occupancy unknown.'};$ep=@($endpoints[0])}
    $address=if($ep[0].LocalAddress -eq '0.0.0.0'){'127.0.0.1'}else{$ep[0].LocalAddress}
    $info=Invoke-AutoQuery $address $Port 'Info'
    if(($info.Folder+' '+$info.Game) -notmatch 'icarus'){throw 'Query response does not identify ICARUS.'}
    $names=@();$complete=$false
    try{$players=Invoke-AutoQuery $address $Port 'Players';$names=@($players.Names);$complete=($players.Count -eq $info.Count -and @($names|Where-Object{!$_.Trim()}).Count -eq 0 -and @($names|Sort-Object -Unique).Count -eq $names.Count)}catch{}
    return [pscustomobject]@{Count=$info.Count;Max=$info.Max;Bots=$info.Bots;Names=$names;Complete=$complete;At=[datetime]::Now;Pid=[int]$ep[0].OwningProcess}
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
function New-CappedAutoBackup([string]$Worlds,[string]$Backups,[int]$MaxCopies,[double]$MaxBytes){
    Assert-Offline
    if($MaxCopies -lt 1 -or $MaxCopies -gt 100 -or $MaxBytes -le 0){throw 'Invalid automatic backup limits.'}
    $Worlds=[IO.Path]::GetFullPath($Worlds).TrimEnd('\');$Backups=[IO.Path]::GetFullPath($Backups).TrimEnd('\')
    if($Worlds -eq $Backups -or $Worlds.StartsWith($Backups+'\',[StringComparison]::OrdinalIgnoreCase) -or $Backups.StartsWith($Worlds+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Backup and world folders must be separate.'}
    if(!(Test-Path -LiteralPath $Worlds -PathType Container)){throw 'No prospect folder found.'}
    Assert-AutoOrdinaryAncestors $Worlds;Assert-AutoOrdinaryAncestors $Backups
    $source=@(Get-AutoTree $Worlds);if(!$source.Count){throw 'No prospect files to back up.'}
    New-Item -ItemType Directory -Path $Backups -Force|Out-Null
    $root=Get-Item -LiteralPath $Backups -Force;if($root.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked backup root.'}
    $existing=@(Get-ChildItem -LiteralPath $Backups -Directory -Filter 'Worlds_Auto_*' -Force)
    if($existing.Count -ge $MaxCopies){throw 'Automatic backup count limit reached. Review old copies manually; nothing deleted.'}
    $used=0.0;foreach($d in $existing){foreach($f in @(Get-AutoTree $d.FullName)){$used+=$f.Length}}
    $size=0.0;foreach($f in $source){$size+=$f.Length}
    if($used+$size+65536+($source.Count*2048) -gt $MaxBytes){throw 'Automatic backup storage limit reached. Nothing deleted.'}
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
    if($used+$actual -gt $MaxBytes){throw 'Storage cap exceeded; partial copy retained for manual review.'}
    Assert-Offline;[IO.Directory]::Move($temp,$dest);return $dest
}
