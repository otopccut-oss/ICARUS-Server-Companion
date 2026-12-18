# Local-only helpers. No GUI, no power changes unless invoked by explicit UI action.
function Get-QualityServerState([bool]$Running,[bool]$Verified,[bool]$Starting,[bool]$Stopping,[bool]$Installing,[bool]$Recovery,[bool]$Ready){
    if($Stopping -and $Running){return 'SHUTTING DOWN'}
    if($Installing){return 'INSTALLING / UPDATING'}
    if($Running -and !$Verified){return 'STATE UNVERIFIED'}
    if($Running -and $Ready){return 'SERVER RUNNING'}
    if($Starting){return 'SERVER STARTING'}
    if($Running){return 'PROCESS UP / QUERY UNKNOWN'}
    if($Recovery){return 'RECOVERY PENDING'}
    return 'SERVER STOPPED'
}
function Get-QualityStateBrush([string]$State){
    switch($State){'SERVER RUNNING'{'StatusGreen'} 'SERVER STOPPED'{'StatusRed'} default{'StatusYellow'}}
}
function ConvertFrom-PowerPlanList([string]$Text){
    $plans=@();$seen=@{}
    foreach($line in ($Text -split '\r?\n')){
        if($line -match '(?i)([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})\s*\((.*)\)\s*(\*)?\s*$'){
            $id=([guid]$Matches[1]).ToString();$name=$Matches[2].Trim();$active=$Matches[3] -eq '*'
            if(!$seen.ContainsKey($id)){$seen[$id]=$true;$plans+=[pscustomobject]@{Id=$id;Name=$name;Active=$active}}
        }
    }
    return $plans
}
function Select-MaximumPowerPlan($Plans){
    # Standard Windows Ultimate then High performance. Do not guess from localized names or create plans.
    foreach($id in @('e9a42b02-d5df-448d-aa00-03f14749eb61','8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c')){
        $p=@($Plans|Where-Object {$_.Id -eq $id}|Select-Object -First 1);if($p.Count){return $p[0]}
    }
    return $null
}
function Get-PowerRestoreDecision([string]$Current,[string]$Previous,[string]$Applied){
    if(!$Current -or !$Previous -or !$Applied){return 'Unknown'}
    if($Current -eq $Previous){return 'AlreadyRestored'}
    if($Current -ne $Applied){return 'ExternalChange'}
    return 'Restore'
}
function Invoke-CompanionPowerCfg([string]$Arguments){
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName=Join-Path $env:SystemRoot 'System32\powercfg.exe';$psi.Arguments=$Arguments
    $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true;$psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::Start($psi)
    try{
        $out=$p.StandardOutput.ReadToEndAsync();$err=$p.StandardError.ReadToEndAsync()
        if(!$p.WaitForExit(2500)){try{$p.Kill()}catch{};throw 'Windows powercfg timed out.'}
        if($p.ExitCode -ne 0){throw ('Windows rejected the power plan operation: '+$err.GetAwaiter().GetResult().Trim())}
        return $out.GetAwaiter().GetResult()
    }finally{$p.Dispose()}
}
function Get-CompanionActivePowerPlan {
    $text=Invoke-CompanionPowerCfg '/getactivescheme'
    if($text -notmatch '(?i)[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'){throw 'Active Windows power plan could not be identified.'}
    return ([guid]$Matches[0]).ToString()
}
function Set-CompanionPowerPlan([string]$Id){
    $id=([guid]$Id).ToString();[void](Invoke-CompanionPowerCfg ('/setactive '+$id))
    if((Get-CompanionActivePowerPlan) -ne $id){throw 'Windows did not confirm the requested power plan.'}
}
function Get-CompanionLanSnapshot {
    $rows=@()
    foreach($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()){
        if($adapter.OperationalStatus -ne 'Up' -or $adapter.NetworkInterfaceType -in @('Loopback','Tunnel')){continue}
        try{
            $props=$adapter.GetIPProperties();$v4=$props.GetIPv4Properties();if(!$v4){continue}
            $gateways=@($props.GatewayAddresses|ForEach-Object {$_.Address}|Where-Object {$_.AddressFamily -eq 'InterNetwork' -and $_.ToString() -ne '0.0.0.0'}|ForEach-Object {$_.ToString()}|Sort-Object -Unique)
            $ips=@($props.UnicastAddresses|ForEach-Object {$_.Address}|Where-Object {$_.AddressFamily -eq 'InterNetwork' -and $_.ToString() -notmatch '^(169\.254\.|127\.|0\.)'}|ForEach-Object {$_.ToString()}|Sort-Object -Unique)
            if(!$gateways.Count -or !$ips.Count){continue}
            $rows+=[pscustomobject]@{Id=[string]$adapter.Id;Name=[string]$adapter.Name;IPs=($ips -join ', ');Gateway=($gateways -join ', ');Dhcp=[bool]$v4.IsDhcpEnabled;Mac=$adapter.GetPhysicalAddress().ToString()}
        }catch{}
    }
    return $rows
}
function Compare-CompanionLanSnapshot($Baseline,$Current){
    foreach($row in @($Current)){
        $old=@($Baseline|Where-Object {$_.Id -eq $row.Id}|Select-Object -First 1)
        if($old.Count -and ($old[0].IPs -ne $row.IPs -or $old[0].Gateway -ne $row.Gateway)){
            [pscustomobject]@{Name=$row.Name;Old=$old[0].IPs;New=$row.IPs;OldGateway=$old[0].Gateway;NewGateway=$row.Gateway}
        }
    }
}
function Test-CompanionReadinessSample($Sample,$Server,[string]$Install,[int]$Port,[datetime]$Now,[switch]$RequireReady){
    if(!$Sample -or !$Server -or $Sample.Key -ne $Server.Key -or $Sample.Port -ne $Port -or $Sample.Install -ne $Install -or $Sample.Bound -ne $true){return $false}
    try{$age=($Now-[datetime]$Sample.At).TotalSeconds}catch{return $false}
    if($age -lt -5 -or $age -gt 45){return $false}
    return (!$RequireReady -or $Sample.Ready -eq $true)
}
# Info-only discovery probe: verify socket ownership first; never query an arbitrary remote host.
function Get-CompanionLocalReadiness([string]$Install,[int]$Port){
    $server=Get-SessionServer @(Get-ServerProcesses) $Install (Get-Date)
    if(!$server){return $null}
    $pidValue=[int]($server.Key.Split(':')[0])
    $endpoints=@(Get-NetUDPEndpoint -LocalPort $Port -ErrorAction Stop|Where-Object {$_.OwningProcess -eq $pidValue -and $_.LocalAddress -match '^\d+\.\d+\.\d+\.\d+$'})
    $ep=@($endpoints|Where-Object {$_.LocalAddress -in @('0.0.0.0','127.0.0.1')}|Select-Object -First 1)
    if(!$ep.Count){if($endpoints.Count -ne 1){return $null};$ep=@($endpoints[0])}
    $address=if($ep[0].LocalAddress -eq '0.0.0.0'){'127.0.0.1'}else{$ep[0].LocalAddress}
    $ready=$false
    try{$info=Invoke-AutoQuery $address $Port 'Info';$ready=(($info.Folder+' '+$info.Game) -match 'icarus')}catch{}
    $check=Get-SessionServer @(Get-ServerProcesses) $Install (Get-Date)
    if($check -and $check.Key -eq $server.Key){return [pscustomobject]@{Key=$server.Key;At=Get-Date;Port=$Port;Install=$Install;Bound=$true;Ready=[bool]$ready}}
}
