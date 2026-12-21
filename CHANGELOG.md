# v0.9.5.0 — Multi-Game Public Beta candidate

- Prepared a five-game workspace public candidate: established ICARUS, maintainer-tested Valheim and Windrose, initial multiplayer-tested Bedrock, and Java awaiting real player acceptance.
- Removed unapproved online Nexus API browsing, authorization and downloads from the public source and runtime. Local archive staging, Mod Centre and shareable profile references remain; browser download only.
- Bundled original PNG bytes as bounded local base64 text artwork (SHA-256 checked in memory), retaining old updater ZIP allowlists in v0.9.0.21 and later. No weakening of old archive/hash verification.
- Added offline local archive tests and expanded Java/Bedrock tooltip acceptance fixtures. Public package stays isolated and side-by-side, with all 29 Windows suites.
- Updated supported game descriptions and public release documentation. Remaining Windows runtime tests required before publication.

## Historical development milestones (private features listed below are not necessarily shipped in public v0.9.5.0)

# v0.9.4.0 — Minecraft Bedrock Edition (private test)

- Added a separate native Bedrock Windows workspace and original library thumbnail.
- Official stable download discovery or trusted manual ZIP, guarded extraction, versioned installation, local integrity records and world-preserving staged update.
- World, gameplay, port, LAN and optional Gamertag allowlist settings; verified offline world import/backup.
- Native readiness, console, RAM/uptime, safe stop and separate IP/port copy actions; optional Windows loopback exemption with explicit consent.
- Fleet path/port reservations, window close guard, theme and tooltips; 29 offline Windows suites. No Windows runtime claims or public release.

# v0.9.3.9 — Minecraft Java Edition (private test)

- Added isolated vanilla Minecraft Java workspace and fleet state, independent of the three previous games.
- Official Mojang stable release metadata and size/SHA-1 verification; version-specific JARs, transactional active record and repair.
- Explicit EULA, Java major/64-bit validation, RAM headroom and TCP conflict checks; guided settings and world import.
- Native stdin stop, captured console, observed readiness, local/LAN copy, SHA-256 verified offline backups.
- Updated both themes, original sandbox artwork, Windows fixture suite and private acceptance instructions.
- Actual Java downloads, server startup, multiplayer and WPF tests remain pending. Bedrock is next; public release remains gated.

# v0.9.3.8 — Multi-Server Foundation (private test)

- Modeless Valheim and Windrose workspaces with independent state, process monitoring and navigation back to ICARUS.
- Fleet overview in Easy and Advanced dashboards, one managed session per title, existing window focus and close protection.
- Conservative port and storage overlap guards; allow offline work with other healthy games online; serialize installers.
- Theme synchronization, fixture suite and mixed-game acceptance checklist. Windows runtime testing pending.
- Minecraft Java and Bedrock next; no GitHub publication at this milestone.

# v0.9.3.7 — Stability & Connectivity (private test)

- Initialize fresh SteamCMD and retry the same app once for transient exit 7 or missing configuration; no success inferred from an existing executable alone.
- Theme-aware editable and non-editable combo templates for WPF game/appearance/mod dialogs.
- Valheim session-scoped native six-digit join-code detection, copy invite, Steam loopback and LAN address buttons, clear connection help; hide known invite codes in app log preview.
- Add invite/connection controls to the shared game-integration acceptance checklist and plan separate server/system CPU readings as part of Resource Intelligence.
- Maintainer reported Valheim installation, startup, local connection, backup and shutdown worked in v0.9.3.6, and Windrose installation worked after manual retry. New code still requires Windows validation and the public release gate.

# v0.9.3.6 — Windrose Install & Setup Hotfix (private test)

- Fix protected-path JSON array handoff for Windrose and Valheim; retain individual absolute paths.
- Fresh Windrose install/start bypass the empty backup job; existing native data continues to require backup. Recheck fresh path at launch and in installer.
- First-run editable draft settings, preserved until explicit native Save or discard. No synthetic game JSON or automatic password application.
- Improve install failure reporting and add regression fixtures. Actual Windows tests outstanding; multi-server milestone moves to v0.9.3.7.

# v0.9.3.5 — Windrose Startup Hotfix (private test)

- Replaced a typographic apostrophe in a single-quoted PowerShell string that prevented the Windrose workspace from loading on Windows.
- Added a source-wide smart-quote guard to the Windows parser smoke test. No changes to save, server, SteamCMD, or backup behavior.
- Windows retest required. Multi-server milestone moves to v0.9.3.6.

# v0.9.3.4 — Windrose Integration & Game Library Artwork (private test)

- Added a Windrose workspace, SteamCMD app 4129620 and isolated native save/config folders.
- Offline native JSON editor and world metadata selection retain game identity and unknown fields, with a verified original config copy.
- Launch the official foreground batch, monitor new log evidence and actual process state, copy invite code; manual publisher-documented console close with post-exit backup. No force termination or claimed save consistency.
- Added larger game thumbnails, search by name/genre/status, official media-resource links, local PNG/JPEG overrides and reset. Bundled original art remains; no unauthorized publisher assets included.
- Retained the one-managed-game boundary, updated package/version metadata and included a 26th Windows fixture suite. Windows and multiplayer testing are still outstanding.

# v0.9.3.3 — Valheim First Integration (private test)

- Added an integrated Valheim workspace reached through the game library in either mode.
- Reused the shared SteamCMD installer for app 896660, with isolated game data, installation, logs, configuration and backups.
- Added validated server settings, Windows-user-protected password persistence, offline world pair import and verified backups.
- Added owned process startup, actual log-based readiness, live log, uptime/RAM and verified-console graceful shutdown request.
- Guarded against switching or launching competing managed games; Windrose remains planned.
- Added Valheim fixture coverage (25 suites in total), updated game-catalog and themed-window smoke tests.
- Private test only: Windows runtime, real SteamCMD and multiplayer tests remain outstanding.

# v0.9.3.2 — Dashboard & Theme Polish (private test)

- Game selection moved out of the sidebar into the server control area on both dashboards, using one shared library action.
- Shared native caption theme helper for the main window and all DediDeck-themed WPF dialogues. Exact caption and text palette on supported Windows 11 builds; immersive dark fallback where supported, with system high contrast respected.
- Existing window chrome (resize, maximize, close, dragging), server operations, game availability and interface mode behaviour are unchanged.
- Windows regression and caption rendering tests remain required.

# v0.9.3.1 — Visual Game Library & Server Maintenance (private test)

- Three original game-themed artwork tiles and detail images bundled locally.
- Searchable, non-operational research list of 66 additional titles from the user-supplied spreadsheet; ICARUS remains the only manageable game.
- One server maintenance dialog under Install: uninstall, reinstall using existing SteamCMD, or remove identified dedicated-server data.
- Preserve data by default; reviewed paths, typed confirmation, offline and protected-path checks, file metadata revalidation and verified backup identification.
- Unrecognized files, client data and shared SteamCMD are not removed. No automatic server restart.
- New contextual tooltips, isolated removal fixture suite, and visual library smoke checks. Windows execution and Nexus registration remain release gates.

# v0.9.3.0 — Multi-Game Foundation (private integration test)

- Native Game Library from the sidebar in Easy and Advanced Mode, with themed keyboard-accessible selection and contextual help.
- Built-in game catalogue for ICARUS, Valheim and Windrose; only ICARUS is manageable in this build.
- Game-scoped context boundary preserves the legacy ICARUS profile exactly and reserves separate future-game paths without creating them.
- Preview selection cannot reach a game engine. Existing ICARUS start, stop, mods, backups, settings and network behavior remain unchanged.
- Added game-catalogue and game-library regression coverage. No public Nexus release or updater asset yet.

# v0.9.2.4 — Contextual Help (private integration test)

- Expanded action-specific help across the modern main shell, legacy-backed WPF pages and all new mod dialogs.
- Consistent theme-aware, wrapped hover text with accessibility help and disabled-control support; dynamically generated mod checkboxes explain draft versus applied state.
- Added WPF help coverage regression suite. No changes to server lifecycle, file-transfer or Nexus download logic. English help text; preview translations unchanged.
- Private Nexus test gate remains in effect.

# v0.9.2.3 — Mod Centre Simplified (private integration test)

- Drag-and-drop ZIP/PAK import, destination selector (server/game/both), reviewed version replacement, and Nexus staging handoff.
- Searchable checkbox server library; offline verified enable/disable, in-memory draft retention, manual start guard and applied startup list.
- Non-deleting copy directions; keep server-only and game-only files, skip disabled server files during game-to-server copies.
- Added explicit recovery controls, separate world-save transfer shortcut and synthetic regression suite.
- Existing world data, profile tool and Nexus browsing retained. Windows acceptance and Nexus registration pending.

# v0.9.2.2 — Mod Profiles & Friends (private integration test)

- Added shareable metadata-only mod profiles, exact client comparison and optional Nexus receipt references.
- Added a standalone client-only profile launcher, auto-detection, trusted local PAK/ZIP staging and link/checklist actions.
- Added reviewed client sync with all sources verified, default keep-extra mode, opt-in exact mirror and verified transfer backups.
- Added guarded client restore and offline synthetic profile tests; no automatic download or dependency resolution.
- Existing server management, data locations, and Nexus catalogue unchanged. Private test only until registration and acceptance.

# v0.9.2.1 — Nexus Catalogue (private integration test)

- Added paged Nexus V2 catalogue browsing and name search (25 records/request), sort and optional exact category; retained V1 feeds and ID/URL lookup.
- Added optional selected-mod image preview, available catalogue details and Nexus account download-history update indicator; no automatic update claims.
- Added browser-download ZIP/PAK staging for free accounts and optional in-memory connection across dialog reopen.
- Added read-only receipt-to-active-PAK SHA-256 comparison. Manual imports are explicitly unlinked.
- Added offline fixtures for requests, responses, previews, manual archives and local receipt matching. Windows and live account acceptance remain pending.
- Private test only. No public release or updater asset before registration.

# v0.9.2.0 — Nexus Foundation (private integration test)

- Added Nexus account, catalogue, file selection, staged download and selected server .pak import.
- Preserved v0.9.1.1 core server and backup workflows. No public release until Nexus registration and Windows checks.
- Added offline Nexus fixture and XAML smoke tests.

# v0.9.1.1 Public Beta candidate — Community & Startup Experience

- Add a dismissible startup monitor in the WPF shell, visible in both modes and across pages. Tracks five observed milestones including locally verified query response; no artificial percent, countdown, or automatic stop. Existing console and safety checks unchanged.
- Stop hiding Steam build check failures behind a single unavailable message. Scope nested VDF metadata to app 2089300, depots/branches/public; identify timeout, anonymous login, network, missing metadata and exit-code failure. Preserve known local build data. Do not compare game client and dedicated server build IDs.
- Offline Install / Update now requires SteamCMD's explicit app-specific success line in addition to a successful process exit and server executable. Show the installer outcome instead of silently treating an existing executable as success.
- New DediDeck emblem matched to the application palette; direct opt-in subreddit links.
- Preserve existing legacy updater package name, URL, SHA-256 validation, flat archive constraints and side-by-side settings.
- Add startup milestone test suite and extend admin, readiness, updater and native shell fixtures. Windows/SteamCMD live verification is required before publication.

# v0.9.1.0 Public Beta candidate — DediDeck & Mod Centre Foundation

- Rename the application and public-facing product to DediDeck Server Companion (formerly ICARUS Server Companion). Current support remains ICARUS on Windows only.
- Keep the legacy GitHub release endpoint, ZIP asset name, mutex, LocalAppData folder and server paths so existing users can update side by side.
- Add offline local .pak inventory, trusted local import, enable/disable in a separate storage folder, backup-first removal and recovery. Keep existing synchronization and verified mod-pack export.
- Add optional mod setup to Easy Mode. Add regression fixtures for local file safety and legacy updater compatibility.
- Windows execution and WPF rendering must be validated before release. Online mod providers, additional games and Linux are not implemented.

# v0.9.0.24 Public Beta — Intelligent Assistance

- Wrap full Easy/Advanced switch labels in the sidebar without changing overall window scaling.
- Add shared read-only dashboard health advice and beginner troubleshooting navigation, including bounded log hints, storage, backup presence, memory pressure and discovery state. Unknown readings never imply healthy; no automated repair.
- Remove obsolete version-specific launchers; retain normal, classic fallback and regression launchers. Add advisory fixtures and mode layout checks; Windows validation pending.

# v0.9.0.21 Public Beta — Beginner First

- Simplified Easy Mode hardware assessment with separate usage ratings.
- Everyday task navigation and plain-language setup guidance.
- New-server naming and player limit controls with explicit recommended setup confirmation. Existing configurations and hardware settings are not modified by recommendations.
- Expanded hardware and UI regression fixtures; Windows tests pending.

# v0.9.0.18 Public Beta — Easy Mode preview

- Add a saved, reversible Easy/Advanced interface mode, with first-run choice for new users and Advanced default for existing users.
- Add a simplified dashboard and seven-step guided setup with read-only next-task suggestions and explicit install/new-config shortcuts. Share existing server actions, offline guards, backup and shutdown protection; no silent server changes.
- Clarify same-PC Playit loopback guidance. Add Windows-to-Linux server migration to the future roadmap, not implemented in this build.
- Add preference and workflow fixtures plus WPF mode-switch tests. Windows execution pending, including the previous occupied-server stop hotfix.

# v0.9.0.17 Public Beta — shutdown warning hotfix

- Query both local Steam occupancy counts before Safe stop. Warn on all outcomes, including zero or unavailable counts, and default to cancel in both interfaces. No external termination interception.
- Record the warning result without player names; add regression fixtures. Real occupied-server test pending.

# v0.9.0.16 Public Beta — responsive layout rollback

- Defer custom interface size selection and restore the original automatic stretching shell. Ignore prior saved zoom values while retaining language and high contrast.
- Add legacy preference and layout resize regression fixtures; Windows maximize/restore validation pending.
- Keep all server management and localization improvements.
- Correct stale updater status text to use the current version in both initial and no-update messages. Add two source-level checks to the updater suite.
- Refresh the GitHub screenshot gallery with actual v0.9.0.16 captures and opaque privacy redactions.

# v0.9.0.15 Public Beta — dialog scaling hotfix

- Handle unlimited WPF dialog height without integer conversion when interface scaling exceeds 100%.
- Add regression fixtures for unlimited dialog height and all enlarged interface scales. Windows validation pending.

# v0.9.0.14 Public Beta — Accessibility & Safety

- Added fresh player occupancy warning before safe stop, without storing names.
- Added saved interface scaling and high contrast text.
- Added first-launch language selection and partial Afrikaans, German, Spanish and French previews.
- Added Linux to future roadmap; no Linux binaries included.
- Added isolated accessibility tests and extended WPF smoke tests. Windows validation required.

# v0.9.0.11 Public Beta — quality of life test candidate

- Backups / Help shortcut directly to automated backup settings.
- Installed Windows power plan selection and opt-in maximum-performance mode; conservative restore journal and external-change protection.
- Larger green/yellow/red state indicator; verified local discovery, explicit startup and pending shutdown. No forced termination.
- Theme-aware rounded scrollbar templates, gold hover and teal drag, scroll-to-top button and clickable bounded log severity markers.
- DHCP and LAN address stability guidance, local baseline and address-change warning. No router changes.
- Added quality-of-life fixtures and expanded WPF checks. Windows testing outstanding.

# v0.9.0.6 Public Beta — session intelligence test candidate

- Add selected-installation server process uptime and start time to Automation.
- Expose optional server-reported current player connection durations with stale/incomplete checks. Remove individual player name change logging; no new individual session history.
- Add opt-in local game-exit Windows reminder with two-sample debounce. No server action.
- Allow bundled Ko-fi SVG in the updater, keep all previous backup and support protections, add a public development roadmap draft and a twelfth regression suite. Windows testing pending.

# v0.9.0.3 Public Beta — community update candidate

- Opt-in verified oldest-first automatic backup rotation. Default remains pause; minimum two verified copies, no manual/incomplete deletion, temporary space needed.
- Optional GitHub updater, SHA-256 verification and separate-folder install with manual launch and rollback by reopening the previous version.
- English resource foundation for new controls; optional Ko-fi support buttons (yellow Buy me a coffee header button and Community), plus a matching clickable README badge, configured with the maintainer-provided public profile. Full language selection and translations are not implemented.
- New regression fixtures and Windows test runner expanded to eleven suites. Published v0.9.0 passed its ten Windows suites; this candidate is not yet Windows-tested.

# v0.9.0 Public Beta — final candidate

- Normalize Steam library paths and deduplicate with ordinal case-insensitive comparison; retain distinct libraries.
- Add explicit GitHub repository, Issues and Discussions buttons and tooltips. Funding remains deferred.
- Earlier v0.9.0 candidate passed all ten Windows suites on 14 December 2026. Rerun after these changes; final-candidate tests are pending.

# v0.9.0 Public Beta — launch candidate

- Public Beta version labels and updated local community guidance.
- Consolidated current README, technical notes, privacy and release checklist.
- Existing v0.8.6 feature engines retained; no new automation or optimization behavior.
- Windows regression tests and actual repository/support URLs still require maintainer sign-off before publishing.

# v0.8.6 Beta — Hardware Readiness & Adaptive Guidance

- Add local CPU/RAM advisory assessment with separate combined-use and server-only modes; non-blocking, unknown readings explicit, default affinity unchanged.
- Add Dashboard summary/shortcut, Performance readiness card, first-run tutorial step, contextual tooltips, and official game requirements link.
- Reuse existing system RAM and administration telemetry for conditional performance guidance. No GPU/FPS/drive-media measurements or automatic changes.
- Add pure readiness tests, extend CPU UI and WPF tests, update beginner and beta checklists. Windows runtime testing pending. Public launch remains v0.9.0 Beta.

# v0.8.5 Beta — Final Polish & Stability

- CPU affinity controls start disabled and become available only for a validated-by-policy Intel two-class hybrid topology with sufficient core masks.
- Conventional CPUs and uncertain/unsupported hardware stay on Default with no Companion affinity changes; explicit backend guard and disabled WPF inputs.
- All CPU profiles remain session-only and opt-in; telemetry and Guardian remain independent.
- Updated beginner help and disabled-control explanations; added CPU eligibility and WPF disabled-selection fixture assertions.
- Add Windows test runner, public-beta regression checklist and contribution/security guidance. Public release still planned as v0.9.0 Beta; no donation or repository URLs invented.
- Windows execution and real hardware compatibility checks pending.

# v0.8.0 Beta — Advanced Server Administration

- New native WPF Administration and Community pages, vector icons, themed cards and help.
- Explicit offline anonymous SteamCMD build metadata check; compare installed and public server builds; show local client build separately when known.
- Reuse existing offline backup/update flow, lock offline operations during metadata check.
- Advanced independent lobby timers, non-admin launch permission, private verified configuration backup, preview/import/export non-secret policy profiles and validation.
- Preserve advanced timers on normal Settings saves unless the keep-world switch changes; deletion remains admin-only.
- Read-only CPU, working-set, storage and bounded log error advisories.
- Editable local privacy-conscious issue report and suggestion template; actual repository and support URLs deferred to public beta.
- Expanded tutorial/tooltips; Windows fixture tests included, not run here. Public release remains v0.9.0 Beta.

# v0.7.0 — Automation & Player Monitoring

- Add native WPF Automation page, contextual tooltips and tutorial step.
- Opt-in local A2S player polling, reported count/name change history, unknown/stale states.
- Optional offline-only background backups, verified manifests, copy and storage caps; no automatic deletion.
- Pause or queue an offline copy, guard server startup/offline maintenance while backup job runs.
- Optional maintenance reminders only, no automatic shutdown or scheduled restart.
- Session-only controls and history. Existing manual transfers and backup operations remain synchronous.
- Add fixture test suite; Windows runtime testing pending.

# v0.6.5 — Beginner Experience

- Optional first-run, eleven-step WPF tutorial, with Back, Next, Finish, Skip and navigation to real sections.
- Persistent header Tutorial button; separate local seen marker, no server configuration changes.
- Contextual themed tooltips for all management buttons and switches, editable inputs, list selectors, sidebar and dashboard, including disabled actions; accessible help text.
- Offline beginner guide. Existing engine files preserved; classic fallback retained.
- Extended Windows smoke test; Windows runtime remains unverified.

## 0.6.4 — Complete WPF Interface

- Replace visible embedded WinForms pages with native WPF controls and grouped, proportional layouts on all eleven management pages. Hidden original engine controls retain state and action bindings.
- Add rounded text/password inputs, switch controls, list and dropdown templates, wrapped action buttons, and themed notices and default-cancel confirmations.
- Preserve the working 0.6.3 dashboard, typed theme brush helper and classic fallback. Existing server, networking, transfer, backup and performance engines unchanged.
- Expand isolated Windows smoke tests for native page state, password masking, list selection, action gating, themes and dialog defaults. Windows compilation, rendering and runtime tests pending.
- System pickers/tray menu retain native Windows styling; file transfer responsiveness and animation polish remain future work.

## 0.6.3 — WPF Theme Hotfix

- Fix native brush assignment at theme initialization and switching using typed CLR code.
- Add regression checks for resolved chart and navigation brush properties.
- Retain all server engines and the classic fallback. Windows runtime testing pending.

## 0.6.1 — Sidebar & Visual Refresh beta

## 0.6.2 — Modern UI Reconstruction

- Native WPF XAML dashboard, grouped icon navigation, rounded cards and controls, responsive layout, CPU and RAM history, and activity log.
- Light/dark resource palettes and best-effort native title-bar theming.
- Existing advanced WinForms pages hosted as a staged migration; classic fallback launcher.
- Added isolated Windows WPF smoke test. ZIP and XML structure checked on Linux; PowerShell parsing and WPF rendering/runtime not executed here.
- No server, networking, transfer, backup or performance engine changes.

- Replace horizontal tabs with left-side custom-drawn navigation and active selection accent.
- Enlarge the dashboard and chart; adjust contrast, action colours and activity footer.
- Distinct versioned launcher and title; clearer existing-instance warning.
- Keep existing engines and settings unchanged. Windows UI execution remains unverified.

## 0.6.0 — UI Polish & Stability beta

- Dashboard with CPU/RAM cards, rolling CPU history, session and protection status, and setup checklist.
- Dark/light content themes, local appearance preference, original icon, resizable shell and scrollable tabs.
- Bounded read-only log preview, filtered session events, explicit tray hide/restore and normal safe exit.
- Preserved original network, transfer, performance and backup engines byte-for-byte.
- Added Test-Dashboard.ps1; Windows GUI, PowerShell runtime and display scaling testing pending.
- Scheduled automation, update notifications, player counts and background transfer operations deferred.

## 0.5.0 — Performance Intelligence beta

- Read-only hardware and Windows CPU efficiency-class topology detection.
- Optional Balanced and Gaming Priority affinity profiles, original-mask restore and launch opt-in.
- Live uptime, affinity and bounded local performance CSV logging; cached RAM sampling.
- Session-only Guardian for verified abnormal exits, 30-second countdown, maximum two recovery attempts; no force kill.
- Added Test-Performance.ps1 (synthetic policy and mask assertions, script parse checks, native read-only probe).
- Retains network and transfer modules unchanged. Windows runtime validation pending.

# 0.4.0 — Mod & World Management Beta

- Added bidirectional selected-prospect comparison and synchronization, with explicit destination account selection for reverse transfers.
- Added Steam client install auto-detection and manual browse, SHA-256 mod comparison, safe additive sync and opt-in exact mirror of top-level .pak files.
- Added verified mod-only ZIP export and manifest-based undo for world and mod transfers, with backups of current destination files before restoring.
- Added offline checks, reparse-point checks, staged copies, stale-plan checks and best-effort rollback on transfer failures.
- Added temporary fixture tests for world sync/restore, mod sync/mirror/restore/export, tampered backups, stale previews and injected rollback failure.
- Retained v0.3.0 networking, Playit, server management and existing profile storage. No new dependencies.
- Limitations: no save merge, mod merge or compatibility detection; file operations are synchronous; Windows runtime and game validation pending.

# 0.3.0 — Network Intelligence Beta

- Added opt-in public IPv4 lookup and manual WAN comparison with upstream NAT hints.
- Added local adapter, gateway, firewall category and UDP socket-owner diagnostics.
- Added Steam A2S_INFO discovery probe with challenge handling and timeout.
- Added optional Playit setup links, local process detection, executable launch, saved public endpoint, invitation copying and tunnel query test.
- Corrected Steam Favorites instructions to use the query port, not the game port.
- Network scans run in a separate PowerShell process. No server, firewall or router changes during scanning.
- Kept original install/update, world import, verified backups, password controls and performance monitoring.
- Added Windows parser and pure network function smoke tests. Actual Windows GUI, UDP query, agent launch and multiplayer tests remain pending.

No personal server addresses or keys included. Mod and world management improvements remain planned for v0.4.0.
