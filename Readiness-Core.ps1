# Local-only, advisory hardware heuristics. Not a benchmark or a minimum server requirement.
function Get-HardwareReadiness([int]$Physical,[double]$InstalledGiB,[string]$Mode='Combined') {
    if($Mode -notin @('Combined','ServerOnly')){throw 'Unknown readiness mode.'}
    $coreKnown=$Physical -gt 0
    $ramKnown=$InstalledGiB -gt 0 -and ![double]::IsNaN($InstalledGiB) -and ![double]::IsInfinity($InstalledGiB)
    $notes=@();$severity=0
    if($Mode -eq 'Combined'){
        if(!$coreKnown){$notes+='Physical CPU core count unavailable.'}
        elseif($Physical -le 4){$severity=2;$notes+='Four or fewer physical cores: high risk of CPU contention when playing and hosting.'}
        elseif($Physical -lt 8){$severity=1;$notes+='Five to seven physical cores (including six-core CPUs): less CPU headroom for simultaneous play and hosting.'}
        else{$notes+='Eight or more physical cores: meets our preliminary core-count guideline, not a CPU speed test.'}
        if(!$ramKnown){$notes+='Installed RAM unavailable.'}
        elseif($InstalledGiB -lt 16){$severity=2;$notes+='Below 16 GiB RAM: high memory pressure risk; below the published game minimum.'}
        elseif($InstalledGiB -lt 32){$severity=[Math]::Max($severity,1);$notes+='16 to under 32 GiB RAM: limited headroom for the game, server and Windows.'}
        else{$notes+='32 GiB or more RAM: meets our preliminary memory guideline.'}
        $notes+='Older/slower cores, GPU/VRAM limits, graphics settings, world size, mods and player count can still affect performance. Lower graphics settings for GPU limits; try an FPS cap for CPU contention.'
    }else{
        if(!$coreKnown){$notes+='Physical CPU core count unavailable.'}
        elseif($Physical -lt 4){$severity=2;$notes+='Fewer than four physical cores: limited server simulation headroom.'}
        elseif($Physical -lt 6){$severity=1;$notes+='Four or five physical cores: start with a small world and monitor server load.'}
        else{$notes+='Six or more physical cores detected; actual simulation throughput must be tested.'}
        if(!$ramKnown){$notes+='Installed RAM unavailable.'}
        elseif($InstalledGiB -lt 8){$severity=2;$notes+='Below 8 GiB RAM: high memory pressure risk even without the game client.'}
        elseif($InstalledGiB -lt 16){$severity=[Math]::Max($severity,1);$notes+='8 to under 16 GiB RAM: limited headroom; monitor available memory.'}
        else{$notes+='16 GiB or more RAM detected; actual server memory needs depend on the world and players.'}
        $notes+='Server-only mode assumes ICARUS is not played on this PC. No official dedicated-server minimum is asserted. Graphics settings on a separate gaming PC do not change this host assessment.'
    }
    $complete=$coreKnown -and $ramKnown
    $status=if($severity -eq 2){'High performance risk'}elseif($severity -eq 1){'Performance caution'}elseif(!$complete){'Assessment incomplete'}elseif($Mode -eq 'Combined'){'Meets preliminary CPU/RAM guidelines'}else{'Monitor under real server load'}
    if(!$complete -and $severity -gt 0){$status+=' (assessment incomplete)'}
    [pscustomobject]@{Status=$status;Complete=$complete;Severity=$severity;Notes=$notes;Mode=$Mode}
}
function Get-ReadinessLiveAdvice([double]$AvailableGiB,[double]$VisibleGiB,[double]$ServerCpuSeconds,[double]$FreeDisk,[string]$Mode='Combined') {
    $notes=@()
    if($VisibleGiB -gt 0 -and $AvailableGiB -ge 0 -and $AvailableGiB -le $VisibleGiB){
        $notes+=('Available system RAM: {0:N1} / {1:N1} GiB (OS-visible).' -f $AvailableGiB,$VisibleGiB)
        if($AvailableGiB -lt 2 -or ($AvailableGiB/$VisibleGiB) -le 0.1){$notes+='Low available memory in latest sample. Close unnecessary apps; consider a separate host or fewer mods/players if pressure persists.'}
    }else{$notes+='Available system RAM: unknown.'}
    if($ServerCpuSeconds -ge 60){$notes+='Sustained high server CPU (85% of total logical CPU capacity). Try Default scheduling if affinity was changed; reduce competing workloads.';if($Mode -eq 'Combined'){$notes+='Consider an in-game FPS cap to leave CPU headroom.'}}
    if($FreeDisk -ge 0 -and $FreeDisk -lt 5){$notes+='Less than 5 GiB free on a selected server volume. Make room for saves, backups and updates.'}
    if($Mode -eq 'Combined'){$notes+='If GPU-bound, try lower graphics settings or supported upscaling. GPU utilization and game FPS are not measured here.'}
    $notes+='An SSD is recommended for loading and saves; drive media type is not inferred. Per-core bottlenecks may occur even with low aggregate CPU readings.'
    return ($notes -join "`r`n")
}
