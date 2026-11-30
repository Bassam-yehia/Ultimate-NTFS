# Phase 1: NTFS & FAT32 Technical Feasibility Report

## 1. Why Android Supports FAT32 Out of the Box While NTFS Fails

- **FAT32 (`vfat`)**: Compiled into virtually all Android kernels and Generic Kernel Images (GKIs), explicitly whitelisted in AOSP `vold`, and free of POSIX UID/GID ownership metadata (so `vold` uniformly maps files for app access via SAF).
- **NTFS**: Stock AOSP `vold` does not include NTFS mount handlers, GKI builds generally omit or disable `ntfs3`, and NTFS Windows ACLs/SIDs do not map directly to Android per-app UIDs. Consequently, many Android devices report NTFS USB drives as unsupported/corrupted or allow read-only mounting in restricted OEM builds.

## 2. Evaluated Open-Source Libraries & Repositories

| Candidate | Language & License | Read/Write | Non-Root Android | Assessment |
|---|---|---|---|---|
| `tuxera/ntfs-3g` (`libntfs-3g`) | C · GPL-2.0-or-later | Full R/W | Yes via NDK + custom `ntfs_device_operations` (`ntfs_device_alloc`, `ntfs_device_mount`) | Battle-tested (~20 yrs), actively patched in 2026 (`2026.9.28`). Requires GPL compliance on distribution. |
| `magnusja/libaums` | Kotlin/Java · Apache-2.0 | FAT32 R/W + Raw SCSI BOT | Yes via Android `UsbManager` | Standard non-root USB Mass Storage BOT driver (`0.10.0`). No UASP; requires 4K block alignment and Android 14+ explicit `PendingIntent`. |
| `moylali/OTGMaster` | Kotlin/JNI · GPL-3.0-or-later | FAT32, NTFS, exFAT, ext4, APFS (RO) | Yes | Architectural proof that `libaums` + vendored `libntfs-3g` works on non-root Android. |
| `antimatter-studios/rust-fs-ntfs` | Rust + C ABI · Apache-2.0 / MIT | R/W | Possible via Rust NDK | Pre-1.0 maturity; permissive license alternative if GPL cannot be used. |
| `libyal/libfsntfs` | C · LGPL-3.0-or-later | Read-Only | Yes | Forensic reader only; lacks write support. |
| `ColinFinck/ntfs` | Rust · Apache-2.0 / MIT | Read-Only | Yes | `no_std` reader only; lacks write support. |
| `wesmar/NTFS_EFI` | C · MIT | R/W | UEFI-specific | Small footprint (~13 stars); not suited for production Android user data. |
| `saf_util` / `saf_stream` | Dart/Kotlin · BSD-3-Clause | SAF R/W | Yes (Android 14/15) | Ideal for OS-mounted FAT32/exFAT and SD cards without detaching kernel drivers. |

## 3. Selected Hybrid Storage Strategy

1. **Internal Storage**: `dart:io` + Android `MediaStore` + `MANAGE_EXTERNAL_STORAGE` (with clear in-app permission explanations).
2. **OS-Mounted External Media (FAT32 / exFAT / SD)**: Android SAF (`saf_util` + `saf_stream`) so the OS kernel driver remains mounted and high-speed.
3. **Unmounted / NTFS USB OTG Drives**: Non-root userspace path via Android `UsbManager` → `libaums` SCSI BOT `BlockDeviceDriver` → JNI/NDK 4K aligned LRU block cache → `libntfs-3g` (`ntfs_device_operations`) + optional Android `DocumentsProvider` (`StorageManager.openProxyFileDescriptor`) for streaming external previews.

## 4. Safety Policies

- Never auto-force-mount dirty or hibernated (`hiberfil.sys`) NTFS volumes as read-write; default to read-only and surface explicit user guidance.
- Never report copy/move operations as successful until destination size verification completes.
- Safely handle mid-transfer USB disconnection and clean up incomplete `.tmp` artifacts where possible.
