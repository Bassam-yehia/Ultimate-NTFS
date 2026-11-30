# Ultimate NTFS — Android File Manager (Internal, FAT32 & Non-Root NTFS)

Ultimate NTFS (internal package `nova_files`) is a Flutter + Kotlin + Android NDK file manager inspired by the simplicity and clear visual hierarchy of Samsung My Files (using original Material 3 UI, assets, and branding). It aims to bridge Android's gap with external **NTFS** and **FAT32** USB OTG flash drives alongside full **Internal Storage** and **SAF** document-tree support.

## Key Features

- **Samsung My Files–Inspired Home Screen:**
  - Storage cards displaying verified total capacity, used space, available space, filesystem format badge (`Internal`, `FAT32`, `NTFS`, `SAF`, `exFAT`), and connection state (no fabricated capacity figures).
  - Media & file categories (`Images`, `Videos`, `Audio`, `Documents`, `Downloads`, `APKs`, `Archives`, `Recent files`).
  - Quick access (`Recent`, `Favorites`, `Large files`, plus theme & threshold controls).
- **Non-Root USB OTG Filesystem Stack:**
  - Uses Android `UsbManager` + `me.jahnen.libaums:core` (USB Mass Storage BOT / SCSI / MBR & GPT partition parsing).
  - Mounts **FAT32** via `libaums` and **NTFS** in userspace via embedded `tuxera/ntfs-3g` (`libntfs-3g`) compiled into `libnova_ntfs.so` over a sector-aligned 4K LRU block cache + partial-sector read-modify-write bridge (`ntfs_block_device.c` / `ntfs_volume_engine.c` / `ntfs_jni_bridge.c`).
  - Dirty NTFS volumes and Windows Fast Startup (`hiberfil.sys`) drives default safely to **Read-Only** unless explicitly overridden by user choice.
  - Exposes mounted USB files to external Android viewer apps via `NovaDocumentsProvider` (`StorageManager.openProxyFileDescriptor`).
- **Full File Management & Safety:**
  - Browse, search, sort, multi-select, select all, create folders/files, rename, copy, cut/paste/move, delete with confirmation, file properties, ZIP compress/extract (with Zip-Slip traversal validation), preview (images & text), share, and Open With.
  - Background transfer queue with byte-level progress, cancellation, upfront FAT32 `>4 GiB` file size checks, upfront free-space validation, overwrite/skip/keep-both conflict resolution, and post-copy size verification.

## Architecture Overview

- `lib/src/core/` — Spacing tokens, Material 3 Light & Dark themes, typed `StorageException`, formatters, file icon badges, and reusable state views.
- `lib/src/storage/domain/` — `StorageVolumeInfo`, `FileEntry`, transfer/conflict models, and the abstract `StorageProvider` contract.
- `lib/src/storage/data/` — `InternalStorageProvider` (`dart:io`), `SafStorageProvider` (`saf_util` / `saf_stream`), `NativeUsbStorageProvider` (Kotlin/NDK bridge), and `NativeStorageBridge`.
- `lib/src/storage/services/` — `StorageRepository`, `FileTransferService`, `ArchiveService`, and `UserStoragePreferences` (`SharedPreferences`).
- `lib/src/features/` — `Provider` controllers and UI screens (`HomeScreen`, `CategoryFilesScreen`, `FolderBrowserScreen`, `TransferOverlayListener`, `FilePreviewSheet`, `SettingsScreen`).
- `android/app/src/main/kotlin/` — `MainActivity`, `UsbStorageCoordinator`, `NtfsLibaumsFileSystem`, `NtfsNativeBridge`, `NovaDocumentsProvider`, `MediaQueryHelper`.
- `android/app/src/main/cpp/` — Android NDK CMake build of `third_party/ntfs-3g` (`libntfs-3g`) + custom sector bridge & JNI wrapper.

## Documentation & Checklists

- [Architecture Notes](docs/ARCHITECTURE.md)
- [Phase 1 Technical Feasibility Report](docs/PHASE1_FEASIBILITY_REPORT.md)
- [Dependency & Licensing Notes](docs/LICENSING.md) (important: `libntfs-3g` is **GPL-2.0-or-later**)
- [Physical Device & USB OTG Test Checklist](docs/PHYSICAL_DEVICE_TEST_CHECKLIST.md)

## Build & Verification Commands

```powershell
# 1. Resolve Dart/Flutter dependencies
flutter pub get

# 2. Run strict static analysis & Dart tests
flutter analyze
flutter test -r expanded

# 3. Run Android Kotlin JUnit tests
cd android
.\gradlew.bat :app:testDebugUnitTest
cd ..

# 4. Build multi-ABI Debug & Release APKs (arm64-v8a, armeabi-v7a, x86_64)
flutter build apk --debug
flutter build apk --release
```

Or run the workspace helper script:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/verify_all.ps1 -BuildApk
```
