# DediDeck v0.9.2.2 — Mod Profiles & Friends

Windows beta candidate. Direct Nexus API integration is omitted; test shared profiles with your own second PC first.

## Host

1. Back up important worlds independently. Close ICARUS, stop the dedicated server safely, and close SteamCMD. Keep the previous DediDeck folder.
2. Start DediDeck, open **Mod Centre > Share / match mod profiles**.
3. Click **Create and save server mod profile**. Save the JSON under a new filename. It includes active top-level PAK names, sizes, SHA-256 hashes and optional unambiguous Nexus mod/file references from existing receipts. It does not include the actual mods, server details, credentials, or paths.
4. Send the JSON to a trusted friend after the public candidate passes Windows testing. The copy-list button makes a human-readable checklist with known links. Review the list before sharing. Local-only mods may not have a Nexus reference.
5. On the same PC, the host's enabled PAK folder is automatically selected as an optional source. The normal ICARUS game location is detected or can be selected. This copies from server to client only, and does not alter the server.

## Client-only tool (does not configure a dedicated server)

1. Extract the full testing ZIP into a separate folder; close the main manager if open. Run **Start-Mod-Profile.bat**. No Nexus account is required for comparing a profile.
2. Open the host's JSON. If Steam's game is not automatically detected, open Steam > ICARUS > Properties > Installed Files > Browse and select that installation root.
3. Compare my game. Each row indicates a match, missing or different file, ready addition/replacement, or extra local PAK. A green exact match means only the top-level PAK names and hashes match; it does not establish compatibility with game versions, dependencies or other file types.
4. If a file is missing, select it and open the optional Nexus reference, or ask the host for its legitimate source. Download the exact version using the author's normal distribution method. Use **Add downloaded ZIP / PAK** (up to 512 MiB compressed/raw, existing safe extraction rules), or select a separate folder with already-extracted trusted PAKs. RAR, 7z and IoStore packages are not imported here. The local staging library checks actual file hashes against the profile; staging never alters the game. The tool will attempt to compare again when a profile and client path are present.
5. Once there are no unresolved required source files, review the comparison. Apply verified changes requires explicit confirmation. All affected files are backed up and verified. Extra PAKs are left alone by default; if an exact match is desired, enable **Remove extra client PAKs (with backup)**, compare again and review. An empty profile cannot be used to clear client PAKs.
6. Use Restore previous client mods to pick a completed client transfer backup. A later manual edit causes restore refusal; review the backup manually in that situation. The restore also creates a fresh backup.
7. Mods may be unsafe even if their hashes match. Only obtain trusted files and respect mod author permissions. This feature does not transmit game files, publish profiles, auto-download mods, start games, modify worlds, or remotely inspect players' computers.

## Windows acceptance

- Run all 21 offline suites (Run-Beta-Tests.bat); then verify dark/light main-window themes and standalone dialog resizing.
- Export a profile and inspect JSON, compare an already-matching game, then compare a deliberately different test installation with synthetic PAKs only. Stage a ZIP/PAK, confirm all required source fingerprints before apply, verify extra files kept by default, and test opt-in exact cleanup and backup restore.
- Try malformed JSON, wrong game, duplicate names, unsupported archives, wrong hashes, a server installation as the client, changes between preview and apply, a running game/server, and a later change before restore. Unsafe operations must be refused.
- Verify no server paths, files or settings changed from the client-only launch. Test on a second PC without the server installed. No API key should be requested.
- Verify actual gameplay with trusted compatible mods. File hashing and copying are synchronous in this beta; larger packages can temporarily make the dialog unresponsive. Do not start the game while applying.
- Client backup and staging folders are local under DediDeckModProfiles in LocalAppData. Existing server data, backups and Nexus download folders are unchanged.

See MAINTAINER-RELEASE.md for the public update gate.
