# Built-in, read-only catalogue and game-context boundary.
# No game plugins, process starts, downloads, discovery, migrations or filesystem writes.
function Get-DediDeckGameCatalog {
    # Each call returns fresh descriptors. Only this code defines a supported adapter.
    @(
        [pscustomobject]@{
            Id='icarus';Name='ICARUS';Genre='Survival / co-op';Availability='Available';Release='Supported on Windows'
            Adapter='icarus-legacy';SteamAppId=2089300;CanManage=$true
            Overview='Manage your existing ICARUS dedicated server or set up a new one with the familiar DediDeck experience.'
            Capabilities=@('Install, update, maintenance and safely stop the dedicated server','World transfers, verified offline backups and recovery','Network diagnostics, performance advice and monitoring','Local Mod Centre and shareable mod profiles')
            LearnMore='Existing ICARUS settings, data and backups remain in their original locations.'
        }
        [pscustomobject]@{
            Id='valheim';Name='Valheim';Genre='Viking survival / co-op';Availability='Beta preview';Release='Windows integration preview'
            Adapter='valheim';SteamAppId=896660;CanManage=$true
            Overview='Open the Valheim workspace to install, configure, start, monitor and protect a dedicated Viking world in its own isolated folders.'
            Capabilities=@('SteamCMD install, update and verify/repair','Import a local world pair; verified offline backups','Server name, world, password, crossplay and UDP ports','Live log, readiness marker and graceful Ctrl+C stop request')
            LearnMore='Windows beta integration. Open an independent workspace while other healthy managed servers run. Installation, multiplayer and safe shutdown tested by the maintainer; please back up valuable worlds.'
        }
        [pscustomobject]@{
            Id='windrose';Name='Windrose';Genre='Pirate survival / co-op';Availability='Beta preview';Release='Windows integration preview'
            Adapter='windrose';SteamAppId=4129620;CanManage=$true
            Overview='Install and manage a Windrose dedicated world for your crew with offline configuration and invite-code connection.'
            Capabilities=@('SteamCMD installation and update workflow','Selected world metadata and verified offline backups','Server name, access settings, region and player limit','Invite-code copying and game-specific connectivity advice')
            LearnMore='Windows beta integration. Open an independent workspace while other healthy managed servers run. First launch generates files; close the official console to stop. Maintainer gameplay testing passed; please verify your own configuration.'
        }
        [pscustomobject]@{
            Id='minecraft-java';Name='Minecraft Java Edition';Genre='Sandbox / survival / co-op';Availability='Beta preview';Release='Vanilla Windows preview'
            Adapter='minecraft-java';SteamAppId=0;CanManage=$true
            Overview='Create your own vanilla Java Edition world with guided setup, verified official downloads, Java detection and a managed server console.'
            Capabilities=@('Official stable releases and repair, required Java version detection','World settings, local world import and verified offline backups','RAM allocation, TCP connection addresses and safe native stop','Independent fleet workspace; no SteamCMD or manual command line')
            LearnMore='Java Edition only. Accept the Minecraft EULA yourself. Install a compatible 64-bit Java runtime when needed. Bedrock is a separate workspace. Mods, plugins and automatic Java installation are not included in the Java preview.'
        }
        [pscustomobject]@{
            Id='minecraft-bedrock';Name='Minecraft Bedrock Edition';Genre='Sandbox / survival / co-op';Availability='Beta preview';Release='Native Windows preview'
            Adapter='minecraft-bedrock';SteamAppId=0;CanManage=$true
            Overview='Host a modern Bedrock world for compatible Bedrock clients in a dedicated native Windows workspace.'
            Capabilities=@('Official Windows release discovery and trusted manual ZIP fallback','World selection, local world import, verified offline backups','Game mode, difficulty, view distance, player limits and Gamertag allowlist','Native live log, readiness, safe stop and connection guidance')
            LearnMore='Separate from Java. No Java runtime or SteamCMD. Modern NetherNet releases only. Game-specific remote networking and real Windows multiplayer tests required.'
        }
    )
}
function Get-DediDeckGame([Parameter(Mandatory=$true)][string]$Id){
    $game=@(Get-DediDeckGameCatalog | Where-Object {$_.Id -ceq $Id})
    if($game.Count -ne 1){throw 'Unknown or unsupported DediDeck game identifier.'}
    return $game[0]
}
function Get-DediDeckGameContext {
    param(
        [Parameter(Mandatory=$true)][string]$Id,
        [Parameter(Mandatory=$true)][string]$LocalAppData
    )
    $game=Get-DediDeckGame $Id
    if([string]::IsNullOrWhiteSpace($LocalAppData) -or ![IO.Path]::IsPathRooted($LocalAppData)){
        throw 'DediDeck requires an absolute local application-data path.'
    }
    $base=[IO.Path]::GetFullPath($LocalAppData)
    # Do not rename/move the legacy directory. Existing C:\IcarusServer detection and
    # applied custom profile paths remain handled by Companion.ps1 exactly as before.
    $root=if($game.Id -ceq 'icarus'){[IO.Path]::Combine($base,'IcarusServerCompanion')}else{[IO.Path]::Combine($base,'DediDeck','Games',$game.Id)}
    [pscustomobject]@{
        GameId=$game.Id;Name=$game.Name;Adapter=$game.Adapter;CanManage=$game.CanManage;SteamAppId=$game.SteamAppId
        StorageRoot=$root;ProfilePath=[IO.Path]::Combine($root,'profile.json')
        DefaultInstall=[IO.Path]::Combine($root,'Server');DefaultData=[IO.Path]::Combine($root,'ServerData');DefaultSteam=[IO.Path]::Combine($root,'SteamCMD')
    }
}
function Get-DediDeckManageableContext {
    param(
        [Parameter(Mandatory=$true)][string]$Id,
        [Parameter(Mandatory=$true)][string]$LocalAppData
    )
    # Resolve through the built-in catalogue, never trust a UI-supplied flag or
    # adapter name. Until implemented, previews must not reach a server engine.
    $context=Get-DediDeckGameContext -Id $Id -LocalAppData $LocalAppData
    if(!$context.CanManage -or !(($context.GameId -ceq 'icarus' -and $context.Adapter -ceq 'icarus-legacy') -or ($context.GameId -ceq 'valheim' -and $context.Adapter -ceq 'valheim') -or ($context.GameId -ceq 'windrose' -and $context.Adapter -ceq 'windrose') -or ($context.GameId -ceq 'minecraft-java' -and $context.Adapter -ceq 'minecraft-java') -or ($context.GameId -ceq 'minecraft-bedrock' -and $context.Adapter -ceq 'minecraft-bedrock'))){
        throw 'This game is listed for planning only. Server management is not available in this version.'
    }
    return $context
}

# Serialize a named property, not a top-level array, because Windows PowerShell 5.1
# can preserve JSON arrays as a single pipeline object inside @(...).
function ConvertTo-DediDeckProtectedPathJson([string[]]$Paths){
    ConvertTo-Json -InputObject @{Paths=@($Paths)} -Compress
}
function ConvertFrom-DediDeckProtectedPathJson([string]$Json){
    $doc=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
    if(!$doc -or !$doc.PSObject.Properties['Paths']){throw 'Invalid protected-path envelope.'}
    foreach($path in $doc.Paths){
        if($path -isnot [string] -or [string]::IsNullOrWhiteSpace($path) -or ![IO.Path]::IsPathRooted($path)){throw 'Invalid protected path in backup handoff.'}
        [IO.Path]::GetFullPath($path)
    }
}
