# Shared, read-only isolation and port checks for the first multi-game fleet.
function Test-DediDeckPathOverlap([string]$A,[string]$B){
    if(!$A -or !$B){throw 'Both storage paths must be absolute.'}
    if(![IO.Path]::IsPathRooted($A) -or ![IO.Path]::IsPathRooted($B)){throw 'Both storage paths must be absolute.'}
    $aFull=[IO.Path]::GetFullPath($A).TrimEnd('\');$bFull=[IO.Path]::GetFullPath($B).TrimEnd('\')
    $cmp=[StringComparison]::OrdinalIgnoreCase
    return ($aFull.Equals($bFull,$cmp) -or $aFull.StartsWith($bFull+'\',$cmp) -or $bFull.StartsWith($aFull+'\',$cmp))
}
function Assert-DediDeckIcarusReservedPaths([string[]]$Paths,[string]$Base=$env:LOCALAPPDATA){
    foreach($id in @('valheim','windrose','minecraft-java','minecraft-bedrock')){
        $r=(Get-DediDeckGameContext $id $Base).StorageRoot
        foreach($path in $Paths){
            if(Test-DediDeckPathOverlap $path $r){throw ('ICARUS storage overlaps the reserved '+$id+' game root. Choose separate folders; no files moved.')}
        }
    }
}
function Get-DediDeckFleetPortConflicts([int[]]$Requested,[object[]]$Reservations,[string]$GameId){
    # Conservative reservation by port number, regardless of transport. Never change ports silently.
    foreach($claim in $Reservations){
        if($claim.GameId -ceq $GameId){continue}
        foreach($port in $Requested){if($port -in @($claim.Ports)){[pscustomobject]@{Port=$port;GameId=[string]$claim.GameId}}}
    }
}
function Get-DediDeckBoundPorts([string[]]$Protocols=@('UDP')){
    $p=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties()
    if('UDP' -in $Protocols){$p.GetActiveUdpListeners()|ForEach-Object Port}
    if('TCP' -in $Protocols){$p.GetActiveTcpListeners()|ForEach-Object Port}
}
function Test-DediDeckFleetWorkspaceBusy($State){
    # Do not treat a healthy running session as a transition. Pending startup, install,
    # backup, shutdown and uncertain ownership keep other mutations serialized.
    if(!$State){return $false}
    if($State.Job -or $State.Worker -or $State.Uncertain -or $State.StopRequested){return $true}
    if($State.Identity -and !$State.Ready -and $State.StartAt -and ((Get-Date)-$State.StartAt).TotalSeconds -lt 30){return $true}
    if($State.LaunchAt -and ([DateTime]::UtcNow-$State.LaunchAt).TotalSeconds -lt 30){return $true}
    return $false
}
function Test-DediDeckFleetWorkspaceActive($State){
    if(!$State){return $false}
    return [bool]($State.Job -or $State.Worker -or $State.Identity -or $State.Uncertain -or $State.LaunchAt -or $State.Launcher)
}
