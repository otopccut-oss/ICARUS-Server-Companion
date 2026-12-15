# Windows to Linux server migration — future design

Status: planned research, not implemented or supported by this Windows beta. Linux server runtime, native GUI and supported distributions require separate validation.

## Intended workflow

1. On Windows, stop the server safely, confirm the source installation and world data, and create a separate verified offline backup. Inventory selected saves, configuration, supported mod files and server build information. Do not copy a running world.
2. Export a portable bundle of selected files with relative paths, manifest version, sizes and SHA-256 hashes. Exclude passwords, Playit agent secrets, user identifiers and diagnostic logs by default. Require deliberate, separate secure transfer of any necessary credentials or generate new ones on the target. Do not bundle Windows executables or assume that a copied Windows install is runnable on Linux.
3. On the Linux target, install a supported server runtime and create a separate staging directory. Check free space, case-sensitive paths, unsafe paths, symlinks, duplicate names, file ownership, permissions, version compatibility and every checksum. Show a dry-run import report before writing anything into the target server data directory.
4. With the target offline, import into a new or explicitly selected empty destination; refuse conflicts by default. Keep a verified backup of any target state that would be replaced. Reconfigure networking and any tunnel on the target; never copy the source's network adapter settings or assume the same IP. Validate server discovery and a real player join, including save/reload and mod-dependent world checks.
5. Keep the original Windows server and its backups intact. If verification or gameplay fails, stop the Linux test instance and return to the original server. Never automatically delete the source. Avoid running two writable copies of the same world concurrently.

## Acceptance criteria

A disposable real-world test must successfully export, import and verify the exact selected data on a tested Linux configuration, start and join a server, save/reload, and roll back to Windows without data loss. Test invalid bundles, path traversal, case collisions, insufficient space, missing dependencies, wrong permissions, failed verification and cancellation. Support only tested runtime and distribution combinations; communicate limitations plainly. A future Linux Companion may use a shared portable engine with platform-specific adapters. This document is a roadmap, not a compatibility claim.
