> Current v0.9.5.0 candidate: this is a historical adapter-specific test guide. Run all 29 Windows suites. Direct Nexus API integration is omitted. Follow MAINTAINER-RELEASE.md for the publication gate.

# DediDeck v0.9.4.0 — Minecraft Bedrock Edition
Private Windows x64 integration preview. Do not publish this ZIP.

## Start here
1. Keep the previous working v0.9.3.9 folder. Safely stop managed servers, exit DediDeck including its tray process, and extract this ZIP to a new folder. Back up valuable worlds separately.
2. With real servers and games closed, run Run-Beta-Tests.bat. All 29 offline fixture suites should pass. Then open Start-Companion.bat.
3. Dashboard > Choose game > Minecraft Bedrock Edition > Continue. It is distinct from Minecraft Java Edition. There is no Java runtime or SteamCMD requirement for Bedrock.
4. Review the official Minecraft EULA and privacy statement, then tick the acknowledgment yourself. Click Check latest version, then Install / update to latest release. If automatic discovery or download fails, use Official download, select the stable Windows x64 ZIP on Minecraft.net, and select Use downloaded ZIP. Do not use Preview, Linux, renamed files, third-party mirrors or unknown archives. Modern NetherNet generation only (26.60+). The official HTTPS source and file sizes are checked; DediDeck records local SHA-256 hashes of the archive and native binaries. No independent publisher-provided hash is available in the metadata used by this build.
5. Enter your server name, a new disposable world name, mode, difficulty, player count and view distance. Start with the defaults. Windows IPv4 port 19132 and IPv6 port 19133 are configurable. LAN visibility may also bind the default ports. For a private friend group, enable the Gamertag allowlist, enter one Xbox Gamertag per line, and save. Online authentication stays enabled. The preview sets default player permission to member.
6. Click Start server. The server console appears in the workspace. Wait for the native Server started message. This confirms a startup log marker, not actual reachability.
7. Join from a compatible **Bedrock** client (not Java). On Minecraft for Windows, if same-PC connections fail, stop the server, then click Enable same-PC access. It explains and asks permission to request the official Windows loopback exemption for the stable Minecraft client; Windows may require administrator approval. You can also test using another device on your LAN. Start again. In Play > Servers > Add Server, use address 127.0.0.1 and port 19132 in separate fields for same-PC use; use Copy LAN address and Copy port for LAN clients. Not all console editions expose Add Server.
8. Make a small change in the test world. Exit the game client, click Safe stop, confirm, and wait for actual native exit and the backup result. Restart and verify the change survived. Test Back up offline separately.
9. To copy an existing Bedrock world, close the Minecraft client and server. Export/extract it outside the server root to an ordinary local folder containing level.dat and db. Enter an unused destination world name, click Copy a local world, and select the extracted folder. The source remains untouched. Start with that name. Java worlds are not compatible.
10. Test game switching and a second healthy running server. Do not stop an unrelated game. When all servers are stopped, exit DediDeck. Test both visual themes and dropdowns.

## Remote connectivity
Modern Bedrock dedicated servers use NetherNet. Signaling and dynamically negotiated UDP traffic mean a fixed single UDP forwarding rule or generic tunnel is not a guaranteed solution. Follow the latest official Bedrock networking documentation and test from a genuinely remote device with a valid account. DediDeck does not alter firewall rules, router settings or install networking tools for this adapter. No public-connectivity claim is made by the readiness marker or copied local address. Only share with trusted players.

## Data safety and limits
- Root: %LOCALAPPDATA%\DediDeck\Games\minecraft-bedrock. Native data sits inside the active versioned Server\release-* directory. Opening the workspace creates no game files.
- Installation and repair extract into a fresh staging directory, validate ordinary ZIP paths, record hashes, copy and verify existing native world/configuration data, then activate via an atomic installation record. Old releases are retained; do not launch them on a newer world. Failed/partial installations are never activated. Storage use grows with retained releases and backups; do not delete the active directory.
- Offline backups contain worlds, native configuration/access lists and a verification manifest, not server binaries, logs or shared pack directories. Vanilla preview only; custom shared behavior/resource/world-template changes block automatic updating to preserve add-ons. Automatic restoration, pack management, custom native config editing and migration between Java/Bedrock are not implemented. Keep external backups of irreplaceable worlds.
- Safe stop sends the exact managed server's native stop command; it never kills a process. A successful exit triggers an offline backup attempt, which must be separately confirmed by the resulting message. Stop confirmation warns players may remain, not that player count was detected.
- Same-title external Bedrock processes block offline mutation. No automatic adoption or termination.
- If an install, launch or join fails, send the exact action note and relevant non-sensitive console lines. Do not post account tokens or private IP details.
- Windows fixture and actual runtime tests are required. The package builder's Linux environment cannot execute Windows PowerShell 5.1, WPF or the Bedrock executable.

Official resources:
- https://www.minecraft.net/en-us/download/server/bedrock
- https://www.minecraft.net/en-us/eula
- https://learn.microsoft.com/en-us/minecraft/creator/documents/bedrockdedicatedserver?view=minecraft-bedrock-stable
- https://privacy.microsoft.com/en-us/privacystatement
