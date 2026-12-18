# v0.9.1.1 quick changes

After selecting **Start server** or **Start my server**, DediDeck monitors the dedicated server in the main app. The gauge counts observed milestones (not estimated download or loading percentages). The original console remains available. If Steam discovery is not verified, open **Live log**; hiding the panel does not stop the server. Once local discovery responds, try joining via your usual address. This does not prove remote access.

If the game reports a version mismatch, ask everyone to leave, return the world to lobby and safely stop the server. In **Easy Mode -> Update my server**, or **Advanced Mode -> Administration**, check Steam builds; the same page has **Update server offline**. You can update even if the public build metadata is unavailable. Confirm the backup and official SteamCMD update, inspect the result, and restart. Client and server Steam build IDs differ by app and cannot establish game protocol or mod compatibility. Update the client through Steam if needed.

Use **Join r/DediDeck** to open the community in your browser, or use GitHub Issues for reproducible bugs. No browser opens automatically.

> Beginner First: Choose **Can my PC handle it?** in Easy Mode. Compare server-only and playing-and-hosting ratings, choose your intended use and optionally stage a suggested player limit for a new server. Use **Set up my server** for the guide. No existing settings or power plans are changed by the recommendation.

> v0.9.0.24: Open **Something is not working** in Easy Mode to see local health advice and links to connection help, backups and logs. Start using `Start-Companion.bat`. Advice never repairs or deletes files automatically.

> v0.9.0.21: New users can choose Easy or Advanced Mode after selecting a language. Existing users can use the sidebar **Switch to Easy Mode** button. Easy Mode has a seven-step setup guide and everyday-task shortcuts. Use Back/Next to read the guide; use the separate action buttons to perform tasks. Return from any task via Dashboard. The guide does not automatically change firewall, router, power settings, backup retention or existing server settings. New server installation and new settings require explicit confirmation. The classic fallback remains Advanced only.

> v0.9.0.17: Choose a language before the optional tutorial. English is complete; Afrikaans, German, Spanish and French are partial navigation previews. Change choices in Settings → Appearance and language settings. Custom interface scaling is temporarily deferred; high contrast remains available. Stop Server checks the current local player count and warns if players are connected or occupancy is unknown. Always confirm safe lobby and save state before stopping.

# DediDeck Server Companion — optional beginner guide

This is the offline copy of the in-app tutorial. Nothing here performs actions automatically.

## Welcome to Companion

A dedicated server is a separate program that hosts your ICARUS world. You can play on the same PC or invite friends. It may improve your game performance, but results depend on your hardware.

This optional guide explains the steps. Nothing is installed, started, copied or changed by reading it. Use Next or Back, or Open this section to explore the real controls. You can skip and reopen the tutorial at any time.

## Check your PC before hosting

Open Performance or the Dashboard Hardware Readiness shortcut. Choose whether you will host and play on this PC or run only the server. For combined use, four or fewer physical cores or less than 16 GiB RAM are high-risk; five to seven cores or 16 to under 32 GiB RAM warrant caution. Eight capable cores and 32 GiB RAM are a provisional starting point, not a guarantee. Server-only guidance is less restrictive: fewer than four cores or under 8 GiB is high-risk; four to five cores or 8 to under 16 GiB warrants caution. Test actual world and player load. Unknown readings are labelled unknown. Old or slower CPUs, GPU/VRAM, graphics settings, mods and world size matter. If CPU-bound, try an FPS cap; if GPU-bound, lower graphics settings or try upscaling. An SSD is recommended. No settings are changed and no hardware can prevent launching through this advisory. Official game requirements: https://store.steampowered.com/app/1149460/.

## 1. Prepare your server

The server binaries are the game server program; server data contains worlds and settings; SteamCMD downloads and updates the official server. Keep these folders separate from your normal game saves.

If you already have a server, point Companion at its existing folders and Apply paths. For a new server, accept or choose the folders, Apply paths, then Install / Update. Keep the server stopped during updates. Verify / Repair checks official files; it does not fix every mod issue.

## 2. Bring your world across

A prospect is an ICARUS world save. Close the normal game and the dedicated server before copying. Choose your local world and use Import selected (safe) if it is new to the server.

If a save already exists, Compare local > server before Sync local > server. Sync replaces the entire destination world; it never merges progress. Backups / Help can undo a transfer. Select the server world for the next start, then save Settings. For a fresh world, leave the prospect blank and launch from the in-game server lobby as admin.

## 3. Name and protect your session

Give the server a recognizable name. The join password is for friends; the admin password is for managing the server. Generate distinct passwords and never share the admin password or the server INI file.

Choose the player limit, the prospect to load if applicable, and whether to keep the world loaded when empty. Click Save settings while the server is stopped. Port changes in Network are also saved through Settings.

## 4. Understand local and internet access

Local access means connecting on the same PC or home network. In Steam > View > Game Servers > Favorites, use 127.0.0.1 with the query port on the hosting PC, or the host LAN IPv4 from another PC on your network.

Default UDP ports: 17777 (game) and 27015 (discovery). For direct internet access, your router must forward the relevant UDP ports to the host and the firewall must allow them. Do not disable your firewall or use DMZ. The Firewall setup button requests admin approval for Private-network rules only.

## 5. Troubleshoot connections

Run diagnostics after starting the server to check local sockets, network information and Steam discovery. Public IP lookup is optional and contacts ipify.org. The router WAN IPv4 field lets you compare your router with the public IP.

A successful local query does not prove internet access. A failed external query could have several causes. Ask a friend on a different network to test. Reports may contain IP addresses and local paths; review before sharing.

## 6. Optional: connect through Playit

If direct port forwarding is unavailable, Playit is an optional third-party service. Download and link its agent, then follow the official ICARUS guide to create a UDP discovery tunnel to the server query port (normally 27015).

Keep the agent and dedicated server running. Save the Playit public host:port and test discovery, then copy the invitation address. Friends add that address to Steam Favorites and join in ICARUS. A tunnel discovery ping is not necessarily the gameplay ping. External joining still needs a real test.

## 7. Optional: use your existing mods

If you use mods, Auto detect or Browse to the normal ICARUS game folder. Close both the game and server, and compare the installed .pak files.

Sync to server copies differences with backup safeguards. Exact mirror also removes server-only .pak files; leave it off unless you intend that. Share matching mods with friends only if redistribution is permitted. Mod compatibility is not guaranteed after updates. If unmodded, skip this step.

## 8. Optional: tune performance

Start with Default CPU scheduling. The live readings show server CPU and RAM, not your game FPS. On supported Intel hybrid processors, Balanced permits E-cores and some P-cores; Gaming Priority permits E-cores only. Older Intel, conventional AMD and unknown or unvalidated hardware show Default with the optimization controls greyed out. No change to Windows scheduling is required.

Changing affinity is optional and may reduce server performance. Compare under real play and restore original affinity if necessary. Guardian is opt-in, monitors verified launches and allows at most two recovery attempts. It cannot detect or fix every kind of crash or hang.

## 9. Start, join and stop safely

Start server launches the installed server using saved settings and makes an offline backup when worlds exist. Wait for the world to load; a running process alone does not prove readiness. Join through Steam Favorites or the ICARUS server list.

To stop, log in as admin in-game using /AdminLogin, use /ReturnToLobbyWhenEmpty, have everyone leave and confirm the lobby. Then use Safe stop. It requests a normal window close, not a guaranteed graceful shutdown. Closing Companion leaves the server running.

## 10. Protect your progress

Create verified backup while the server is stopped. Companion verifies world file hashes; keep another copy on a different drive. World backups do not include passwords or all game files.

Restore a world or undo a world transfer only after closing the relevant game/server and checking the correct destination. Restoring replaces progress. Live log and Events can help diagnose errors. This tutorial is always available from the header. You are ready to explore!

## Optional automation (v0.7.0)

Open Automation to enable local player monitoring. Reported names and counts can be missing or stale. To schedule an offline backup, choose an interval, copy and storage limits, enable the switch and click Apply schedule. The app must stay open; it waits until the server is stopped. Reaching a limit pauses copies by default. Opt in to Rotate oldest verified automatic backups and set a minimum of at least two; approve the warning and apply the schedule. A new copy must be verified first, so allow extra space. Manual, incomplete and invalid backups remain protected. A restart reminder only records a notification; use the normal safe-stop procedure. These options are off by default at every launch.

## Advanced administration (optional)

Stop the server before checking Steam builds or updating. A public build difference is not proof of a broken server. Use the normal offline update action after reviewing the result.

Read saved policy before editing timers or launch permissions. Apply offline only after checking the values. Private configuration backups contain passwords. Exported policy profiles do not. Health warnings are advisory only.

## Community and feedback

Use Community to prepare and edit a local bug report or feature suggestion. Nothing is uploaded automatically. Review before copying. Use [GitHub Issues](https://github.com/otopccut-oss/ICARUS-Server-Companion/issues) for reproducible bugs or suggestions and [Discussions](https://github.com/otopccut-oss/ICARUS-Server-Companion/discussions) for questions. The Community buttons open these pages in your browser. Use Check for Companion update to look for a new version. Download and install only after reviewing the notes. Open the separate version folder, close Companion including the tray, and run Start-Companion.bat there. To roll back, launch the old folder. The optional yellow **Buy me a coffee** button beside the theme toggle, or **Support development (optional)** button in Community, opens the [public Ko-fi page](https://ko-fi.com/otopccut) in your browser. No payment or login details are handled by Companion.

## Session intelligence

Open Automation to see current server process uptime. To see current reported player connection durations, enable both duration display and player monitoring. A server can omit this data; unavailable is normal and no history is saved. Optionally enable the game-exit reminder if you host and play on the same PC. Keep Companion open; the reminder never shuts down the server. Windows notifications may be suppressed by system settings.

## Quality-of-life tools (v0.9.0.11 candidate)

Backups / Help keeps manual verified backups and restore. Use **Open automated backup settings** to jump to Automation for schedules and rotation.

In Performance, Windows power management lists installed plans. Manual selection requires confirmation. Optional automatic maximum performance prefers installed standard Ultimate/High performance, changes the whole PC, and restores the prior plan when the server stops or Companion exits. If a different plan is chosen outside Companion, that choice is protected. No voltage or clock changes, no new plans. Recovery after abrupt exit is attempted on the next launch.

The larger server status light is red when stopped, yellow while starting/stopping or unverified, and green only after verified local discovery. Green is not proof of external access or successful gameplay.

In Network, use LAN address stability to see IPv4, MAC, DHCP and gateway. Keep Windows automatic and reserve an unused IP for your network adapter in your router. If an address changes, check forwarding and Playit targets and then accept the current addresses as the new local baseline. Companion never modifies the router. Do not post raw MAC or IP details.

Scrollbars follow your theme; the arrow beside the status indicator returns to the top. The Live log warning/error rail marks recognized severity lines in the current preview; select a marker to jump to its line.


## DediDeck Mod Centre (v0.9.1.0 candidate)

ICARUS remains the only supported game. For vanilla gameplay, skip the optional mods step. If using mods, close the game, server and SteamCMD first. Open Mod Centre (Mods in classic fallback), then Refresh installed mods. Import a trusted .pak to add it to the server, or select a mod and Enable, Disable or Remove (backup first). Confirm each change. Disabled files remain in the dedicated server data folder, under CompanionDisabledMods, outside Paks. If a change is interrupted, Refresh; matching copies may exist in both folders and conflicting files are never overwritten. Use Restore previous mods for the active folder or Restore disabled backup for disabled storage; select the matching transfer.json from a recovery folder. Mod changes can make worlds incompatible, so keep separate backups and test on a disposable world. No online downloads or compatibility checks yet.
