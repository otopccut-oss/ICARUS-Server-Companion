> Current v0.9.5.0 candidate: this is a historical adapter-specific test guide. Run all 29 Windows suites. Direct Nexus API integration is omitted. Follow MAINTAINER-RELEASE.md for the publication gate.

# v0.9.3.8 connectivity retest

- Open the editable world dropdown in dark and light themes; select an existing world and type a new disposable name. Verify keyboard navigation, popup contrast and disabled controls while running.
- Steam-only: when the game reports ready, Copy local connection must copy loopback plus the saved port. Copy LAN connection must copy local IPv4 candidates only. Neither proves remote reachability.
- Crossplay: stop safely, enable Crossplay, save and restart. Confirm the current native six-digit code is detected from the fresh session log; Copy invite code copies just that code. No passwords copied. Crossplay does not use loopback/LAN; invite-code joins must be tested on a second network. Stop/restart must clear stale codes; in-app preview masks recognized codes. If detection fails, provide only the format of the native session message with the actual code/IP redacted.
- Verify the first-time SteamCMD initialization or one-time retry does not report success without the exact app's success message, zero exit code and required executable.
- Installation, startup, local join, backup and shutdown were reported working on v0.9.3.6. Recheck the newly changed behavior on Windows before publication.

# Valheim First Integration — v0.9.3.3 private test

This is the first experimental Windows adapter, not a public release. No live Windows, SteamCMD download, Valheim server or multiplayer test was performed in the build environment. Do not use an irreplaceable world for the first test. Keep the previous DediDeck folder and independent backups.

## Start here
1. Safely stop ICARUS and any other dedicated server. Close game clients, SteamCMD, and the old DediDeck/tray process.
2. Extract to a new folder and run Run-Beta-Tests.bat (26 fixture suites in cumulative v0.9.3.4 (25 in v0.9.3.3)). Stop and report failures before working with real data.
3. Open Start-Companion.bat. In either mode, open Dashboard > Choose game > Valheim > Continue. Check the game art and title bar in both themes.
4. Select Install / Update. Internet is required; SteamCMD and the server are downloaded from Valve, not bundled. Wait for confirmed success before starting. Verify / repair is optional.
5. Choose a test name, world (e.g. DediDeckTest), password (5–64 letters, digits, underscores or hyphens), and base UDP port. Save settings. Default is an unlisted Steam-only server. Keep a copy of the password privately.
6. Start the server and watch the live log. Running/ready is shown only after the game reports "Game server connected"; it does not prove remote connectivity. Wait for readiness before joining. Try a local Steam game first, then a friend using the appropriate network address or crossplay join code. Default Steam backend ports are UDP 2456 and 2457 (base port and base+1); crossplay uses relay infrastructure. No firewall/router rule or tunnel is changed automatically.
7. Create some progress in the disposable world and leave the game. Ask other players to leave too: this milestone cannot reliably detect their occupancy. Use Safe stop and wait for the process to exit. The helper sends Ctrl+C only to its verified isolated Valheim console; it refuses uncertain process identity/console ownership. If automatic stop cannot be confirmed, restore the minimized Valheim server console and press Ctrl+C there yourself; wait for saving and exit. Never kill the process just to make the indicator turn red.
8. Review the verified backup folder and restart. Confirm the world persists. Use Back up offline while stopped and inspect the _manifest.json. A successful signal is not a game-level confirmation of save consistency.
9. With game and server closed, test importing a disposable local world: choose its .fwl; its matching .db must sit beside it. The destination must not already exist. Verify the selection, join and stop; the source must be unchanged. No automatic overwrite or deletion.
10. Return to ICARUS and confirm its prior paths/settings, mods and worlds are intact. Repeat the earlier ICARUS regression checks on a disposable world.
11. Test that entering Valheim while ICARUS is running is refused and that returning from a running managed Valheim session is blocked. External servers are not adopted. In v0.9.3.3 Windrose remains unavailable; in the cumulative v0.9.3.4 build, it is a separate private-test workspace.

## Data and safety
Everything for the Valheim adapter lives below %LOCALAPPDATA%\DediDeck\Games\valheim, separately from ICARUS. Fixed subdirectories hold the server binaries, SteamCMD, game saves, logs and backups. The profile stores the password encrypted for this Windows user (DPAPI); it is still visible to local process inspection while used in the server command line. Keep logs and join credentials private. The game log itself may contain identifying information. No remote exposure is configured automatically.

Backups copy and verify offline world data and permission lists with SHA-256 manifests; a partial directory is not a completed backup. There is no Valheim backup rotation or restore UI yet, so watch available disk space and keep independent backups. Do not copy a backup over live or existing worlds; for manual recovery, preserve an independent copy, stop both game and server, review manifest and restore to a separate disposable environment first. This version does not implement Valheim mod management, uninstall, scheduled automation, simultaneous managed servers, external-server adoption, or Linux support. Returning to ICARUS does not migrate data.

## References
- Iron Gate official dedicated server guide: https://valheim.com/support/a-guide-to-dedicated-servers/
- Steam app metadata for Valheim Dedicated Server (896660): https://steamdb.info/app/896660/
- Microsoft console control events: https://learn.microsoft.com/windows/console/generateconsolectrlevent

## Publication
Do not upload this ZIP as a public release or update asset. Existing Nexus registration and separately verified public release requirements remain in MAINTAINER-RELEASE.md.

For the new multi-server workspace test, follow FLEET-PRIVATE-TEST.md. Other healthy game servers can stay running; only the target game must be stopped for its offline operations. For the initial regression suites, close all servers and SteamCMD.
