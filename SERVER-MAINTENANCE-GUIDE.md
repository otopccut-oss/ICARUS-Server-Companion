# Server Maintenance — private Windows test

Open **Advanced Mode > Install > Server maintenance - uninstall / reinstall**. Existing Install / Update and Verify / Repair buttons remain unchanged. There is no second set of server settings. The dialog uses the currently applied ICARUS paths.

- Uninstall server files: remove recognized dedicated-server install components. Keep settings, worlds, mods and backups unless their checkboxes are selected.
- Uninstall and reinstall: remove the reviewed components, then reuse the existing SteamCMD Verify / Repair worker. The server is not started automatically. The usual pre-install world backup still runs for preserved worlds.
- Complete server removal: select all four data categories and identified server logs. Client, nonmatching backups, unknown packages/files, shared SteamCMD and the app/profile are excluded. This is deliberately not a recursive folder wipe.

Preview produces a path/category list and estimated logical size. Large trees or backups may take time to scan. Review the list, type the exact phrase, and confirm the warning. The plan is rebuilt and compared using the path, size and modification-time metadata; backup manifests and their hashes are checked. Linked or overlapping unsafe paths are refused. Targets are first moved to temporary sibling names. If a move fails, the operation attempts to restore them; if permanent removal is interrupted, remaining recovery paths are reported. No automatic reinstall occurs after failed deletion. Do not treat staging as a backup.

## Safe test order

1. Keep the previous DediDeck folder and an independent, verified copy of important world files, settings and mods. Do not use your active server for destructive testing.
2. Close ICARUS, dedicated server and SteamCMD. Run Run-Beta-Tests.bat (26 suites). Test-ServerMaintenance.ps1 creates disposable synthetic files and never targets real server data.
3. In a disposable server installation, use preview only first; check displayed paths, counts, sizes, and exclusions. Change options and verify a new preview is required.
4. In the disposable installation, test default uninstall. Your fixture worlds, configuration, enabled/disabled mods and backups should survive. Test reinstall and Confirm SteamCMD actually completes in the existing Install page.
5. On a separate throwaway instance, test the complete removal operation. Review that client/unknown files and backups are retained. Confirm only the identified files are gone. Test that running server/game/SteamCMD blocks preview or execution.
6. Restore your actual applied server profile paths before resuming regular gameplay.

This is an unverified Windows private build. New interface text is English; theme and contextual help follow the application. Not a public updater asset.
