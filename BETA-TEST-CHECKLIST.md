# v0.9.0 Public Beta — release gate (not yet signed off)

Keep v0.8.6 as a fallback. Close Companion and make an independent backup of valuable worlds before testing. Use a disposable test world for transfers, restore, updates and recovery. Do not run another server launcher or SteamCMD during Companion maintenance. A fixture test is not a substitute for a real multiplayer test.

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
- [ ] Automation: off on startup, query failures shown as unknown, offline-only backup, limits do not delete files, no automatic restart or update. Test conflicting actions and restart reminders.
- [ ] Guardian: test verified non-zero exit on disposable world; normal stop not restarted, retry cap honored.
- [ ] Community: review diagnostic summary, ensure no passwords, IPs, names, paths or raw logs are included. Nothing submitted automatically.

## Before publishing v0.9.0 Beta

- [ ] Confirm repository URLs, review licensing and third-party notices, and verify README links. Donations deferred; not a release blocker.
- [ ] Publish only source/release files; never include private configuration, profiles, logs, backups, saves, credentials, server binaries or third-party mod packs.
- [ ] Use real screenshots, clear known limitations, supported Windows versions and test coverage; mark release as Beta / pre-release.
- [ ] Configure Issues, optional Discussions, contribution guidelines, security contact and funding settings; verify current payout eligibility separately.
- [ ] Keep the app free and donation links optional; no paywalls, ads or subscription requirement. Check community posting rules before Reddit launch.

Release remains below 1.0 until community feedback and compatibility testing justify a stable release.
