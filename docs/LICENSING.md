# Dependency & Licensing Notes

## Flutter & Dart Dependencies

| Package | Version Constraint | License | Purpose |
|---|---|---|---|
| `provider` | `^6.1.5+1` | MIT | Application state management |
| `saf_util` | `^3.1.1` | BSD-3-Clause | Android SAF pickers & persistent URI permissions |
| `saf_stream` | `^4.0.3` | BSD-3-Clause | Streaming reads/writes via Android SAF URIs |
| `archive` | `^4.7.1` | MIT | ZIP archive creation and extraction |
| `path` | `^1.9.1` | BSD-3-Clause | Cross-platform path manipulation |
| `path_provider` | `^2.1.6` | BSD-3-Clause | App cache/temporary working paths |
| `shared_preferences` | `^2.5.6` | BSD-3-Clause | Preferences, theme selection, and lightweight bookmarks |
| `mocktail` (dev) | `^1.0.4` | MIT | Unit & service test doubles |

## Native Android Storage Stack

| Component | License | Notes |
|---|---|---|
| `magnusja/libaums:core` | Apache-2.0 | USB Mass Storage BOT, SCSI, MBR/GPT, fallback FAT32 |
| `tuxera/ntfs-3g` (`libntfs-3g`) | **GPL-2.0-or-later** | Battle-tested NTFS read/write via custom `ntfs_device_operations` (no FUSE, no root). Public distribution of binaries linking `libntfs-3g` requires GPLv2+-compatible source compliance (e.g., GPL-3.0-or-later). |
