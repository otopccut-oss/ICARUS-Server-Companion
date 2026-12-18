# DediDeck v0.9.1.1 candidate release instructions

1. Keep the existing repository name and GitHub Pages URL; the verified updater requires legacy release asset names.
2. Extract the portable ZIP into a new folder. Safely stop the server, close previous Companion including its tray icon, ICARUS and SteamCMD. Run Run-Beta-Tests.bat (18 suites) and the manual release gate in BETA-TEST-CHECKLIST.md.
3. After Windows verification, extract the source overlay and commit its contents to main in the repository root, preserving directory paths. Existing templates, funding metadata and prior release history remain unchanged. The website and screenshots are included; screenshots are real v0.9.1.0 captures until replaced with new ones.
4. Create the **v0.9.1.1-beta** tag targeting **main**. Title: **DediDeck v0.9.1.1 Public Beta - Community & Startup Experience**. Mark as prerelease, not draft after testing. Upload the exact portable asset **ICARUS_Server_Companion_v0.9.1.1_Public_Beta.zip**, and optionally SHA256.txt as a separate reference. Do not upload the source overlay as the application asset. Verify GitHub's asset SHA-256 matches SHA256.txt. A published nondraft release with a matching digest/name is required for in-app update discovery.
5. Test updater from v0.9.1.0. Close the old manager from its tray before starting the new folder; it remains available for rollback. Do not change repository name, profile folder, or asset filename. No automatic server stop/start, no forced update, no additional telemetry.
6. Development remains voluntary and best-effort. ICARUS/Windows is the only current game/platform support.

