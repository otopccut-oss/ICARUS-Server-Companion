# DediDeck v0.9.5.0 — Multi-Game Public Beta release candidate

Do not publish until Windows acceptance is complete. This is the exact intended public asset, prepared in advance so the same bytes can be tested and then published. No unapproved Nexus API component is shipped. Do not publish private ZIPs or private Nexus source.

## 1. Test
1. Back up valuable saves separately. Stop all servers safely and close DediDeck, including its tray process, then extract the candidate into a fresh folder.
2. Run Run-Beta-Tests.bat (29 Windows test suites) and Start-Companion.bat.
3. Follow BETA-TEST-CHECKLIST.md. In particular, find a Java player and confirm an actual connection, make a world change, safe stop, confirm backup, restart and verify the change persisted. Repeat persistence/backup on Bedrock. Valheim/Windrose maintainer playtests already passed; retest switching/starting and local Mod Centre.
4. Test both modes and themes; check all artwork tiles. Confirm the official website link opens but no Nexus API dialog exists. Check local ZIP/PAK import and mod profile comparison on disposable files.
5. Keep an older public version (e.g. v0.9.0.21 or v0.9.1.1) for after-publication updater testing. The candidate uses a legacy-compatible flat archive and embedded text artwork.

## 2. Update the source and website
- Only after testing passes, extract the cumulative GitHub overlay (not the portable ZIP) and add/replace its contents in the existing repository root. Preserve repository history, tags, .github, settings, and funding metadata. Keep the existing repository name and Pages URL: old updater URLs point to it.
- If any private Nexus source was accidentally committed previously, remove Nexus-Core.ps1, Nexus-Browser-Core.ps1, Nexus-UI.ps1, NexusDialog.xaml, Test-Nexus.ps1 and NEXUS-PRIVATE-TEST.md from the current main tree. Never commit private downloads, profiles or API keys. If private credentials were published, revoke them immediately.
- Commit to main with message: **DediDeck v0.9.5.0 | Multi-game public beta**
- docs/index.html contains the updated site and the current v0.9.5.0 screenshot gallery. Only the public, redacted copies in docs/screenshots should be committed. Additional screenshots do not replace the remaining Windows acceptance tests.
- If tests reveal a defect, do not publish these files. Fix and regenerate the package, overlay and checksum together. Update the recorded test statuses from verified feedback before committing; do not claim untested features.

## 3. Create a GitHub Release (required for in-app updater)
- Repository: https://github.com/otopccut-oss/ICARUS-Server-Companion
- Confirm current highest compatible published version is lower than 0.9.5.0; do not overwrite/reuse a previously published release.
- Open Releases > Draft a new release.
- Tag: **v0.9.5.0-beta** (create it if it does not exist).
- Target: **main**, including the new source commit.
- Title: **DediDeck v0.9.5.0 — Multi-Game Public Beta**
- Description: copy the release notes in PUBLIC-RELEASE-NOTES.md, but update the validation paragraph only to match successful real tests.
- Upload the exact application asset **ICARUS_Server_Companion_v0.9.5.0_Public_Beta.zip**. Do not rename it to DediDeck. Attach DediDeck_v0.9.5.0_SHA256.txt separately if desired. Do not attach the source overlay as the runtime asset.
- Check the prerelease box. After all tests pass and the correct files are uploaded, publish (not draft). GitHub generates its normal source archives separately.
- Check the GitHub release asset's SHA-256 digest against the supplied local checksum. GitHub asset metadata must contain the digest; uploading the text checksum by itself is insufficient. The updater reads the releases API, accepts only the exact asset filename, URL, positive size and SHA-256 digest, and installs side by side.
- Test the in-app updater from the retained old version. Confirm it finds v0.9.5.0, downloads, verifies, and extracts all artwork and program files. Close the old manager completely before running the new copy; profile/data stay in their original locations. No force stop/restart and no automatic replacement of the existing folder.

## 4. Announce
Use the website, r/DediDeck and appropriate communities under their rules. Do not advertise Nexus automation until approved. Keep beta claims and support expectations honest.
