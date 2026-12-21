# v0.9.5.0 public release candidate — Windows acceptance

**Do not publish until tested.** All 29 offline Windows suites must pass. Direct Nexus API code is absent; browser links and trusted local import remain. Verify Java actual join, safe stop/backup and save persistence, Bedrock persistence/backup, prior-game regression and side-by-side update. Before announcing, update the test evidence in the README and release notes truthfully.

For the Minecraft regression, follow BEDROCK-PRIVATE-TEST.md for native Bedrock download, configuration, local/remote joins, world import, backups, safe stop and fleet isolation. Also follow MINECRAFT-PRIVATE-TEST.md for Java: official stable download, exact 64-bit runtime, explicit EULA, local connection, world import, verified backup, safe stop, and concurrent game isolation. Run all 29 Windows suites.

For the v0.9.3.8 regression tests, follow FLEET-PRIVATE-TEST.md and verify actual simultaneous sessions, separate storage, no duplicate windows, theme synchronization, port conflicts and safe exit. All 27 Windows suites must pass before using real saves.

For the v0.9.3.7 regression tests, retest fresh SteamCMD initialization and a bounded retry, all combo controls under both themes (including typing a new Valheim world), current-session Crossplay invite, Steam-only local/LAN controls and stale-code reset. For v0.9.3.6, test fresh Windrose download, existing-data backup preflight, editable drafts and native save after first launch. Retest Valheim backup handoff. For v0.9.3.5, retest Windrose workspace navigation and run the parser smoke checks; then complete WINDROSE-PRIVATE-TEST.md. For v0.9.3.4, complete WINDROSE-PRIVATE-TEST.md including artwork and prior-game regression checks. For v0.9.3.3, complete VALHEIM-PRIVATE-TEST.md plus the prior milestone checks. For v0.9.3.2, complete SIMPLE-MOD-CENTRE-GUIDE.md, MOD-PROFILES-GUIDE.md in addition to the existing regression checklist below. Do not publish the candidate before acceptance.

## Windrose private test (v0.9.3.4)

- Complete WINDROSE-PRIVATE-TEST.md on a disposable test world. Test the native first-launch files, save editor, join code, foreground console close and verified backup.
- Check game filtering, local artwork import/reset, no-match state, official kit links, dark/light themes, and original artwork fallback.
- Confirm transitions are serialized, healthy concurrent sessions remain online and no edits to ICARUS or Valheim data.
- All 29 suites and actual Windows runtime tests remain mandatory before public consideration.

## Valheim private test (v0.9.3.3)
- Follow VALHEIM-PRIVATE-TEST.md in a disposable test environment.
- Check ICARUS remains unchanged. In the original v0.9.3.3 test, Windrose was disabled; in v0.9.3.4 both experimental workspaces are selectable.
- Validate real install/update, readiness, join, world persistence, graceful stop and offline backups on Windows.

## Dashboard and native title-bar acceptance (v0.9.3.2)

- Open Dashboard in both modes: Current game and Choose game sit immediately above the server start/stop controls. The sidebar has only the mode switch above navigation. Other pages have no game selection control.
- Open Game Library, Server Maintenance (preview only), Mod Centre, browser link, mod profiles, appearance, tutorial and a harmless confirmation in dark and light theme. Verify title bars, text contrast, native close buttons, dragging and resizing where available. Native OS dialogs and older Windows caption styles may differ.
- Switch theme while the main window is maximized and restore its size; check native title bar and main interface continue to match. Check Windows system high contrast if applicable.
- Verify no start, stop or install is triggered by browsing games, switching mode or theme, or opening/closing dialogs.

## Visual library and maintenance acceptance (v0.9.3.1)

- Open the game selector in both themes; check all five artwork tiles and detail images, and search the 66 research candidates. Research and planned games cannot be activated.
- Run all 29 suites. Follow SERVER-MAINTENANCE-GUIDE.md in an isolated disposable server installation. Do not test permanent removal on a real world.
- Confirm normal Install / Update and Verify / Repair still work; maintenance has one entry and uses applied paths without duplicate configuration.
- Verify default preservation, offline refusal, exact confirmation, path preview, and protected/unclassified files. Exercise reinstall only on a test server.

## Multi-game foundation acceptance (v0.9.3.0)

- Open Game Library in Easy and Advanced Mode in both themes, at normal and minimum window sizes. Use mouse and keyboard to select each game; ICARUS is the only enabled game. Preview buttons must remain unavailable.
- Close the library or return to ICARUS from the same page. Existing custom paths, persisted profile, world files and mods should be unchanged. Browsing while a server runs should not change status or require stopping it.
- On a disposable instance, run the normal ICARUS start, status, safe stop and offline backup workflow; check Mod Centre and world transfers. Do not use production saves to deliberately exercise failure cases.
- Run all 29 suites (including Test-GameCatalog.ps1). Do not publish until Windows testing is complete. Unapproved Nexus API code is omitted.

## Contextual help acceptance (v0.9.2.4)
- Hover over the Easy / Advanced dashboard and the Mod Centre, Mod Profiles and appearance dialogs in both themes. Check readable wrapped text including disabled actions and checkboxes.
- Confirm a pending mod tick explains that it is a draft until saved. Hovering never changes files, starts jobs or exposes credentials.
- In v0.9.2.4 run all 22 suites, including Test-HelpCoverage.ps1. Keep v0.9.2.3 for rollback. Do not publish this private build.

# v0.9.1.1 Community & Startup Experience — release gate

- Extract to a fresh folder; leave the older version available for rollback. Fully close earlier Companion (including tray). Stop the server safely and close ICARUS/SteamCMD. Run all 18 suites using Run-Beta-Tests.bat. Do not publish if any suite fails.
- Check the new gold/turquoise emblem in header, taskbar and tray; both themes, Easy/Advanced, minimum and maximized window. Use the sidebar and Community Reddit links and verify the exact subreddit opens only when clicked. Donation and theme buttons remain intact.
- Use a disposable, backed-up test world. Start the server in Advanced and Easy modes. Observe the panel after preflight/backup and launch, live process and local query milestones. The console stays independent. Check that hiding the panel does not stop the server; start again and confirm it appears. Verify Live log navigation while the panel is present.
- On a disposable test instance, test no process after launch, missing/blocked query, process replacement, delayed response (>3 min), and actual local query success, with no real players relying on it. No elapsed-time-only completion. Header must stay yellow when readiness is unknown; only a verified local reply results in green. Safe stop remains available under the existing safety rules. Do not intentionally alter production server firewall or network settings to make fixtures fail.
- Check Administration -> Check Steam builds with working internet and with network temporarily unavailable on a disposable test setup; verify diagnostic wording, known installed build retention, jobs finish/cleanup, no server files changed. Use Update server offline and verify SteamCMD reports success for app 2089300. Exercise failed update on a disposable installation; an existing executable alone must not produce a success message. Confirm paths/world backups are preserved. Steam metadata is not proof of client/mod compatibility.
- After Windows validation, publish the candidate to main and release tag v0.9.1.1-beta, legacy ZIP filename. Test actual upgrade from v0.9.1.0 using the verified GitHub release asset. Retake screenshots of startup pending/ready and Community once verified.

# v0.9.1.0 DediDeck transition — additional release gate

- Keep a copy of v0.9.0.24. Extract to a new folder. Verify existing profile paths, appearance, mode, settings, backup paths and worlds remain unchanged; old and new Companion must not run simultaneously.
- Confirm DediDeck title, header, dialogs, tray, classic fallback and Mod Centre navigation in both themes and preview languages. Maximize/restore and resize to minimum. Check the donation link.
- On a disposable server with a backed-up test world, refresh empty inventory, import a trusted local .pak, refresh, disable, enable, remove and restore via the matching transfer manifest. Verify hashes, that originals in the chosen download folder are unchanged, and disabled copies are outside Paks. Test duplicate names, stale selections, unsupported files and cancellation. With server/game/SteamCMD running, file-changing actions must be refused. No template or sample mod is installed automatically.
- Try Easy Mode's optional mod step, open the page, skip with Next and verify no changes just from navigation. Existing sync and export should still work. Check Classic fallback scrolls to the older synchronization controls.
- Run all 17 suites via Run-Beta-Tests.bat with ICARUS, server and SteamCMD closed. Test the old updater with an appropriately staged official release; preserve the legacy asset filename, endpoint, SHA-256 checks and rollback. Do not publish on failures.
- Retake screenshots after Windows verification. The supplied website and GitHub overlay are candidates; existing screenshot assets are historical until replaced.

# v0.9.0.24 Intelligent Assistance — additional release gate

- Check the full mode-switch label at normal, maximized and minimum window sizes in both themes. Confirm mode changes do not modify server settings.
- Open Something is not working in Easy Mode; check the guidance and all three detail shortcuts. Check the same health panel in Advanced Mode. Missing setup, unavailable disk/log samples and absent backups must not show an all-clear. A stopped server is not itself an error. Local discovery is not remote access verification.
- Confirm low-space advice, backup manifest wording (not a fresh verification), optional schedule status, and no raw log data in the summary. Do not fill the live disk to test thresholds; use fixtures or a disposable test VM. No repair, deletion or networking changes should occur from reading advice.
- Extract to a fresh folder; only three BAT launchers should be present. Run all 16 suites with the server and game closed; confirm occupied-server Safe stop warning with a willing player and cancel.

# v0.9.0.21 Beginner First — additional release gate

- In Easy Mode, inspect both hardware ratings, core/thread count, RAM, and P/E information. Verify against known hardware; unsupported topology must remain unknown. Recheck hardware. Test low/unknown disk and memory.
- Select server-only or combined mode; cancel recommended setup then accept. No existing INI, affinity or Windows power plan should change. Check suggested player limit in a fresh setup. Test new name and limit, cancel save, then save on disposable server only. Existing settings must not be overwritten.
- Use each task shortcut, return to Dashboard, verify guided panels and Advanced Mode; resize and test both themes. All 15 suites and occupied-server Safe stop test remain required.

# v0.9.0.21 Easy Mode preview — release gate

- Run all 15 suites with the game, server and Companion closed. The previous shutdown warning hotfix still needs real occupied-server testing; test it in both modes and cancel.
- Use a disposable Windows profile or a test VM for genuine first launch (do not delete live settings). Confirm language choice, mode chooser, Easy dashboard and Advanced alternative. Confirm existing profiles default to Advanced and mode preference persists across restart. Switching modes must never install, start, stop, write server settings or back up a world.
- Walk through all seven steps and use Back/Next/Find next task. Check missing installation, missing INI, missing world, unavailable data and running server. Never imply external access from local readiness. Check the direct installation action, cancel each prompt and check no install occurred; then test on disposable folders. Confirm new-config shortcut is unavailable for existing INI; cancel, save fresh settings, test distinct passwords and original guards. Return from task pages via Dashboard, including backup shortcut navigation. Check start/stop disabled states and cancellation. Test both themes, high contrast, maximize/restore and tray. Check classic fallback remains intact.
- Keep the original server and separate backups. Linux migration is not available; no cross-platform testing is claimed.

# v0.9.0.17 shutdown warning checks

- With a willing player online, click Safe stop inside Companion with routine monitoring off. A warning must appear even if either or both Steam counts report zero. Cancel and verify the player and server remain connected. Repeat with monitoring on and in both themes. Test zero and unavailable counts; never assume they establish safety. Review the occupancy check in recent activity. External termination is outside this protection.

# v0.9.0.16 additional checks

- With a previously saved non-default scale, launch Companion and confirm it uses the normal layout, retaining language and high contrast. Maximize, restore, manually resize and maximize again; check that the shell fills the window in both themes.

- Run all 15 suites with Companion, ICARUS and server closed. Test in a disposable server world first.
- With a willing player online, press Stop Server: a fresh count or unavailable warning appears. Cancel and verify the server remains running. Repeat with no players and unavailable query; never assume zero means saved. Follow the in-game safe-stop procedure before confirming. No force kill.
- First launch with no appearance preference file: language dialog precedes tutorial. Cancel is safe. Save English; reopen and confirm no repeat prompt. Open Settings → Appearance and language settings to change preference. Verify persistence after restart.
- Check both themes, high contrast, resized windows, keyboard navigation and modal/tutorial readability. Confirm no interface-size selector, clipped or unreachable actions.
- Select Afrikaans, German, Spanish and French previews: navigation remains usable and internal actions map correctly. English fallback is expected on untranslated pages, help and technical messages. Switch back to English.
- Check all prior changes (rotation with disposable backups, updater, power plan restore, LAN warning, Ko-fi, game exit, uptime, scrollbars) before public release. Do not publish on failure.

# v0.9.0.11 Public Beta — release gate (not yet signed off)

Keep v0.9.0 as a fallback. Close Companion and make an independent backup of valuable worlds before testing. Use a disposable test world for transfers, restore, updates and recovery. Do not run another server launcher or SteamCMD during Companion maintenance. A fixture test is not a substitute for a real multiplayer test.

## Windows regression tests

- [ ] Extract a fresh copy, run `Run-Beta-Tests.bat`, record failures and Windows version. All suites should pass; native topology may be unavailable on unsupported systems.
- [ ] Test on Windows 10 and 11, standard user and elevated when requested; no unrequested elevation.
- [ ] Test first-run wizard, skip/reopen, disabled tooltips, dark/light themes, DPI 100/125/150%, resize, keyboard and tray behavior.
- [ ] Hardware readiness: verify physical/logical core count and installed memory; test combined/server-only switching, missing inventory, 4/6/8-core, 8/16/32 GiB cases, dashboard shortcut and first-run tutorial. Warning never blocks start; no affinity change. Check low memory/disk advice and unknown readings; validate real load separately.
- [ ] CPU: conventional Intel and AMD show disabled affinity controls and Default, with CPU/RAM monitoring, CSV and Guardian still usable. Test on real machines as available. Unknown and multi-group CPUs must fail closed.
- [ ] CPU: supported Intel hybrid shows physical/logical and P/E counts; Default selected, startup opt-in off. Compare actual server process affinity before/after each opt-in profile, verify original restored and game affinity untouched. Test player experience under load; no FPS guarantees.
- [ ] Install/update on a disposable installation; verify backup, offline guard, correct version labels and failure recovery. Test stale/unavailable Steam metadata.
- [ ] Settings: passwords masked, saved accurately, policy import preview-only, advanced settings preserved.
- [ ] World and mods: compare, sync both world directions, backup and rollback; test conflict/cancel and mismatched files. Verify exact mirror remains opt-in. Check that case-only duplicate Steam paths appear once and that truly distinct installations remain selectable.
- [ ] Network: LAN and Playit discovery, real remote player joins. Verify unknown status is not shown as online; no automatic router changes.
- [ ] Automation: off on startup, query failures shown as unknown, offline-only backup, default limits do not delete files, no automatic restart or update. Test conflicting actions and restart reminders.
- [ ] Guardian: test verified non-zero exit on disposable world; normal stop not restarted, retry cap honored.
- [ ] Community: review diagnostic summary, ensure no passwords, IPs, names, paths or raw logs are included. Nothing submitted automatically.

## New candidate tests

- [ ] On a disposable prospect, create two automatic backups, opt in to rotation, then create a third with a maximum of two. Confirm oldest verified automatic copy removed only after the third is verified; manual and incomplete copies survive. Test insufficient space, invalid limits, a corrupt manifest and server running. Confirm turning off rotation disarms future rotating backups.
- [ ] Check updates offline and online, no update available, newer prerelease detected, missing digest, download failure and wrong hash. The fixture suite does not contact GitHub. For a full live test, use a private/local fixture or an intentionally published newer compatible test asset; do not create a misleading public release just to test. Check new version folder, launch after closing old version, settings reused and previous folder retained. Check no automatic install or server restart.
- [ ] Confirm both the yellow header Buy me a coffee button (right of the theme toggle) and the Community support button open https://ko-fi.com/otopccut in the default browser only. Check both themes at normal and minimum window width and confirm the README badge opens the same profile. Test blank/invalid URL in a disposable copy (both buttons disabled). No credentials stored.

- [ ] Session Intelligence: verify elapsed process time against Task Manager; stop and restart a disposable server, check reset; wrong installation or ambiguous worker shows unavailable.
- [ ] Enable both player monitoring and duration display; verify reported durations where supported, unavailable names/durations and timeout handling; disable monitoring and confirm display clears. No player names or durations written to new history.
- [ ] Enable game-exit reminder, start game alongside server, minimize Companion or send it to tray, exit game, wait for two 5-second samples; verify a single Windows notification, server remains running and clicking opens Companion. Test disabled, server stopped, game relaunched and Companion closed. Windows may suppress notifications.

## Quality-of-life candidate tests

- [ ] Backups / Help: shortcut opens Automation and scrolls to Scheduled offline backups; no backup is created by navigation.
- [ ] Performance: compare installed plan names and active plan with `powercfg /list`; manual apply requires confirmation. Select Balanced first, opt in to maximum performance, start disposable server, stop normally; original plan returns. Repeat with disable and Companion exit while server still running. Confirm no server restart and no default plan changes.
- [ ] Power recovery: simulate abrupt Companion exit after the switch, then relaunch; previous plan restored if the applied plan is still active. Change plan externally while auto is on; Companion must not overwrite it. Missing standard High/Ultimate plan must leave auto unavailable; manual selection still works. Test restricted Windows accounts and laptops.
- [ ] Status: stopped red, starting yellow, verified local A2S discovery green, blocked/unsupported query yellow, pending shutdown yellow until exit, stopped red. After 40 seconds retry is available; no force kill. Check both themes and minimum window width.
- [ ] Scrollbars: both themes, wheel, thumb dragging, track clicks, keyboard, vertical/horizontal, long lists and logs; scroll-to-top. Verify warning/error rail jumps within a disposable log preview and never modifies the log.
- [ ] LAN: compare addresses, adapter MAC, gateway and DHCP mode with Windows. Disconnect/reconnect and test change detection against a prior local baseline (use safe disposable network/test adapter); no configuration changes. Confirm new adapters are not mistaken for old ones and warnings can be acknowledged. Test multiple gateways and no connection. Redact MAC/IP in screenshots.

## Before publishing v0.9.0.11 Beta

- [ ] Confirm repository URLs, review licensing and third-party notices, and verify README links. Verify optional Ko-fi URL only if supplied; no payment credentials in repo.
- [ ] Publish only source/release files; never include private configuration, profiles, logs, backups, saves, credentials, server binaries or third-party mod packs.
- [ ] Use real screenshots, clear known limitations, supported Windows versions and test coverage; mark release as Beta / pre-release.
- [ ] Configure Issues, optional Discussions, contribution guidelines, security contact and funding settings; verify current payout eligibility separately.
- [ ] Keep the app free and donation links optional; no paywalls, ads or subscription requirement. Check community posting rules before Reddit launch.

Release remains below 1.0 until community feedback and compatibility testing justify a stable release.
