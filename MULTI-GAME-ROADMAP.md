# DediDeck — Multi-Game Foundation (v0.9.5.0)

## What's ready today

The **Choose game** button next to **Current game** above the server controls on the Dashboard opens the built-in Game Library from either Easy or Advanced Mode. ICARUS is the established integration. Valheim, Windrose, Minecraft Java Edition and Minecraft Bedrock Edition are now selectable as separate beta workspaces while other healthy managed servers run. Closing the library keeps the current page and mode.

The library includes five original game-themed artwork panels and a searchable list of 66 unverified research candidates. Browsing is read-only; Continue opens the relevant workspace. It does not scan Steam installations, create game folders, generate configuration files, access the internet, migrate saves, or stop/start a server. It can be opened while ICARUS is running. The Classic fallback remains ICARUS-only.

## Architecture and compatibility

- `GameCatalog-Core.ps1` is the source-controlled catalogue with stable game IDs, Steam dedicated-server app IDs, availability, and game-context descriptions. It returns fresh descriptors rather than mutable shared settings.
- `Get-DediDeckGameContext` calculates paths only. `Get-DediDeckManageableContext` permits the explicitly supported ICARUS, Valheim, Windrose, Minecraft Java and Minecraft Bedrock adapters. The current entry point resolves its legacy context through this boundary before creating the existing profile directory.
- ICARUS retains `%LOCALAPPDATA%\IcarusServerCompanion\profile.json` and exactly the same default Server, ServerData and SteamCMD directories. The original detection of C:\IcarusServer and user-selected install/data paths remains in place; no profile, world, mod, backup, or installed game migration is run.
- New game defaults are separate: `%LOCALAPPDATA%\DediDeck\Games\valheim` and `%LOCALAPPDATA%\DediDeck\Games\windrose`, plus `%LOCALAPPDATA%\DediDeck\Games\minecraft-java` and `%LOCALAPPDATA%\DediDeck\Games\minecraft-bedrock`. Folders are created only during authorized game operations. One independent server per game is now the beta fleet scope. Multiple instances of the same game require additional instance IDs and isolation.
- `GameLibrary-UI.ps1` uses stable catalogue IDs to display support details. Selection never changes the active game or invokes an engine.
- The library inherits DediDeck's theme. New help and game descriptions currently use English.

## Proposed sequence

| Version | Scope | Acceptance gate |
|---|---|---|
| v0.9.3.0 | Game selector and profile-context foundation | Keep ICARUS fully working; prevent preview activation; preserve existing files |
| v0.9.3.1 | Visual Game Library & Server Maintenance | Original art, read-only research catalogue and scoped ICARUS maintenance fixture tests |
| v0.9.3.2 | Dashboard & Theme Polish | One visible game selector in either dashboard, native theme-aware title bars |
| v0.9.3.3 | Valheim first integration | Install/update via SteamCMD, start/stop with game-specific safety, world and config handling, crossplay/ports, backups and a real multiplayer test |
| v0.9.3.4 | Windrose integration | Install/update, JSON config and selected world, process/log milestones, invite codes, manual console shutdown, verified backups and real multiplayer testing (adapter built; testing pending) |
| v0.9.3.5 | Windrose startup hotfix | Correct parser failure; retest workspace |
| v0.9.3.6 | Windrose install/setup hotfix | Fix backup handoff, first-run drafts and installer feedback |
| v0.9.3.7 | Stability & Connectivity | SteamCMD retry, editable dropdowns and Valheim copy invite/local address |
| v0.9.3.8 | Multi-server management foundation | One independently scoped managed server per game, port and storage conflict checks, separate settings/logs/backups and real mixed-game tests |
| v0.9.3.9 | Minecraft Java Edition private preview | Official server downloads, compatible Java detection, explicit EULA acceptance, isolated worlds, RAM, live console and safe stop |
| v0.9.4.0 | Minecraft Bedrock Edition private preview | Official Windows server download, distinct game/edition settings, safe stop, world backups and tested joins |
| v0.9.5.0 | Resource Intelligence | Separate server CPU and total system CPU, available/committed RAM, sustained pressure warnings, hosting/gaming/streaming profiles and local history |

## Shared connection and resource design

Every new adapter with a native invitation mechanism must provide a copy-invite action when valid current-session details are detected. Direct connections need clearly scoped local/LAN/remote address guidance; never imply a local IP is internet reachable or confirm network reachability merely from a log. Never copy passwords in invitation details. Minecraft Java and Bedrock are distinct server types using their official downloads, not SteamCMD; EULA acceptance must be explicit where applicable.

Resource Intelligence will distinguish each managed server's share of total CPU capacity from system-wide CPU, including sustained individual-core pressure. Track RAM headroom and commit pressure; account for concurrent games, streaming, GPU/VRAM, storage and network where measurable. Easy Mode asks workload intent and provides advisory guidance; Advanced Mode exposes technical measures and local history. Unknown metrics are explicitly unknown, sustained warnings are rate-limited, and no server is force-stopped or system setting changed without user approval. Do not publish a guessed hardware/player capacity guarantee.

No module downloads or third-party plugins will be required for supported games. Mod support must be designed separately for each title; ICARUS .pak operations are not generic mod operations. Windows remains the first target, with Linux portability and migration planned, not promised for any specific release.

## Developer references

- Valheim official dedicated server guide: https://valheim.com/support/a-guide-to-dedicated-servers/
- Valheim dedicated server Steam application metadata: https://steamdb.info/app/896660/
- Windrose official dedicated server guide (including SteamCMD app ID): https://playwindrose.com/dedicated-server-guide

These references inform planned adapters. Valheim has an experimental adapter in this release, pending Windows validation. Windrose is also experimental, pending Windows validation.

## Private test instructions

1. Keep v0.9.4.0 for rollback. Close the old DediDeck window and tray process; extract the new ZIP to a fresh folder. For regression tests, close the game, server and SteamCMD first.
2. Run Run-Beta-Tests.bat (29 suites). Check all pass before using real world files.
3. Open the Game Library from both modes and both visual themes. Select each game and verify healthy servers keep running when switching; follow FLEET-PRIVATE-TEST.md.
4. Check existing ICARUS paths and settings. On a backed-up disposable test world, exercise normal start, readiness, safe stop, world backups and Mod Centre.
5. Follow VALHEIM-PRIVATE-TEST.md and WINDROSE-PRIVATE-TEST.md on disposable worlds.
6. Follow MINECRAFT-PRIVATE-TEST.md for Java and BEDROCK-PRIVATE-TEST.md for Bedrock.
7. v0.9.5.0 candidate omits unapproved Nexus integration. Publish after actual Windows and multiplayer acceptance. See MAINTAINER-RELEASE.md.

