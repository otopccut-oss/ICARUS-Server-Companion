# Local interface preferences and read-only setup guidance. No server actions here.
function Read-CompanionMode([string]$Path){
    try{
        if($Path -and (Test-Path -LiteralPath $Path -PathType Leaf)){
            $value=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
            if($value.Mode -is [string] -and $value.Mode -cin @('Easy','Advanced')){return $value.Mode}
        }
    }catch{}
    return 'Advanced'
}
function Save-CompanionMode([string]$Path,[string]$Mode){
    if(!$Path -or $Mode -cnotin @('Easy','Advanced')){throw 'Invalid interface preference.'}
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try{
        [IO.File]::WriteAllText($temp,(@{Mode=$Mode}|ConvertTo-Json -Compress),(New-Object Text.UTF8Encoding($false)))
        if([IO.File]::Exists($Path)){[IO.File]::Replace($temp,$Path,[NullString]::Value)}else{[IO.File]::Move($temp,$Path)}
    }finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function Get-EasySetupSteps {
    @(
        [pscustomobject]@{Title='Can my PC handle it?';Page='Performance';Action='More hardware details';Body='Compare the two ways to play below. You do not need to change CPU or power settings to get started.'}
        [pscustomobject]@{Title='Install the server';Page='Install';Action='Choose different folders or use an existing server';Body='If this is your first server, use the suggested folders and press Install below. The official server download may take a while. If you already have a server, choose its folders instead.'}
        [pscustomobject]@{Title='Choose your world';Page='Worlds';Action='Manage worlds';Body='For an existing world, close the game and server, select your local prospect and copy it to the server. Companion refuses a conflicting overwrite. For a new world, skip this step and create it in the server lobby. Keep an independent backup.'}
        [pscustomobject]@{Title='Name your server';Page='Settings';Action='Review existing settings or passwords';Body='Choose a name and a player limit for a new server. Companion already creates separate passwords for friends and administrators. Share only the join password with friends.'}
        [pscustomobject]@{Title='Protect your progress';Page='Backups / Help';Action='Review backup options';Body='Make an offline backup before modifying an existing world. Use Open automated backup settings to schedule offline copies. The default pauses at the storage limit; automatic rotation is optional. No files are deleted by this guide.'}
        [pscustomobject]@{Title='Connect your friends';Page='Playit';Action='Help friends outside my home connect';Body='Playing on this PC? Use the local connection address shown below. Friends on your home network use your PC address. Friends outside your home may need Playit or router setup. The helper explains what to do; test with a real friend.'}
        [pscustomobject]@{Title='Optional: add mods';Page='Mods';Action='Open Mod Centre';Body='Playing without mods? Press Next to skip. If you use mods, close ICARUS and the server. Open Mod Centre to import trusted local ZIP or .pak files, compare with your game, or enable and disable server mods. Back up your world first and check that friends have compatible mods.'}
        [pscustomobject]@{Title='Start and check the server';Page='Dashboard';Action='Start my server';Body='Start the server only after saving settings. Wait for the green discovery indicator, then join from ICARUS. A local query response is not proof of remote connectivity. If anything fails, open Fix a problem to run diagnostics.'}
    )
}
function Get-EasyRecommendedStep($Check){
    if(!$Check -or !$Check.Installed){return 1}
    if(!$Check.WorldValid){return 2}
    if(!$Check.Configured){return 3}
    return 7
}
function Get-EasyReadinessText($Check,[string]$State){
    if($State -ceq 'SERVER RUNNING'){return 'Server discovery is responding. Verify gameplay and remote access with a real player join.'}
    if($State -and $State -cne 'SERVER STOPPED'){return 'Server status is changing or unverified. See the status indicator; wait or open diagnostics.'}
    if(!$Check){return 'Setup checks unavailable. Open the guided setup to review your configuration.'}
    if(!$Check.Installed){return 'Server installation needed. Start with the guided setup.'}
    if(!$Check.WorldValid){return 'The selected world could not be found. Review your worlds.'}
    if(!$Check.Configured){return 'Save a server name and distinct passwords before starting.'}
    return 'Basic installation and saved settings checks passed. Networking and gameplay still need verification.'
}

# Advisory presentation only; reuses the same thresholds as Advanced Mode.
. (Join-Path $PSScriptRoot 'Readiness-Core.ps1')
function Get-EasyHardware($Inventory,$Topology,$Support,[double]$FreeDisk=-1){
    $physical=0;$logical=0;$ram=0.0;$cpu='Processor not detected'
    if($Inventory){$physical=[Math]::Max(0,[int]$Inventory.Physical);$logical=[Math]::Max(0,[int]$Inventory.Logical);$ram=[double]$Inventory.InstalledGiB;if($Inventory.Cpu){$cpu=[string]$Inventory.Cpu}}
    if([double]::IsNaN($ram) -or [double]::IsInfinity($ram) -or $ram -lt 0){$ram=0}
    $split='Core types could not be verified. Standard scheduling is fine.'
    if($Topology -and $Topology.Hybrid -and $Support -and $Support.Supported -and $Topology.FastCores -gt 0 -and $Topology.EfficientCores -gt 0 -and ($Topology.FastCores+$Topology.EfficientCores) -eq $physical -and $Topology.Logical -eq $logical){
        $split=('{0} performance cores (P) + {1} efficiency cores (E). Both types can run server tasks.' -f $Topology.FastCores,$Topology.EfficientCores)
    }elseif($Topology -and !$Topology.Hybrid -and $Topology.Physical -eq $physical -and $physical -gt 0){$split='No separate performance / efficiency core types detected. This is normal; standard scheduling is fine.'}
    $coreText=if($physical){[string]$physical}else{'Unknown'};$threadText=if($logical){[string]$logical}else{'Unknown'}
    $ramText=if($ram -gt 0){'{0:N1} GB' -f $ram}else{'Unknown'}
    $diskText=if([double]::IsNaN($FreeDisk) -or [double]::IsInfinity($FreeDisk) -or $FreeDisk -lt 0){'Free space not checked yet.'}elseif($FreeDisk -lt 5){'Very little free space. Make room before downloading or backing up.'}else{('{0:N1} GB free on the checked server drive(s). Downloads, worlds and backups need extra space.' -f $FreeDisk)}
    $results=@{}
    foreach($mode in @('ServerOnly','Combined')){
        $r=Get-HardwareReadiness $physical $ram $mode
        $label=if($r.Severity -eq 2){'High risk - consider another PC'}elseif($r.Severity -eq 1){'May struggle - start small'}elseif(!$r.Complete){'Not enough information'}else{'Promising - test under real load'}
        $advice=if($r.Severity -eq 2){'Expect possible slowdowns. A separate host or more capable hardware may help.'}elseif($r.Severity -eq 1){'Start with a small world and a few friends. Watch memory use and lag.'}elseif(!$r.Complete){'Recheck hardware before relying on this estimate.'}else{'Core count and memory look reasonable. Actual speed, world size, mods and player count still matter.'}
        if(!$r.Complete -and $r.Severity -gt 0){$advice+=' Some hardware information is also missing.'}
        if($mode -eq 'Combined'){$advice+=' Game graphics performance has not been tested.'}
        $results[$mode]=[pscustomobject]@{Label=$label;Advice=$advice;Severity=$r.Severity;Complete=$r.Complete}
    }
    [pscustomobject]@{Cpu=$cpu;Cores=$coreText;Threads=$threadText;Ram=$ramText;CoreTypes=$split;Disk=$diskText;ServerOnly=$results.ServerOnly;Combined=$results.Combined}
}
function Get-EasySuggestedPlayers($Hardware,[string]$Mode){
    if($Mode -notin @('ServerOnly','Combined')){throw 'Choose how you will play first.'}
    # A small starting group, not a capacity measurement or a server limit.
    $r=$Hardware.$Mode
    if(!$r -or !$r.Complete -or $r.Severity -gt 0){return 2}
    return 4
}
