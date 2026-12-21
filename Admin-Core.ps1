# Read-only build and health helpers; validated non-secret server policy.
function Get-InstalledBuild([string]$Install,[string]$AppId){
    if($AppId -notin @('2089300','1149460')){throw 'Unsupported app ID.'}
    if(!$Install -or !(Test-Path -LiteralPath $Install -PathType Container)){return $null}
    $candidates=@((Join-Path $Install "steamapps\appmanifest_$AppId.acf"))
    $parent=Split-Path -Parent $Install
    if((Split-Path -Leaf $parent) -eq 'common' -and (Split-Path -Leaf (Split-Path -Parent $parent)) -eq 'steamapps'){$candidates+=Join-Path (Split-Path -Parent $parent) "appmanifest_$AppId.acf"}
    $found=@()
    foreach($path in $candidates){if(Test-Path -LiteralPath $path -PathType Leaf){
        $file=Get-Item -LiteralPath $path
        if($file.Length -gt 1MB){continue}
        $raw=[IO.File]::ReadAllText($path)
        if($raw -match ('(?m)^\s*"appid"\s+"'+$AppId+'"\s*$') -and $raw -match '(?m)^\s*"StateFlags"\s+"4"\s*$' -and $raw -match '(?m)^\s*"buildid"\s+"([0-9]+)"\s*$'){$found+=$Matches[1]}
    }}
    $unique=@($found|Select-Object -Unique);if($unique.Count -eq 1){return [string]$unique[0]};return $null
}
function Get-PublicBuild([string]$Text){
    # Steam app_info_print is VDF, not a flat regex structure. Scan quoted tokens,
    # comments and scopes; never use another app or branch's build ID.
    if(!$Text -or $Text.Length -gt 8MB){return $null}
    $roots=[regex]::Matches($Text,'(?m)^\s*"2089300"\s*\{')
    if($roots.Count -ne 1){return $null}
    $pos=$roots[0].Index+$roots[0].Length
    $token=[regex]::new('\G(?:\s+|//[^\r\n]*|(?<quoted>"(?:\\.|[^"\\])*")|(?<brace>[{}]))')
    $scopes=New-Object 'System.Collections.Generic.List[string]'
    $pending=$null;$build=$null;$depots=0;$branches=0;$public=0;$ids=0;$count=0
    while($pos -lt $Text.Length){
        $m=$token.Match($Text,$pos)
        $count++
        if(!$m.Success -or $m.Length -eq 0 -or $count -gt 500000){return $null}
        $pos+=$m.Length
        if($m.Groups['quoted'].Success){
            $v=$m.Value.Substring(1,$m.Length-2)
            if($null -eq $pending){$pending=$v}
            else{
                if($scopes.Count -eq 3 -and ($scopes -join '/') -ceq 'depots/branches/public' -and $pending -ieq 'buildid'){
                    $ids++
                    if($v -match '^[0-9]+$'){$build=$v}
                }
                $pending=$null
            }
        }elseif($m.Groups['brace'].Success){
            if($m.Value -eq '{'){
                if($null -eq $pending -or $scopes.Count -ge 64){return $null}
                $scopes.Add($pending.ToLowerInvariant());$pending=$null
                switch($scopes -join '/'){
                    'depots'{if($scopes.Count -eq 1){$depots++}}
                    'depots/branches'{if($scopes.Count -eq 2){$branches++}}
                    'depots/branches/public'{if($scopes.Count -eq 3){$public++}}
                }
            }else{
                if($null -ne $pending){return $null}
                if($scopes.Count -eq 0){
                    if($depots -eq 1 -and $branches -eq 1 -and $public -eq 1 -and $ids -eq 1 -and $build){return $build}
                    return $null
                }
                $scopes.RemoveAt($scopes.Count-1)
            }
        }
    }
    return $null
}
function Get-SteamMetadataDiagnostic([string]$Output,[string]$Errors,[int]$ExitCode,[bool]$TimedOut){
    # Return sanitized categories rather than arbitrary Steam output/private paths.
    if($TimedOut){return 'SteamCMD did not finish within 120 seconds. Check your internet connection; retry after SteamCMD finishes updating.'}
    $combined=$Output+"`n"+$Errors
    if($combined -match '(?i)(no connection|not connected|connection (?:failed|timed out)|failed to connect|network is unreachable|timeout|timed out|no network)'){return 'Steam connectivity failed or timed out. Check internet access and retry.'}
    if($combined -match '(?i)(login failure|login failed|failed to log (?:in|on)|invalid password|account logon denied|failed to login|not logged (?:in|on))'){return 'Steam anonymous login failed. Retry when Steam is available.'}
    if($combined -match '(?i)(unknown command.*app_info_|unrecognized command.*app_info_)'){return 'SteamCMD did not recognize the metadata command. Update SteamCMD and retry.'}
    if($ExitCode -ne 0){return "SteamCMD exited with code $ExitCode. Check connectivity and SteamCMD installation; retry."}
    if([string]::IsNullOrWhiteSpace($Output)){return 'SteamCMD returned no app metadata. It may need to complete its own first-run update.'}
    if($combined -match '(?i)(access denied|no subscription|no app info|app info[^\r\n]*not found)'){return 'Steam did not provide public metadata for dedicated server app 2089300.'}
    return 'Steam responded, but the public branch build ID was missing or incomplete. Do not assume the installed server is current.'
}
function Test-SteamInstallSuccessLine([string]$Line,[ValidateSet('2089300','896660','4129620')][string]$AppId='2089300'){
    # An old executable plus exit code zero is not sufficient to assert Steam installed the app.
    $pattern='(?i)^\s*Success!\s+App\s+[''"]?'+[regex]::Escape($AppId)+'[''"]?\s+(?:fully installed|already up to date)\b'
    return ($Line -match $pattern)
}
function Test-SteamInstallRetry([int]$ExitCode,[bool]$MissingConfiguration,[int]$Attempt){
    return ($Attempt -eq 1 -and ($ExitCode -eq 7 -or $MissingConfiguration))
}
function Get-SteamBuildSummary($Result){
    $i=if($Result.Installed){$Result.Installed}else{'Unknown (no complete installed manifest)'}
    $p=if($Result.Public){$Result.Public}else{'Unknown'}
    $c=if($Result.Client){$Result.Client}else{'Unknown'}
    $diagnostic=if($Result.Public){Get-BuildStatus $Result.Installed $Result.Public}else{$Result.Diagnostic}
    if(!$diagnostic){$diagnostic='Build check did not return usable metadata. Retry or update offline.'}
    return "Installed server: $i`r`nPublic server: $p`r`n$diagnostic`r`nInstalled client: $c (different Steam app; IDs are not comparable).`r`nIf unsure, stop the server and use Update server offline; existing world backup and safety checks still apply."
}
function Get-BuildStatus($Installed,$Available){
    if(!$Installed -or !$Available){return 'Unknown - missing or incomplete build metadata.'}
    if([string]$Installed -ceq [string]$Available){return 'Matches public branch metadata.'}
    return 'Different from public branch - review branch and update while offline.'
}
function Convert-AdminSeconds($Value){
    $n=0.0
    if(![double]::TryParse([string]$Value,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$n) -or [double]::IsNaN($n) -or [double]::IsInfinity($n) -or $n -lt -1 -or $n -gt 604800 -or $n -ne [Math]::Truncate($n)){throw 'Use -1 (disabled) or whole seconds from 0 to 604800.'}
    return $n.ToString('0.000000',[Globalization.CultureInfo]::InvariantCulture)
}
function New-AdminPolicy($NotJoined,$Empty,[bool]$AllowLaunch){
    return @{ShutdownIfNotJoinedFor=(Convert-AdminSeconds $NotJoined);ShutdownIfEmptyFor=(Convert-AdminSeconds $Empty);AllowNonAdminsToLaunchProspects=[string]$AllowLaunch;AllowNonAdminsToDeleteProspects='False'}
}
function Read-AdminPolicy($Object){
    if(!$Object -or $Object.schema -ne 1 -or $Object.kind -cne 'IcarusCompanionPolicy' -or $Object.allowLaunch -isnot [bool] -or $null -eq $Object.notJoined -or $null -eq $Object.empty){throw 'Not a valid Companion policy profile.'}
    New-AdminPolicy $Object.notJoined $Object.empty $Object.allowLaunch
}
function Get-SavedAdminPolicy([hashtable]$Config,[bool]$Keep){
    $oldKeep=(!$Config.ContainsKey('ShutdownIfEmptyFor') -or $Config.ShutdownIfEmptyFor -in @('-1','-1.000000'))
    $default=if($Keep){'-1'}else{'300'}
    if($oldKeep -ne $Keep){return (New-AdminPolicy $default $default ($Config.AllowNonAdminsToLaunchProspects -eq 'True'))}
    $a=if($Config.ContainsKey('ShutdownIfNotJoinedFor')){$Config.ShutdownIfNotJoinedFor}else{$default}
    $b=if($Config.ContainsKey('ShutdownIfEmptyFor')){$Config.ShutdownIfEmptyFor}else{$default}
    return (New-AdminPolicy $a $b ($Config.AllowNonAdminsToLaunchProspects -eq 'True'))
}
function Get-AdminValidation([hashtable]$Config,[string]$Worlds,[int[]]$Ports){
    $issues=New-Object 'System.Collections.Generic.List[string]'
    if(!$Config.SessionName -or $Config.SessionName.Length -gt 100 -or $Config.SessionName -match '["\r\n\x00]'){$issues.Add('Server name is missing or invalid.')}
    if($Config.JoinPassword -notmatch '^[A-Za-z0-9_-]{1,64}$' -or $Config.AdminPassword -notmatch '^[A-Za-z0-9_-]{1,64}$' -or $Config.JoinPassword -ceq $Config.AdminPassword){$issues.Add('Configure distinct valid join and admin passwords in Settings.')}
    $max=0;if(![int]::TryParse($Config.MaxPlayers,[ref]$max) -or $max -lt 1 -or $max -gt 8){$issues.Add('Player limit must be 1 to 8.')}
    if($Config.LoadProspect){if($Config.LoadProspect -match '[\\/:*?"<>|\r\n]' -or !(Test-Path -LiteralPath (Join-Path $Worlds ($Config.LoadProspect+'.json')) -PathType Leaf)){$issues.Add('Selected prospect is invalid or missing.')}}
    if($Ports.Count -ne 2 -or $Ports[0] -eq $Ports[1] -or @($Ports|Where-Object{$_ -lt 1024 -or $_ -gt 65535}).Count){$issues.Add('Use distinct UDP ports between 1024 and 65535.')}
    foreach($key in @('ShutdownIfNotJoinedFor','ShutdownIfEmptyFor')){if($Config.ContainsKey($key)){try{[void](Convert-AdminSeconds $Config[$key])}catch{$issues.Add($key+' is outside the supported Companion range.')}}}
    foreach($key in @('AllowNonAdminsToLaunchProspects','AllowNonAdminsToDeleteProspects','ResumeProspect')){if($Config.ContainsKey($key) -and $Config[$key] -notin @('True','False')){$issues.Add($key+' must be True or False.')}}
    if($Config.AllowNonAdminsToDeleteProspects -eq 'True'){$issues.Add('Non-admin deletion is enabled. Disable it to protect worlds.')}
    if($Config.CreateProspect -and $Config.LoadProspect){$issues.Add('Both CreateProspect and LoadProspect are set. Review startup selection.')}
    return $issues.ToArray()
}
function Get-AdminHealthFlags([bool]$Running,[double]$CpuSeconds,[double]$Memory,[double]$FreeDisk,[int]$Errors){
    if($Running -and $CpuSeconds -ge 60){'Sustained server CPU >=85% of total logical capacity. Compare Default scheduling and reduce other workloads.'}
    if($Running -and $Memory -ge 12){'Server working set >=12 GiB. Review system RAM pressure; high allocation alone is not a leak.'}
    if($FreeDisk -ge 0 -and $FreeDisk -lt 5){'Less than 5 GiB free on at least one selected volume. Free space before backups or updates.'}
    if($Errors -ge 5){'At least five error lines in the recent log tail. Review Live log privately; repeated lines may share one cause.'}
}
function New-CommunityReport([bool]$Running,[int]$Logical,[bool]$Installed,[string]$Build,[bool]$Playit,[int]$ErrorCount,[int]$IssueCount){
    if($Build -notmatch '^[0-9]+$'){$Build='Unknown'}
    @('DediDeck Server Companion v0.9.5.0 Beta','Diagnostic summary (generated locally)',('Windows version: '+[Environment]::OSVersion.Version.ToString()),('Logical CPUs: '+$Logical),('Server executable detected: '+$Installed),('Server process detected: '+$Running),('Installed server build: '+$Build),('Playit process detected (not connectivity): '+$Playit),('Recent error-line count (-1 unknown): '+$ErrorCount),('Saved configuration issue count (-1 unknown): '+$IssueCount),'No raw logs, passwords, names, paths, IPs, or tunnel addresses are included.','Review before sharing.','', 'Describe the problem:', 'Steps to reproduce:', 'Expected result:', 'Actual result:') -join "`r`n"
}
