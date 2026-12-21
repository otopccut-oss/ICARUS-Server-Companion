# DediDeck Server Companion

**v0.9.5.0 — Multi-Game Public Beta candidate | Windows 10/11 | Free & open source**

**Less configuring. More gaming.**

DediDeck (formerly ICARUS Server Companion) is an independent, gamer-built companion for hosting dedicated game servers on your own PC. Select a game directly from the library, set up your server, keep your world safe and play with friends. No separate game-selection plugins, paid tiers, advertisements or Companion telemetry.

[Download from GitHub Releases](https://github.com/otopccut-oss/ICARUS-Server-Companion/releases) · [Website](https://otopccut-oss.github.io/ICARUS-Server-Companion/) · [Join r/DediDeck](https://www.reddit.com/r/DediDeck/)

## Supported game library

| Game | Integration / current testing evidence |
|---|---|
| ICARUS | Established Windows integration |
| Valheim | Windows beta adapter; maintainer tested installation, startup, gameplay, backups and shutdown |
| Windrose | Windows beta adapter; maintainer tested gameplay and setup |
| Minecraft Java Edition | Vanilla Windows beta adapter; real player join, backup and safe-shutdown acceptance pending as of packaging |
| Minecraft Bedrock Edition | Native Windows beta adapter; initial maintainer multiplayer test passed; complete persistence/backup regression pending |

This candidate contains all five game workspaces. **One independent managed server per game edition**, subject to available PC resources and port-conflict checks. Multiple instances of the same game are not supported yet. See the individual game guides. Java and Bedrock are separate editions, with distinct network protocols and save formats; one is not a substitute for testing the other. Other titles in the searchable research catalogue are not supported yet.

## What DediDeck does

- **Easy Mode**: guided steps, plain-language hardware suitability advice, common server tasks, optional tutorials and contextual help.
- **Advanced Mode**: detailed ICARUS administration, process monitoring, automation, live console, backup/recovery controls and player/connection guidance.
- **Game Library and fleet**: choose a game in either dashboard mode, use independent workspaces, and keep other healthy managed servers running. Separate storage and guarded starts, backups and shutdown protect your existing data.
- **Server installation and updates**: SteamCMD for ICARUS, Valheim and Windrose; official vanilla release discovery for Minecraft Java and Bedrock. Java requires a compatible runtime, Bedrock uses its native Windows server.
- **Local Mod Centre for ICARUS**: import trusted ZIP/PAK, tick enable/disable, review active mods for next startup, copy to/from your local game, backup before changing files and share fingerprinted mod profiles with friends.
- **Networking**: game-specific join address or invite-code copying and guidance. Actual connectivity must be tested; copied addresses and startup markers alone do not prove a remote player can join.
- **Performance and accessibility**: ICARUS resource monitoring, hardware-readiness advice, optional supported hybrid CPU affinity and Windows power profiles, dark/light themes, font sizing, language previews and contextual help. Features vary by game.

The public candidate does not include direct Nexus API browsing, keys, or automatic Nexus downloads. Use the regular browser to obtain trusted mod files and import them locally. Optional link references in shared profiles still work. Online provider integration is planned after the required registration and approved workflow.

## Get started

1. Download the **portable release ZIP**, not GitHub's automatically generated source archive. Extract all files into their own folder. Keep the previous working folder for rollback.
2. Stop dedicated servers safely, close the previous DediDeck including its tray icon, then run `Start-Companion.bat`. Windows PowerShell 5.1 and .NET Framework WPF are required. The launcher uses a process-local execution-policy override; review source and follow your local policies.
3. Choose **Easy Mode** for guided setup, or **Advanced Mode** for detailed controls. Select **Choose game** on the dashboard. For Minecraft, review the EULA yourself before installation.
4. Use the game-specific guide; keep an independent backup of important worlds and test with a disposable world before using real saves.
5. Start the managed server, wait for its real native readiness signal and test joining with your client. Stop safely and verify the resulting backup.

The existing ICARUS profile and selected server/data paths are preserved. Valheim, Windrose, Java and Bedrock use independent directories under `%LOCALAPPDATA%\DediDeck\Games`. The Classic fallback remains ICARUS-only.

## Screenshots

Actual Windows captures of **DediDeck v0.9.5.0** and its five game workspaces. Private connection details, local paths and selected filenames are covered; displayed server states and health warnings are unchanged. Preview screens do not establish that every game has passed acceptance testing. Click any image for full size.

**Advanced Mode — ICARUS running**

Real server CPU, memory, five-minute history, session controls and health advice.

[![Advanced Mode — ICARUS running](docs/screenshots/advanced-dashboard.webp)](docs/screenshots/advanced-dashboard.webp)

**Game Library**

Choose ICARUS, Valheim, Windrose, Minecraft Java or Minecraft Bedrock directly in DediDeck.

[![Game Library](docs/screenshots/game-library.webp)](docs/screenshots/game-library.webp)

**Easy Mode**

Guided setup, common tasks and hardware advice.

[![Easy Mode](docs/screenshots/easy-dashboard.webp)](docs/screenshots/easy-dashboard.webp)

**ICARUS Local Mod Centre**

Import ZIP/PAK files, enable or disable mods, review next-startup configuration and copy between installations.

[![ICARUS Local Mod Centre](docs/screenshots/mod-centre.webp)](docs/screenshots/mod-centre.webp)

<details>
<summary>More screenshots — game workspaces, performance, backups and light theme</summary>

**Valheim — running**

The beta workspace with world settings, crossplay and private invite-code copying. Player connection tested by the maintainer.

[![Valheim — running](docs/screenshots/valheim-workspace.webp)](docs/screenshots/valheim-workspace.webp)

**Windrose — starting / active**

The beta workspace with its isolated settings and private invite-code copying. Gameplay and setup tested by the maintainer.

[![Windrose — starting / active](docs/screenshots/windrose-workspace.webp)](docs/screenshots/windrose-workspace.webp)

**Minecraft Java Edition — beta setup**

Vanilla server installation and Java checks. Actual player connection, backup and shutdown acceptance remain pending.

[![Minecraft Java Edition — beta setup](docs/screenshots/minecraft-java-workspace.webp)](docs/screenshots/minecraft-java-workspace.webp)

**Minecraft Bedrock Edition — beta setup**

Native Windows server setup. Initial multiplayer test passed; complete persistence and backups still need validation.

[![Minecraft Bedrock Edition — beta setup](docs/screenshots/minecraft-bedrock-workspace.webp)](docs/screenshots/minecraft-bedrock-workspace.webp)

**Hardware & performance**

Hardware readiness, supported CPU scheduling profiles, Guardian and recording controls.

[![Hardware & performance](docs/screenshots/performance.webp)](docs/screenshots/performance.webp)

**Automation & backups**

Scheduled offline backups, opt-in retention, rotation and maintenance reminders.

[![Automation & backups](docs/screenshots/automation-backups.webp)](docs/screenshots/automation-backups.webp)

**Startup status — detail**

Cropped detail of the starting state, startup panel and live log access.

[![Startup status — detail](docs/screenshots/startup-progress.webp)](docs/screenshots/startup-progress.webp)

**Light theme — ICARUS stopped**

The same dashboard controls with the light theme and actual health advice.

[![Light theme — ICARUS stopped](docs/screenshots/light-theme-dashboard.webp)](docs/screenshots/light-theme-dashboard.webp)

</details>

See the [project website](https://otopccut-oss.github.io/ICARUS-Server-Companion/) for the full gallery.

## Development roadmap

- [x] ICARUS management, guided setup, backups, mods and hardware insights
- [x] Integrated game selection, isolated workspaces and game-specific joins
- [x] Valheim and Windrose beta adapters
- [x] Vanilla Minecraft Java and Bedrock adapters (remaining Windows validation tracked above)
- [ ] More complete resource intelligence for multiple servers, gaming and streaming concurrently
- [ ] Authorized online mod integration and cross-game mod-specific workflows
- [ ] Additional dedicated server games, multiple instances per game
- [ ] Native Linux companion and tested Windows-to-Linux migration
- [ ] Improved accessibility, translations, recovery and networking guidance

Feature requests are welcome. Planned features are not guaranteed commitments or dates.

## Documentation and testing

- [Beginner guide](BEGINNER-GUIDE.md) (primarily ICARUS)
- [Valheim](VALHEIM-PRIVATE-TEST.md) · [Windrose](WINDROSE-PRIVATE-TEST.md) · [Minecraft Java](MINECRAFT-PRIVATE-TEST.md) · [Minecraft Bedrock](BEDROCK-PRIVATE-TEST.md)
- [Fleet testing](FLEET-PRIVATE-TEST.md) · [Mod Centre](SIMPLE-MOD-CENTRE-GUIDE.md) · [Mod Profiles](MOD-PROFILES-GUIDE.md)
- [Public release checklist](BETA-TEST-CHECKLIST.md) · [Changelog](CHANGELOG.md) · [Roadmap](MULTI-GAME-ROADMAP.md)
- [Maintainer release steps](MAINTAINER-RELEASE.md)

**Beta:** run `Run-Beta-Tests.bat` (29 Windows suites), then complete real-game tests. This is not a signed installer or commercial support service. Save data separately before mods, updates or removal, and review warnings before making changes. Some game-related operations depend on official service availability; server/world compatibility and remote networking are not guaranteed. Windows-to-Linux migration is planned, not available.

## Support the project

Everything remains free. If DediDeck saves you some time and helps you get back to gaming, optional donations are always appreciated.

[![Buy me a coffee](kofi-support.svg)](https://ko-fi.com/otopccut)

Share ideas and reproducible issues on [GitHub](https://github.com/otopccut-oss/ICARUS-Server-Companion/issues) or [r/DediDeck](https://www.reddit.com/r/DediDeck/). Development and support are voluntary and best-effort; please use the documentation and avoid sharing private server or account details.

MIT license for DediDeck's own source. Independent, unofficial project; not affiliated with game developers, Valve, Microsoft, Playit or Nexus Mods. Game names are used to identify compatibility. [Third-party notices](THIRD-PARTY-NOTICES.md).
