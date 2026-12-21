> Current v0.9.5.0 candidate: this is a historical adapter-specific test guide. Run all 29 Windows suites. Direct Nexus API integration is omitted. Follow MAINTAINER-RELEASE.md for the publication gate.

# DediDeck v0.9.3.9 — Minecraft Java Edition private test

## First setup (no command line needed)

1. Stop old managed servers, close DediDeck including its tray process and keep v0.9.3.8 as rollback. Extract this ZIP to a fresh folder. Back up valuable saves and run Run-Beta-Tests.bat (28 suites).
2. Start DediDeck from Start-Companion.bat. On the dashboard, Choose game > Minecraft Java Edition > Continue. Opening the workspace creates no game folders.
3. Read the official EULA and privacy policy using the buttons. Tick the EULA only if you personally agree. Click Install / update to latest release. It retrieves stable Mojang version metadata, verifies the version metadata SHA-1, downloads and verifies the server JAR's official SHA-1 and byte count and commits the installed-version record. It does not use SteamCMD.
4. The installed version shows its required Java major. Click Detect / test Java. If compatible 64-bit Java is missing, use Get compatible Java (OpenJDK), install the required major, and retry detection. Browse for the actual java.exe if detection misses it. Java is not bundled or silently installed. Leave the path empty to search installed runtimes.
5. Enter a server name, choose a new world (e.g. DediDeckTest), use 2 GiB heap initially, 8 players, survival and normal difficulty. Keep TCP 25565 unless another service uses it. Save settings. Start server. First launch may take a few minutes to unpack libraries/generate terrain. Watch the native console for Done.
6. Open the matching Minecraft **Java Edition** client version, Multiplayer > Direct Connection. Copy same-PC address and paste it (127.0.0.1:25565 by default). Confirm actual join; reported readiness is not a remote connectivity test.
7. For LAN, use Copy LAN address from a machine with a single suitable active adapter; other devices must use the host LAN address. Java Edition normally uses TCP, not UDP. Internet play requires TCP forwarding or a suitable TCP tunnel. DediDeck does not change router or firewall settings, does not create a Playit tunnel, and does not guarantee remote connectivity. Keep authentication enabled and restrict access to trusted players. No shared password, plugins, whitelist editing or RCON console is included.
8. Place/break a few blocks, leave the game, then Safe stop. Confirm native stop and wait for Java process exit, then the offline backup. Inspect the backup manifest and check progress after restarting.

## Additional experiments (disposable worlds only)

- Change to a new world and then back. Choose Copy a local world, select a closed Java world folder containing level.dat, and import into a unique named destination. The source is not moved; existing destination names are refused. Close the local Minecraft client first.
- Change the base TCP port to an already bound port and confirm DediDeck refuses to start. Restore 25565.
- Repair installed version and verify the active release remains the same. Do not deliberately downgrade a real world. Update may upgrade saves permanently; verified pre-update data backups are retained, and old JARs are kept. Restoring or downgrading is manual and requires matching world/version.
- Try selecting an incompatible Java executable; the launch must be refused before changing native settings or starting Java.
- Keep Valheim and Windrose healthy while Minecraft runs. Back to dashboard does not stop Minecraft; reselecting Minecraft brings back its existing window. Stop only Minecraft and check other games are still online. Verify both themes and guard against closing the application while Minecraft is active.
- Install/update, import and offline backup jobs are serialized with other DediDeck protected operations. Do not start or modify the same server manually while DediDeck operates on it. External Java processes referencing the fixed root and world session locks are checked, but an unmanaged process using relative paths is not automatically adopted or guaranteed to be detected.

## Storage and limitations

%LOCALAPPDATA%\DediDeck\Games\minecraft-java contains Server (verified versioned JARs and installed.json), ServerData (worlds, properties, EULA, access lists and native runtime output), Backups, Logs and profile.json. Verified offline world backups include native settings and worlds, excluding regeneratable libraries/version caches and logs; incomplete backups/imports remain marked .partial. No automatic deletion, restore, mods/plugins, arbitrary console commands, multiple instances per game or auto-Java-install in this preview. The manager captures console output to disk and keeps a bounded display. Safe stop uses stdin for the exact Java process and does not kill it. A stopped process remains unverified if it crashes or logging is interrupted.

## Release gate

Private tester build only. Real Windows 5.1/WPF and live Java testing required. Next: Minecraft Bedrock v0.9.4.0, then separately prepare the public release with both editions tested, updater asset and digest validated and Nexus authorization or omission of the unapproved integration. Never rename or upload this private ZIP as a public release.
