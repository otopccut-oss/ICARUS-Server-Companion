# v0.9.0.16 additional checks

- With a previously saved non-default scale, launch Companion and confirm it uses the normal layout, retaining language and high contrast. Maximize, restore, manually resize and maximize again; check that the shell fills the window in both themes.

- Run all 14 suites with Companion, ICARUS and server closed. Test in a disposable server world first.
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
