# ICARUS Server Companion

**v0.9.0.3 Public Beta · Windows 10/11 · Free and open source**

An independent, unofficial desktop companion for hosting the ICARUS dedicated server on your own Windows PC. Built by a player with AI-assisted development after experiencing poor performance hosting multiplayer inside the game. The goal is to simplify setup, world migration, mods and troubleshooting without requiring command-line knowledge.

This is a beta, not a stable 1.0 release. Community feedback, usability suggestions and bug reports are welcome. It is not affiliated with RocketWerkz, Valve or Playit. All features are free; donations are entirely voluntary. No Companion ads, subscription or telemetry.

## Screenshots

![Dashboard (dark theme)](screenshot-dashboard.png)

[Light theme](screenshot-light-theme.png) · [Performance](screenshot-performance.png) · [Automation](screenshot-automation.png) · [Tutorial](screenshot-tutorial.png)

Screenshots show the original public beta interface; the new maintenance controls are not pictured.

## Getting started

1. Download the portable ZIP from the [Releases page](https://github.com/otopccut-oss/ICARUS-Server-Companion/releases). Extract **all** files into a normal folder. Do not run the launcher from inside the ZIP.
2. Double-click `Start-Companion.bat` (or `Start-Companion-v0.9.0.3.bat`). No separate .NET installation should be needed on supported Windows installations with Windows PowerShell 5.1 and .NET Framework WPF. The launcher uses process-local execution policy bypass, not a permanent system change. Review the scripts first if desired; do not circumvent organizational policies. It is not a signed executable or installer.
3. Use the optional tutorial or skip it; reopen with **? Tutorial**. Hover over controls for explanations, including disabled options.
4. In **Install**, confirm separate server program, server data and SteamCMD folders and Apply paths. Use Install / Update to download the official server via Valve SteamCMD (app 2089300). Existing installations can be selected without reinstalling. Keep client save folders separate from server data.
5. In **Worlds**, with the game and server closed, import a prospect or compare and sync an existing save. Sync replaces, never merges, the selected world. For a new world use the in-game server lobby as admin. Back up your worlds independently.
6. In **Settings**, save a server name and strong, distinct join/admin passwords, port settings and the world to load. Never share admin credentials.
7. In **Network**, follow the firewall and router guidance. Default UDP ports are 17777 and 27015. The firewall helper requests elevation separately and is scoped to the Private profile and server executable. No automatic router changes. If conventional forwarding fails, optional Playit can be installed and configured separately. Use Diagnostics to test discovery and ask a remote friend to actually join before assuming connectivity works.
8. Start the server, allow the world to load, and join through ICARUS. Before stopping, follow the in-game save/return-to-lobby procedure explained in the app. A window-close request is not a guaranteed graceful shutdown.

## Hardware guidance

Companion is lightweight; ICARUS and its dedicated server are not. The [official game requirements](https://store.steampowered.com/app/1149460/) are for the game only. The following **provisional beta estimates** are not vendor server requirements or a guarantee:

| Use | High risk | Caution | Starting point to test |
|---|---|---|---|
| Host and play | <=4 physical cores or <16 GiB RAM | 5–7 cores or 16–<32 GiB RAM | 8+ capable cores and 32+ GiB RAM |
| Server only | <4 cores or <8 GiB RAM | 4–5 cores or 8–<16 GiB RAM | 6+ cores and 16+ GiB RAM |

The most serious warning wins; unknown readings are labelled incomplete. CPU age/single-thread speed, graphics hardware, settings, world size, mods and player count matter. No lockout. Standard Windows scheduling is default for every processor. Optional affinity is enabled only on supported Intel hybrid topologies; conventional Intel, AMD, uncertain and unsupported configurations use default scheduling. Optimization does not reserve exclusive cores and may reduce server performance.

## What is included

- Native WPF dashboard and management pages, light/dark themes, tray mode, live CPU/RAM graph, bounded logs and events.
- SteamCMD installation, update/repair, server setup and configuration validation.
- Bidirectional prospect synchronization, verified backups and restore; .pak mod comparison, synchronization and export (redistribute only with permission).
- Network diagnostics, local Steam discovery and optional Playit setup assistance; no guarantee of public reachability.
- Hardware readiness, optional Intel hybrid CPU affinity, live resource monitoring, optional local CSV recording and bounded opt-in crash recovery.
- Optional local player queries, offline background backup schedules, maintenance reminders and health advisories.
- Beginner tutorial, contextual tooltips and local privacy-conscious feedback preparation.

## Optional support

If Companion has made your life a little easier and you would like to support development, you're welcome to buy me a coffee. No pressure — every feature is free, whether you donate or not.

[![Buy me a coffee on Ko-fi](kofi-support.svg)](https://ko-fi.com/otopccut)

The same yellow **Buy me a coffee** button is available next to the theme selector in Companion.

Thank you for using Companion!

## What's new in v0.9.0.3

- Optional verified automatic backup rotation, with default pause behavior preserved.
- In Community, check for Companion updates manually or opt in to a six-hour check during the current session. Review the release notes and explicitly approve installation. GitHub release asset SHA-256 and size are checked; a new separate folder under `%LOCALAPPDATA%\IcarusServerCompanion\Updates` is created. Close this Companion (including tray) before manually starting the new one. To roll back, close the new version and launch your old folder. No app update automatically starts, stops or updates the game server. The first upgrade from v0.9.0 must be downloaded manually. This is not a signed updater; the digest verifies against GitHub's release metadata, not an independent publisher signature.
- English resource foundation for new maintenance controls and optional Ko-fi support buttons in the header and Community page. Full multilingual UI remains future work.

## Important limitations and safety

- One managed local server at a time. No remote RCON administration or guaranteed graceful shutdown; do not start the server externally during maintenance. Guardian only handles verified abnormal exits of a Companion-launched process, not hangs or corruption. It is optional, with bounded retries.
- Backups and transfers are offline only. Scheduled backups wait until stopped; caps pause by default. Optional rotation removes only oldest complete, hash-verified automatic backups after the new copy is verified; retain at least two verified copies. Manual and incomplete backups are never selected. The cap can briefly be exceeded and sufficient free disk space for a full new backup is required. If safe rotation is impossible, backups pause. Manual transfers/backups can temporarily block the UI. Automation and CPU profile preferences are session-only; Companion must remain running for schedules and Guardian. No automatic server shutdown, restart or game update based on player counts.
- World sync copies the chosen main prospect, not character profiles or history. Mod support covers top-level .pak files, not mod merging, dependencies or automatic compatibility checks. Changes can damage mod-dependent worlds. Always test with disposable saves and maintain a separate backup.
- Steam queries may be unavailable or stale, may omit players, and do not establish successful gameplay or independent external access. Names are sampled, not definitive join/leave records. Playit is a separate service with its own terms and possible fees; no Playit credentials or binaries are included. A query ping is not gameplay latency.
- Health advice is heuristic. No direct game FPS, GPU load, per-core saturation or temperature measurement. Build IDs of distinct Steam apps cannot prove compatibility.
- No game assets, dedicated server binaries, SteamCMD binaries or third-party mods are bundled. Network actions such as downloads, Steam metadata queries, public IP lookup and Playit queries use external services only through their intended features. Diagnostic and activity text may contain private data; review before sharing. Private configuration backups contain passwords.

## Beta testing and feedback

Run `Run-Beta-Tests.bat` with ICARUS, SteamCMD and Companion closed. Eleven suites now include backup rotation and updater fixtures. The published v0.9.0 passed all ten Windows suites on the maintainer’s PC. The new v0.9.0.3 candidate has not yet been executed on Windows; do not publish until all suites and manual checks pass. See [BETA-TEST-CHECKLIST.md](BETA-TEST-CHECKLIST.md).

Use [Issues](https://github.com/otopccut-oss/ICARUS-Server-Companion/issues) to report problems or suggest improvements and [Discussions](https://github.com/otopccut-oss/ICARUS-Server-Companion/discussions) for questions; see [CONTRIBUTING.md](CONTRIBUTING.md). For vulnerabilities use private reporting per [SECURITY.md](SECURITY.md). The Community page creates an editable draft locally and never sends it automatically. Please remove passwords, IPs, world/player names, paths and private logs. 

## Documentation

- [Beginner guide](BEGINNER-GUIDE.md)
- [Technical notes](TECHNICAL-NOTES.md)
- [Changelog](CHANGELOG.md)
- [Official ICARUS dedicated server wiki](https://github.com/RocketWerkz/IcarusDedicatedServer/wiki)
- [Playit ICARUS guide](https://playit.gg/support/icarus-dedicated-server-windows/)
- [MIT license](LICENSE) (Companion source only; third-party names and software belong to their respective owners.)

Contributions are welcome. Development and support are voluntary. Please be kind to other community members.
