> Current v0.9.5.0 candidate: this is a historical adapter-specific test guide. Run all 29 Windows suites. Direct Nexus API integration is omitted. Follow MAINTAINER-RELEASE.md for the publication gate.

# DediDeck v0.9.3.8 — Multi-Server Foundation private test

This build is deliberately limited to one managed server per game (ICARUS, Valheim and Windrose). Minecraft Java and Bedrock are separate planned milestones. Do not publish this package.

## Set up

1. Keep the previous ZIP and back up real worlds. Stop all servers, exit the old Companion including its tray icon and close SteamCMD. Extract this version to a separate folder.
2. Run Run-Beta-Tests.bat. All 27 Windows suites must pass. Use disposable test worlds for mixed-game tests.
3. Start Start-Companion.bat. Confirm original ICARUS installation and data paths are unchanged.

## Mixed-game acceptance

- Start ICARUS, wait for its normal ready state and join it. Open Choose game and continue to Valheim. Install or start your test server; after startup, join it. Back to dashboard minimizes the Valheim window without stopping it.
- Reopen Valheim via Choose game: there should be exactly one Valheim window. Open Windrose and launch it with a separate test world. Wait for the official console and verify joining.
- Keep all three running and inspect the fleet status on both dashboards. Confirm each game remains reachable and its own log is displayed. Toggle Dark/Light themes, including while game windows are open.
- Stop only Valheim using its safe stop; verify the Valheim logs and backup output and that the other games stay connected. Repeat for Windrose using its official foreground console and for ICARUS via its existing safe stop.
- On a disposable stopped Valheim instance, set its UDP base port to the active ICARUS game/query port. Confirm start is refused. Restore the original Valheim port. Ports are not reassigned automatically.
- Test sequential installers/updates and offline backups, leaving a different game online. Another start/install/backup should wait while a workspace has a protected operation or startup transition. No world, mod, backup or process from another game should be modified.
- Try closing the main window while a managed Valheim or Windrose server is active. The close guard should refuse; back to dashboard remains available. Stop child servers normally before full exit.
- Close a stopped workspace and reopen it; confirm the saved settings and the independent window behavior. External processes are not automatically adopted. Classic fallback remains ICARUS-only.

Port checks are advisory snapshots with conservative reservations and can reject a shared port even where a particular protocol would technically permit it. Windrose invite-mode ports are dynamically assigned by its native networking. No router/firewall changes are made by the fleet feature. Individual game state indicators do not prove remote connectivity.

## Next milestones

Minecraft Java Edition v0.9.3.9; Minecraft Bedrock Edition v0.9.4.0; public beta only after real Windows and multiplayer tests for both editions and previous adapters, update-package tests, and Nexus registration/public-integration approval (or omit the unapproved integration in the public package). Keep the legacy public update asset naming and SHA256 verification. Resource Intelligence is next: server CPU versus whole-system CPU, RAM pressure and streaming/hosting advisory.


## v0.9.3.9 regression extension

Minecraft Java Edition is a fourth independent workspace. Follow MINECRAFT-PRIVATE-TEST.md. Run the updated 28-suite batch, and verify Minecraft TCP reservations, that the manager close guard covers Minecraft, and that its backup or download does not interrupt any other running game.

## v0.9.4.0 regression extension

Repeat fleet tests with Minecraft Bedrock independently of Java. Use disposable worlds, verify the native marker, ports and stop/backup, and confirm neither game changes the other game profile or world. See BEDROCK-PRIVATE-TEST.md.
