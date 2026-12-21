# DediDeck v0.9.2.3 — Mod Centre Simplified

Public beta candidate; only publish after Windows testing. Direct Nexus automation is not included. Retain the previous working folder. Back up important worlds (both server and local) independently and close the normal game, dedicated server and SteamCMD before file changes.

## Import once

1. Open DediDeck > Mod Centre > Open Mod Centre.
2. Choose **Dedicated server**, **My game / single player**, or **Both game and dedicated server**. If using the normal game, auto detect or browse to the Steam game's installation root.
3. Browse to or drop a trusted ZIP or PAK file. Up to 20 files per batch, each up to 512 MiB, subject to the existing safe archive extraction limits. RAR/7z require manual extraction; IoStore and nested game mod libraries aren't supported.
4. Review the complete file changes in the confirmation dialog. Identical files are kept. New files are added; differing versions are replaced only after confirmation and backup. If a server file is disabled, an explicit import updates it in the disabled folder without enabling it. A same-name conflict in both server folders is refused.
5. For Nexus Mods or another legitimate source, download in your browser and use the local ZIP/PAK import above. No API key is needed.

## Enable and disable

- Checked means enabled; unchecked means disabled. The row indicates actual state on disk.
- Save enable/disable changes reviews and applies the requested moves with verified backups. A disabled file remains in the disabled library. Remove selected is an explicit separate action with backup.
- Drafts can be made while the server runs and remain in this DediDeck process while you close the dialog and safely stop the server. Nothing is applied automatically. Stale draft rows are discarded on refresh. Manual server start refuses outstanding drafts until saved or discarded. Automatic recovery starts with saved files. Drafts disappear on app exit.
- The Next server startup panel shows the currently applied active PAKs. The launch log also lists configured files. Neither proves that ICARUS has loaded them or that the versions are compatible.

## Copy between installations

- **Copy game mods to server**: add or review replacement of client PAKs; all server-only active mods are retained, and disabled server names are skipped.
- **Copy server mods to my game**: copy active server PAKs to the normal game; game-only PAKs are retained.
- There is no exact mirror checkbox in routine copies. No destination-only file is removed. The separate mod profile tool still has its explicitly reviewed opt-in exact-match operation.
- Transfers change only mod packages, not world saves. Use the Worlds page to compare/copy whole prospects in either direction. These existing world-transfer actions are unchanged apart from clearer button labels and a shortcut.
- Restore server mods, Restore disabled mods and Restore game mods are on the main Mod Centre page. Use a matching transfer.json backup; a fresh backup precedes restoration.
- A server+game import is verified per destination, not an atomic operation across both installations. If a later destination fails, DediDeck reports completed backup paths; inspect/restore before retrying.

## Test after your session

1. Extract to a new folder, close all game/server/SteamCMD processes and run Run-Beta-Tests.bat (29 suites in v0.9.5.0).
2. Open Mod Centre in both themes and resize; drag/drop or browse a trusted small PAK, then compare the next-startup list. Try both destinations with trusted packages on a disposable test installation first.
3. Untick then save a mod, verify it is in the disabled library and no longer in the active folder. Tick and save to restore it. Check drafts when closing/reopening and manual start refusal with pending draft.
4. Import a server-only mod and copy game→server; the server-only mod must stay. Copy server→game; client-only PAKs must stay. Confirm disabled server files do not become enabled from game copies.
5. Update a same-name package and verify the prior copy can be restored. Try a corrupt archive, a stale source and a duplicate source filename. A running game/server must block applying changes.
6. Verify world transfer navigation, browser mod link and shared mod profiles. Test gameplay with mods after verifying backups.

Archive verification checks bytes only; not malware, author permission, game compatibility, dependencies or engine loading. ZIP extraction and hashing can temporarily make the interface unresponsive. See the Windows release acceptance checklist.
