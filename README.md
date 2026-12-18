# DediDeck Server Companion

![DediDeck — Less configuring. More gaming.](docs/branding/dedideck-banner.webp)

**v0.9.1.1 Public Beta candidate · Windows 10/11 · Free and open source**

Formerly **ICARUS Server Companion**, DediDeck is an independent, unofficial desktop companion for hosting dedicated game servers on your own PC. **ICARUS on Windows is the only currently supported game.** Built by a player with AI-assisted development after experiencing poor performance hosting multiplayer inside the game. The goal is to simplify setup, world migration, mods and troubleshooting without requiring command-line knowledge.

This is a beta, not a stable 1.0 release. Community feedback, usability suggestions and bug reports are welcome. It is not affiliated with RocketWerkz, Valve or Playit. All features are free; donations are entirely voluntary. No Companion ads, subscription or telemetry.

**Join the community:** [r/DediDeck](https://www.reddit.com/r/DediDeck/) — share server setups, feedback, feature ideas and development updates.

## Supported games

| Game | Availability |
|---|---|
| ICARUS | Supported — Windows public beta |
| Valheim · Satisfactory · Palworld | Possible future support — not available |
| 7 Days to Die · Project Zomboid · Enshrouded | Possible future support — not available |
| ARK · Minecraft | Research candidates — not available |

We plan built-in game selection and game-specific management inside DediDeck, with no manual plugin installation. Linux and Windows-to-Linux server migration remain roadmap items. Additional games and dates are not guaranteed.

## Screenshots

![DediDeck Advanced Mode dashboard](docs/screenshots/advanced-dashboard.webp)

Actual v0.9.1.0 Windows screenshots. Private world names, mod filenames and backup paths are masked where visible. The server is stopped; the performance history is a real captured reading.

<details>
<summary>See DediDeck Easy Mode, Mod Centre and light theme</summary>

### Easy Mode dashboard
![Easy Mode dashboard](docs/screenshots/easy-dashboard.webp)

### Mod Centre
![Local server mod library and recovery controls](docs/screenshots/mod-centre.webp)

### Optional mod setup
![Easy Mode optional mods step](docs/screenshots/optional-mod-setup.webp)

### Installed mod inventory
![A scanned mod inventory containing one enabled mod](docs/screenshots/mod-inventory.webp)

### Light theme
![Mod Centre in the light theme](docs/screenshots/light-theme-mod-centre.webp)

</details>

<details>
<summary>Earlier v0.9.0.16 ICARUS Server Companion features (historical screenshots)</summary>

### Scheduled backups and optional rotation
![Automatic backup retention controls](screenshot-automation.png)

### Hardware readiness and CPU scheduling
![Performance](screenshot-performance.png)

### Network and LAN address stability
![Network](screenshot-network.png)

### Community and application updater
![Community and updater](screenshot-community.png)

### Language and high contrast preferences
![Language selection](screenshot-languages.png)

### Live log with warning and error navigation markers
![Live log](screenshot-live-log.png)

</details>

The occupied-server shutdown prompt, player session duration display and Windows power-plan controls are not pictured. The screenshots are hosted in the GitHub source repository, not bundled with the portable application.

## Getting started

1. Download the portable ZIP from the [Releases page](https://github.com/otopccut-oss/ICARUS-Server-Companion/releases). Extract **all** files into a normal folder. Do not run the launcher from inside the ZIP.
2. Double-click `Start-Companion.bat`. No separate .NET installation should be needed on supported Windows installations with Windows PowerShell 5.1 and .NET Framework WPF. The launcher uses process-local execution policy bypass, not a permanent system change. Review the scripts first if desired; do not circumvent organizational policies. It is not a signed executable or installer.
3. Choose a language on first launch (English is complete; Afrikaans, German, Spanish and French are partial previews). Change them in Settings → Appearance and language settings. Use the optional tutorial or skip it; reopen with **? Tutorial**. Hover over controls for explanations, including disabled options.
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

## What's new in v0.9.1.1 — Community & Startup Experience

- **Startup milestone monitor (Easy and Advanced):** after the pre-start backup step and accepted launcher request, DediDeck shows the observed dedicated-server worker, its owned local Steam query port, and a verified ICARUS discovery response. Five observed checkpoints, not an estimated engine loading percentage. The non-modal panel works across pages and can be hidden without affecting the server. It provides elapsed time and a Live log shortcut; after three minutes of unverified readiness it explains the delay and continues monitoring. Failed or ambiguous startup never shows completion. The original server console is untouched.
- **Steam build diagnostics:** parses the dedicated server app 2089300 public branch from nested Steam VDF metadata, retains known installed build information when the remote check fails, explains common timeout/login/network/metadata failures, and shows an actionable offline update route. SteamCMD update completion requires a successful app-specific result, not merely a pre-existing executable. Client and server build IDs are not comparable. Local Steam discovery does not guarantee remote connectivity or gameplay compatibility.
- **Community and identity:** new theme-matched DediDeck emblem in the WPF header, application/tray icon and classic fallback; direct r/DediDeck community link in the sidebar and Community page. Browser opens only on request. Free and local-first; no additional telemetry.
- **Upgrade compatibility:** repository, profile location, mutex, verified release asset filename convention and extraction constraints are unchanged. Existing settings and worlds remain in their current locations.

## What's new in v0.9.1.0 — DediDeck & Mod Centre Foundation

- New name and updated application branding, while retaining the ICARUS engine and all prior Windows functionality. Existing installations, saved settings, backups, and world locations remain unchanged.
- Local Mod Centre: refresh the server inventory, import a trusted local top-level .pak without overwriting, enable or disable a selected mod, remove with a verified backup, restore prior changes. Disabled mods are kept outside the game's Paks folder under the configured server data folder in `CompanionDisabledMods`. No automatic mod installation or deletion.
- Easy Mode offers an optional mod step before starting the server. Press Next if you play without mods. Existing client/server comparison, synchronization and export tools remain below the new server mod library.
- Keep game, dedicated server and SteamCMD closed for changes; back up important worlds independently. Removing or updating mods can damage mod-dependent worlds. SHA-256 verifies file integrity, not malware safety or gameplay compatibility. Large mod scans or copies can temporarily block the UI.
- No online mod browsing, automatic dependency detection, or second game integration in this candidate. This is a local foundation; Nexus integration needs policy/API review and testing.
- **Compatibility bridge:** existing versions still discover the same repository and exact legacy-named release ZIP. Do not rename the repository, package, shared settings folder or mutex during this transition. Windows release-gate tests are required before publishing.

## What's new in v0.9.0.24 — Intelligent Assistance

- Both dashboards display local health advice for setup, discovery, backup presence, drive free space, resource pressure and a bounded log sample. Unknown and transitional states remain explicit. Manifest presence is not fresh integrity verification.
- Easy Mode's Something is not working task opens its own plain-language health guidance; detail shortcuts lead to existing Diagnostics, Backups / Help and Live log pages. Log hints use conservative pattern matching, not AI, and never echo raw log contents.
- Mode-switch labels wrap within the sidebar. Removed obsolete version-specific batch launchers; start with `Start-Companion.bat`. No settings or server data are deleted.
- Windows regression, fresh-install and occupied-server shutdown tests remain required. Linux, migration and built-in multi-game selection remain future work.

## What's new in v0.9.0.21 — Beginner First

- Easy Mode now shows CPU core/thread count, verified P/E split where supported, RAM and last observed server-drive free space; separate server-only and gaming-plus-hosting advisory ratings. These are not speed tests or capacity guarantees.
- Everyday task buttons lead to guided setup steps; hardware advice stays on the Easy dashboard. Some world, networking, backup, repair and mod tasks still open shared detailed management pages.
- Choose how you will use the computer, confirm suggested starting settings (two or four players for a new configuration), and enter a new server name and player limit directly in the guide. No existing INI, CPU affinity, power plan or server files are changed by recommendations. Saving a new server uses the existing validation and confirmation flow.
- The guide includes same-PC connection instructions. Linux and Windows-to-Linux migration remain future work. English guide; Windows execution and rendering require validation.

## What's new in v0.9.0.18 — Easy Mode preview

- Choose Easy or Advanced Mode at first launch after the language dialog. Existing users keep Advanced Mode unless they choose otherwise. Change modes using the sidebar button. Only the local interface preference changes, not server settings.
- Easy Mode provides a simplified dashboard, a seven-step guided setup, basic readiness checks, recommended next task, and links to everyday server tasks. The installation and new-configuration shortcuts explicitly request approval and use the existing management functions. Existing INI settings are never automatically overwritten by the wizard. Back, Next and mode changes never run server actions.
- Advanced Mode retains the full management interface. Task pages are shared, so some detailed controls are still visible in Easy Mode. The new guide is in English for now.
- Local readiness checks do not guarantee gameplay or external connectivity. Router changes, external tunnel registration and choosing/importing worlds still require the user. Safe stop retains the existing occupancy warning and in-game shutdown procedure.
- Playit guidance now recommends loopback for the same-PC Steam Relay discovery setup, subject to the server binding and a real connection test.
- Windows regression and fresh-install testing are pending. Linux migration is a roadmap item only.

## What's new in v0.9.0.17 — shutdown warning hotfix

- Safe stop checks both local Steam occupancy counts and warns even when both report zero. External termination cannot be intercepted. Windows validation pending.

## What's new in v0.9.0.16 — accessibility & safety

- Restored the original automatic stretching layout; custom interface scaling is deferred following a window maximize/restore regression. Existing zoom preferences are ignored. The maintainer reports normal window resizing is restored; full regression verification remains pending.

- **Updater label:** initial and no-update messages now display the actual installed version.
- **Stop warning:** Stop Server requests fresh local A2S_INFO and A2S_PLAYER counts, even if player monitoring is off. A positive count from either is reported; zero or unavailable counts still produce a warning in the safe-stop confirmation. Zero is not proof of an empty or saved world. External console or Task Manager termination cannot be intercepted. The prompt defaults to cancel; no forced termination. A local query can briefly delay the prompt.
- **Appearance:** high-contrast secondary text in Settings. Custom interface size selection is deferred pending responsive layout work. Preferences are local and shared across portable versions; classic fallback retains its original appearance. If the modern UI becomes unusable, close Companion and rename `%LOCALAPPDATA%\IcarusServerCompanion\appearance.json` to reset only appearance preferences.
- **First-launch language selection:** English plus partial Afrikaans, German, Spanish and French previews. Navigation, selected shell labels and the preferences dialog are translated; technical messages, tutorial and most page content remain English. Preferences can be changed at any time. Full translation and community review are planned.

## Included from v0.9.0.11 — quality of life

- **Backups / Help:** a shortcut jumps directly to scheduled offline backup settings in Automation. Manual backups, restore and transfer recovery remain in Backups / Help.
- **Performance:** select from actual installed Windows power plans, including custom plans. Optional automatic maximum performance prefers the standard Ultimate then High performance GUID if installed. No new plans or overclocking. The prior plan is recorded before switching, restored when the selected server stops, when automation is disabled or when Companion closes. After a crash, Companion attempts recovery on the next launch; if Windows rejects restoration the record remains for retry. A different externally selected plan is left untouched. Auto mode is off by default and session-only; changing a plan affects the whole PC and may increase heat and battery consumption.
- **Server status:** larger green/yellow/red header with text. Green requires a recent local ICARUS A2S_INFO discovery reply from a socket owned by the selected server process. A process without verified discovery remains yellow; this is not a guarantee of world readiness or remote gameplay. Shutdown stays yellow until process exit; no forced kill. The status probe uses local UDP only and does not request player names.
- **Interface:** matching rounded scrollbars, gold hover/teal drag states, scroll-to-top action and clickable warning/error markers beside the bounded Live log preview. Markers are hints based on explicit `Warning:`, `Error:` or `Fatal:` text, not a complete diagnosis.
- **Network:** local LAN adapter details (IPv4, DHCP, MAC and gateway), a saved address baseline, periodic change warnings, router shortcut and DHCP reservation guidance. No router or Windows network configuration is changed. Addresses and adapter identifiers are stored only locally; review screenshots before sharing.

## Included from v0.9.0.6

- **Session intelligence (Automation):** current server process uptime and start time for the selected local installation. This is process uptime, not proof that a world or network endpoint has remained available.
- **Optional player connection durations:** opt in to local player monitoring and the duration display. Values are the server's A2S_PLAYER reports, not inferred join timestamps. Unsupported, incomplete or stale readings are unavailable; no individual session history is added or saved.
- **Optional game-exit notification:** if the local ICARUS game was observed running alongside a verified server process, then disappears for two monitor checks, Companion requests a Windows notification. Other players may still be online. No automatic stop, restart or forced shutdown. Companion must remain open (minimized or tray is fine); Windows notification settings may suppress the popup. The opt-in resets on exit.
- Corrected the updater's allowlist to accept the bundled Ko-fi SVG badge. If using an earlier v0.9.0.3 candidate, manually install this version because the earlier updater can reject the badge.

## What's included from v0.9.0.3

- Optional verified automatic backup rotation, with default pause behavior preserved.
- In Community, check for Companion updates manually or opt in to a six-hour check during the current session. Review the release notes and explicitly approve installation. GitHub release asset SHA-256 and size are checked; a new separate folder under `%LOCALAPPDATA%\IcarusServerCompanion\Updates` is created. Close this Companion (including tray) before manually starting the new one. To roll back, close the new version and launch your old folder. No app update automatically starts, stops or updates the game server. The first upgrade from v0.9.0 must be downloaded manually. This is not a signed updater; the digest verifies against GitHub's release metadata, not an independent publisher signature.
- English resource foundation for new maintenance controls and optional Ko-fi support buttons in the header and Community page. Full multilingual UI remains future work.

## Development roadmap

This is a living roadmap, not a promise of release dates. Changes will be announced after testing and publication.

| Status | Direction |
|---|---|
| Released in v0.9.0 | Dedicated server setup, world/mod management, networking, hardware readiness, monitoring, Guardian, offline backups, beginner tutorial |
| In testing (v0.9.0.24) | Easy/Advanced Mode, guided setup and everyday-task dashboard; intelligent local health advice and storage checks; Optional backup rotation, application updater, localization foundation, Ko-fi support, process uptime, optional current player duration snapshots, optional game-exit reminder, backup shortcut, Windows power plans, status indicator, themed scrollbars, LAN stability, occupied-server stop warning, accessibility settings and language previews |
| Planned | Adjustable font sizes and responsive layout, including maximize/restore and smaller display testing |
| Planned | Full multilingual UI and community translation contributions |
| Planned | Backup and restore centre with integrity checks and restore preview |
| Planned | Improved troubleshooting and privacy-friendly diagnostic reports |
| Candidate v0.9.1.1 | Startup milestone monitor, Steam build diagnostics, DediDeck branding and Reddit community access |
| v0.9.1.0 | Local Mod Centre: inventory, trusted .pak import, enable/disable, backup-first removal and restore |
| Planned v0.9.2.x | Optional online mod browsing and downloads via authorized provider APIs, subject to policy, permissions and testing |
| Planned v0.9.3.x | Mod compatibility/dependency advice where reliable, verified rollback, and client/server version warnings |
| Under consideration | Multiple server profiles, performance history, safe maintenance scheduling |
| Future investigation | Native Linux Companion interface and separate Wine/container server management; not supported by this Windows release |
| Future investigation | Windows-to-Linux migration wizard: offline verified export of selected saves, server configuration and supported mods; portable manifest, path and case checks, destination dry run, verified import, no overwrite by default, new target installation and rollback to Windows. Credentials excluded by default; optional explicit secure transfer. Never delete the original Windows server. Actual Linux compatibility must be tested. See [migration design](LINUX-MIGRATION-ROADMAP.md). |
| Long-term investigation | Shared game-server engine with separate adapters; potential candidates include Valheim, Palworld, Project Zomboid, 7 Days to Die, Satisfactory, Enshrouded, ARK and Minecraft. No additional game is supported or promised at present. |

DediDeck Server Companion is an independent, free, open-source passion project developed in my spare time. Community suggestions are welcome, but not every request will be implemented. Development and support are voluntary and best-effort. The roadmap may change based on safety, feasibility and available time; there are no promised release dates. Join [r/DediDeck](https://www.reddit.com/r/DediDeck/) for general community discussion and setup sharing. Use GitHub Issues for reproducible bugs and Discussions for suggestions. The priority is reliable ICARUS support before any multi-game expansion.

## Important limitations and safety

- One managed local server at a time. No remote RCON administration or guaranteed graceful shutdown; do not start the server externally during maintenance. Guardian only handles verified abnormal exits of a Companion-launched process, not hangs or corruption. It is optional, with bounded retries.
- Backups and transfers are offline only. Scheduled backups wait until stopped; caps pause by default. Optional rotation removes only oldest complete, hash-verified automatic backups after the new copy is verified; retain at least two verified copies. Manual and incomplete backups are never selected. The cap can briefly be exceeded and sufficient free disk space for a full new backup is required. If safe rotation is impossible, backups pause. Manual transfers/backups can temporarily block the UI. Automation and CPU profile preferences are session-only; Companion must remain running for schedules and Guardian. No automatic server shutdown, restart or game update based on player counts.
- World sync copies the chosen main prospect, not character profiles or history. Mod support covers top-level .pak files, not mod merging, dependencies or automatic compatibility checks. Changes can damage mod-dependent worlds. Always test with disposable saves and maintain a separate backup.
- Steam queries may be unavailable or stale, may omit players, and do not establish successful gameplay or independent external access. Names are sampled, not definitive join/leave records. Playit is a separate service with its own terms and possible fees; no Playit credentials or binaries are included. A query ping is not gameplay latency.
- Health advice is heuristic. No direct game FPS, GPU load, per-core saturation or temperature measurement. Build IDs of distinct Steam apps cannot prove compatibility.
- No game assets, dedicated server binaries, SteamCMD binaries or third-party mods are bundled. Network actions such as downloads, Steam metadata queries, public IP lookup and Playit queries use external services only through their intended features. Diagnostic and activity text may contain private data; review before sharing. Private configuration backups contain passwords.

## Beta testing and feedback

Run `Run-Beta-Tests.bat` with ICARUS, SteamCMD and Companion closed. Eighteen suites cover the existing Windows features, local Mod Centre and startup milestone fixtures. The published v0.9.0 passed all ten Windows suites on the maintainer’s PC. The maintainer reports the v0.9.0.16 window layout works correctly on Windows. All eighteen suites and the remaining manual checks must pass before publication. See [BETA-TEST-CHECKLIST.md](BETA-TEST-CHECKLIST.md).

Use [Issues](https://github.com/otopccut-oss/ICARUS-Server-Companion/issues) to report problems or suggest improvements and [Discussions](https://github.com/otopccut-oss/ICARUS-Server-Companion/discussions) for questions; see [CONTRIBUTING.md](CONTRIBUTING.md). For vulnerabilities use private reporting per [SECURITY.md](SECURITY.md). The Community page creates an editable draft locally and never sends it automatically. Please remove passwords, IPs, world/player names, paths and private logs. 

## Documentation

- [Beginner guide](BEGINNER-GUIDE.md)
- [Technical notes](TECHNICAL-NOTES.md)
- [Changelog](CHANGELOG.md)
- [Official ICARUS dedicated server wiki](https://github.com/RocketWerkz/IcarusDedicatedServer/wiki)
- [Playit ICARUS guide](https://playit.gg/support/icarus-dedicated-server-windows/)
- [MIT license](LICENSE) (Companion source only; third-party names and software belong to their respective owners.)

Contributions are welcome. Development and support are voluntary. Please be kind to other community members.
