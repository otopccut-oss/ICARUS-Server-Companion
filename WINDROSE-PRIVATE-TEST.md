> Current v0.9.5.0 candidate: this is a historical adapter-specific test guide. Run all 29 Windows suites. Direct Nexus API integration is omitted. Follow MAINTAINER-RELEASE.md for the publication gate.

# Windrose integration and library artwork — v0.9.3.8 private test

This hotfix addresses the backup preflight path-format error reported on v0.9.3.5. Fresh installs with no native data go directly to SteamCMD; existing data still requires verified backups. This is an experimental Windows integration. DediDeck's source/ZIP structure, XAML and JSON were checked in the Linux build environment. Windows PowerShell, WPF, actual SteamCMD, native server process and multiplayer tests must be performed on a Windows PC; none were run in the build environment. Do not test with an irreplaceable world. Keep independent backups and the earlier DediDeck installation.

## Install and test

1. Safely stop any running dedicated server, close game clients and SteamCMD, and exit the previous DediDeck window/tray. Extract to a new folder.
2. Run Run-Beta-Tests.bat (26 fixture suites). Investigate any failure before starting real game servers.
3. Start-Companion.bat → Dashboard → Choose game → Windrose → Continue. Both Valheim and Windrose are private-test integrations. Check artwork, search, both themes and tooltip accessibility.
4. Enter optional draft server settings (kept in this window, not yet applied). Click Install / Update and monitor the install log. It uses the official SteamCMD dedicated-server app 4129620 with anonymous login on Windows. Internet is required; binaries are not bundled. The publisher's guide recommends 35 GB SSD storage for the server. Game client and server versions should match.
5. Click Start server. First launch uses the downloaded official StartServerForeground.bat; the game can create an unprotected server and a disposable world. The foreground console opens separately. Wait for the game's invite code and examine logs. DediDeck will not fabricate a startup percentage or assert remote connectivity.
6. Click Stop safely… and ask players to leave. **Manually close the actual Windrose foreground console window** per the publisher's guide; DediDeck does not force-kill the server or send an unverified shutdown command. Wait for both process and launcher to exit. A best-effort verified offline backup follows if a dedicated process was observed. This does not certify database consistency.
7. Once stopped, use the native Settings section. Set a name and private join password, 1–10 players, blank/automatic or supported region (EU/SEA/CIS). Invite mode uses the game's normal connection service. Direct mode is optional; if selected, the port must be free for both TCP and UDP. DediDeck will not reconfigure your router or firewall. Save settings. The original JSON is preserved before modification.
8. Start again using saved settings. Copy invite code, then join in Windrose with Play → Connect to Server. Share code and password only with intended players; never post your private code/password in screenshots or logs. In direct mode, configure appropriate network access yourself and test from another client.
9. Create progress in the disposable world, leave the client game, stop the server with the console method. Confirm the offline backup has a completed _manifest.json and that world progress persists after restart. Use Back up offline and Verify / Repair as separate tests.
10. If several offline worlds exist, choose one with matching metadata. DediDeck only reads recognized WorldDescription records and writes the selected WorldIslandId in native server JSON; it does not modify database records or world settings. World IDs in multiple game-version folders cannot be newly selected in this preview. The current ID is retained unless explicitly changed.
11. Return to ICARUS, verify its original settings and files, then exercise Valheim separately. Entering Windrose while another server is active is refused; its own running session blocks return until exit. No mixed-game simultaneous management yet.

## What is deliberately not automated

Windrose changes save formats across versions, including RocksDB, RocksDB_v2 runtime data and RocksDB_v2_Backups. DediDeck copies the whole offline R5/Saved tree and native server description for protection, but does not migrate, overwrite, restore, delete, import/export or edit world database files. World imports and world settings updates must wait for native-format tests and specific migration handling. Never edit run-time databases. There is no backup rotation yet; watch disk space. Config recovery copies and complete backups can contain native plaintext passwords and invite codes. Keep them private. The publisher documents the manual foreground console stop method but does not document an equivalent programmatic graceful save request here. DediDeck does not claim the manual console exit guarantees world consistency.

The in-app log displays only newly created session log files and installer output where available. If the game reuses logs or changes the invite-code log format, the console remains authoritative. The green "INVITE REPORTED" label indicates a matching fresh log message, not confirmed multiplayer reachability. Unknown occupancy always requires asking players to leave. No Valheim or ICARUS-specific port or mod logic is applied to Windrose. Native mod handling, maintenance/uninstall, backup restoration and automation remain future work for the new adapters.

Fixed Windrose root: %LOCALAPPDATA%\DediDeck\Games\windrose. Server, SteamCMD, backup and installer-log directories are isolated. Saves remain in Server\R5\Saved according to the game. Configuration is normally Server\R5\ServerDescription.json; a single root-config file can be accepted instead. If both exist, editing/start is refused. First launch is the only way this preview creates native game configuration; DediDeck preserves existing IDs and unknown fields.

## Game artwork

Choose game → select a game → Official media kit opens its publisher's official resources. Obtain permission to use the artwork in an independent app; downloading a press kit does not grant blanket redistribution rights. Choose artwork accepts a local PNG or JPEG (up to 8 MiB, bounded dimensions), generates a normalized thumbnail and stores it only in %LOCALAPPDATA%\DediDeck\Artwork. It does not publish or upload the artwork. Reset artwork removes that game's local thumbnail and returns to the original art bundled with DediDeck. The private ZIP contains only the existing original game-themed artwork, not official publisher images. Test both themes, no-result search, and reset, and keep third-party art out of public commits until its license/permission is verified.

## References

- Official Windrose dedicated server guide: https://playwindrose.com/dedicated-server-guide (SteamCMD app ID, foreground launch/close, JSON structure, save migration and connection modes; check the version of the guide bundled with installed server files).
- Windrose media kit: https://playwindrose.com/ (Resources).
- RocketWerkz game media kits: https://www.rocketwerkz.com/contact/
- Valheim press & creator materials: https://valheim.com/press/

## Publication

Do not upload this private ZIP to GitHub releases or rename it as a public updater package. Existing Nexus registration/authorization and Windows regression test gates remain. See MAINTAINER-RELEASE.md for the exact public release asset naming, tag and digest procedure after a separate public build.

For the new multi-server workspace test, follow FLEET-PRIVATE-TEST.md. Other healthy game servers can stay running; only the target game must be stopped for its offline operations. For the initial regression suites, close all servers and SteamCMD.
