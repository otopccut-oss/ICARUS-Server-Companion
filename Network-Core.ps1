# Windows PowerShell 5.1; no GUI or external dependencies.
function ConvertTo-IPv4([string]$Value) {
    if($Value -notmatch '^\d{1,3}(\.\d{1,3}){3}$'){throw 'Enter a dotted IPv4 address.'}
    $parts=@($Value.Split('.') | ForEach-Object {[int]$_})
    if(@($parts | Where-Object {$_ -gt 255}).Count){throw 'Invalid IPv4 address.'}
    return [Net.IPAddress]::Parse(($parts -join '.'))
}
function Get-IPv4Kind([string]$Value) {
    $b=(ConvertTo-IPv4 $Value).GetAddressBytes()
    if($b[0] -eq 10 -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168)){return 'Private'}
    if($b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127){return 'Shared CGNAT range'}
    if($b[0] -eq 0 -or $b[0] -eq 127 -or $b[0] -ge 224 -or ($b[0] -eq 169 -and $b[1] -eq 254) -or ($b[0] -eq 192 -and $b[1] -eq 0 -and $b[2] -in @(0,2)) -or ($b[0] -eq 198 -and ($b[1] -in @(18,19) -or ($b[1] -eq 51 -and $b[2] -eq 100))) -or ($b[0] -eq 203 -and $b[1] -eq 0 -and $b[2] -eq 113)){return 'Special-use'}
    return 'Public candidate'
}
function Compare-WanAddress([string]$Wan,[string]$Public) {
    if(!$Wan.Trim()){return 'WAN not supplied: read the router Internet/WAN IPv4 (not the LAN gateway).'}
    $wanIp=ConvertTo-IPv4 ($Wan.Trim());$kind=Get-IPv4Kind ($wanIp.ToString())
    if($kind -eq 'Shared CGNAT range'){return 'Router WAN is in the shared 100.64/10 range: CGNAT is likely.'}
    if($kind -eq 'Private'){return 'Router WAN is private: upstream NAT is likely (another router or ISP).'}
    if($kind -ne 'Public candidate'){return 'WAN is special-use; verify the router Internet address.'}
    if(!$Public.Trim()){return 'WAN appears public; observed public IPv4 unavailable for comparison.'}
    if($wanIp.Equals((ConvertTo-IPv4 ($Public.Trim())))){return 'WAN matches observed public IPv4; no upstream NAT indicated. Inbound forwarding is NOT proven.'}
    return 'WAN and observed public IPv4 differ: upstream NAT, VPN, proxy or another route may be involved.'
}
function ConvertTo-QueryEndpoint([string]$Value) {
    $v=$Value.Trim()
    if($v -notmatch '^(?<host>[A-Za-z0-9.-]{1,253}):(?<port>[0-9]{1,5})$'){throw 'Enter hostname:port or IPv4:port, including the assigned query port.'}
    $hostName=$Matches.host;$port=[int]$Matches.port
    if($port -lt 1 -or $port -gt 65535){throw 'Port must be 1-65535.'}
    if($hostName -match '^[0-9.]+$'){$hostName=(ConvertTo-IPv4 $hostName).ToString()}
    else{foreach($label in $hostName.Split('.')){if($label -notmatch '^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$'){throw 'Invalid hostname.'}}}
    return [pscustomobject]@{HostName=$hostName;Port=$port;Address=('{0}:{1}' -f $hostName,$port)}
}
function New-A2SRequest {
    return ,([byte[]](@(255,255,255,255,84)+[Text.Encoding]::ASCII.GetBytes('Source Engine Query')+@(0)))
}
function Get-A2SReplyKind([byte[]]$Bytes) {
    if($Bytes.Length -lt 5){return 'Unexpected'}
    if($Bytes[0] -eq 254 -and $Bytes[1] -eq 255 -and $Bytes[2] -eq 255 -and $Bytes[3] -eq 255){return 'Split'}
    if($Bytes[0] -ne 255 -or $Bytes[1] -ne 255 -or $Bytes[2] -ne 255 -or $Bytes[3] -ne 255){return 'Unexpected'}
    if($Bytes[4] -eq 65 -and $Bytes.Length -ge 9){return 'Challenge'}
    if($Bytes[4] -eq 73 -and $Bytes.Length -ge 6){return 'Info'}
    return 'Unexpected'
}
function Test-A2SQuery([string]$HostName,[int]$Port) {
    $udp=$null;$watch=[Diagnostics.Stopwatch]::StartNew()
    try {
        $ip=@([Net.Dns]::GetHostAddresses($HostName) | Where-Object {$_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork} | Select-Object -First 1)
        if(!$ip.Count){throw 'No IPv4 address found.'}
        $udp=New-Object Net.Sockets.UdpClient
        $udp.Client.ReceiveTimeout=1600;$udp.Connect($ip[0],$Port)
        [byte[]]$request=New-A2SRequest
        [void]$udp.Send($request,$request.Length)
        $remote=New-Object Net.IPEndPoint([Net.IPAddress]::Any,0)
        [byte[]]$reply=$udp.Receive([ref]$remote)
        $kind=Get-A2SReplyKind $reply
        if($kind -eq 'Challenge'){
            [byte[]]$challengeRequest=$request+$reply[5..8]
            [void]$udp.Send($challengeRequest,$challengeRequest.Length)
            $reply=$udp.Receive([ref]$remote);$kind=Get-A2SReplyKind $reply
        }
        if($kind -eq 'Info'){return ('A2S_INFO reply received in {0} ms (discovery only, not gameplay).' -f $watch.ElapsedMilliseconds)}
        if($kind -eq 'Split'){return 'Split Steam response received; not reassembled. Discovery not fully verified.'}
        return ('UDP reply received but no recognized A2S_INFO response ({0}).' -f $kind)
    }catch{return ('No confirmed A2S reply: '+$_.Exception.Message)}finally{if($udp){$udp.Close()}}
}
