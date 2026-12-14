param([int]$GamePort=17777,[int]$QueryPort=27015,[string]$Wan='', [switch]$PublicLookup,[string]$Endpoint='')
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
. (Join-Path $PSScriptRoot 'Network-Core.ps1')
. (Join-Path $PSScriptRoot 'Core.ps1')
if($Endpoint){$target=ConvertTo-QueryEndpoint $Endpoint;Write-Output ('Query target: '+$target.Address);Test-A2SQuery $target.HostName $target.Port;Write-Output 'Test originates on this PC. A remote friend must still verify discovery and joining.';exit}
Write-Output ('NETWORK REPORT | '+(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Write-Output ("Saved server ports: UDP game $GamePort / query $QueryPort. Externally launched servers may differ.")
$addresses=@();$gateway='';$public=''
try {
    foreach($c in @(Get-NetIPConfiguration | Where-Object {$_.IPv4DefaultGateway -and $_.IPv4Address})){
        $ips=@($c.IPv4Address | ForEach-Object {$_.IPAddress});$addresses+=$ips
        $gw=@($c.IPv4DefaultGateway | ForEach-Object {$_.NextHop}) -join ', '
        if(!$gateway){$gateway=$gw}
        Write-Output ('LAN: '+$c.InterfaceAlias+' | '+($ips -join ', ')+' | Gateway '+$gw)
    }
    if(!$addresses.Count){Write-Output 'No IPv4 adapter with a default gateway detected.'}
}catch{Write-Output ('LAN inspection unavailable: '+$_.Exception.Message)}
try {foreach($p in @(Get-NetConnectionProfile)){Write-Output ('Firewall network profile: '+$p.InterfaceAlias+' / '+$p.NetworkCategory)}}catch{Write-Output 'Network profile inspection unavailable.'}
$server=@(Get-ServerProcesses);$ids=@($server|ForEach-Object {$_.Id})
Write-Output ('Server process count: '+$server.Count+' (not a readiness test)')
try {
    $eps=@(Get-NetUDPEndpoint | Where-Object {$_.LocalPort -in @($GamePort,$QueryPort)})
    foreach($port in @($GamePort,$QueryPort)){
        $matchesPort=@($eps|Where-Object {$_.LocalPort -eq $port})
        if(!$matchesPort.Count){Write-Output "UDP ${port}: no OS endpoint detected (Steam networking may use virtual ports)."}
        foreach($ep in $matchesPort){$owner=if($ep.OwningProcess -in $ids){'ICARUS server'}else{'other process'};Write-Output ("UDP ${port}: "+$ep.LocalAddress+' | PID '+$ep.OwningProcess+' | '+$owner)}
    }
}catch{Write-Output ('UDP endpoint inspection unavailable: '+$_.Exception.Message)}
if($server.Count){
    $targets=@('127.0.0.1')+@($addresses|Sort-Object -Unique|Select-Object -First 3)
    foreach($a in $targets){Write-Output ('Local Steam query '+$a+': '+(Test-A2SQuery $a $QueryPort))}
}else{Write-Output 'Start the dedicated server and wait for its world to load before testing discovery.'}
if($PublicLookup){try{$raw=Invoke-RestMethod -Uri 'https://api.ipify.org' -TimeoutSec 8;$public=(ConvertTo-IPv4 (([string]$raw).Trim())).ToString();Write-Output ('Observed public IPv4: '+$public)}catch{Write-Output ('Public IP lookup unavailable: '+$_.Exception.Message)}}else{Write-Output 'Public IP lookup skipped (no external HTTP request).'}
try{Write-Output (Compare-WanAddress $Wan $public)}catch{Write-Output ('WAN comparison: '+$_.Exception.Message)}
Write-Output 'Forward the saved UDP game and query ports to the correct LAN IPv4. Verify saved router rules. Private-profile firewall helper is not effective on Public networks.'
Write-Output 'For direct hosting, share the public IPv4 and QUERY port in Steam Favorites. For Playit use its assigned public query endpoint.'
Write-Output 'Local query results cannot establish external reachability. Have a friend on another network join. No router/firewall settings were changed by this scan.'
