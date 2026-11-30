# NovaFiles Architecture & Phase Roadmap

## Overview

NovaFiles is a Flutter-based Android file manager designed with a clean Samsung My Files–inspired UI/UX and a unified storage abstraction layer capable of handling:

- Internal Android storage (`/storage/emulated/0` + `MediaStore` categories)
- OS-mounted removable storage (FAT32, exFAT, SD cards via Android SAF)
- Unmounted USB OTG drives (NTFS & fallback FAT32 via Android USB Host API + `libaums` SCSI BOT + userspace `libntfs-3g` over JNI/NDK)

## Directory Layout

- `lib/src/app.dart` – Root Material 3 app & `MultiProvider` dependency wiring
- `lib/src/core/` – Theme, spacing tokens, error types, formatters, shared 4-state widgets
- `lib/src/storage/` – `domain/` (contracts & models), `data/` (Internal, SAF, Native USB providers), `services/` (transfer queue, ZIP archive, verification)
- `lib/src/features/` – `home/`, `browser/`, `transfer/`, `preview/`, `settings/`
- `android/app/src/main/kotlin/` – USB Host coordinator, `libaums` bridge, `MediaStore`/`StatFs` helpers, `DocumentsProvider` proxy
- `android/app/src/main/cpp/` – NDK CMake build for `libntfs-3g` (`ntfs_device_operations` + 4K block cache)
- `assets/` – Original vector icons and illustrations
- `test/` – `unit/`, `widget/`, `storage/` test suites
- `integration_test/` – End-to-end device/emulator tests
- `docs/` – Technical research, ADRs, licensing, and device QA checklists
- `scripts/` – Local verification and native build automation scripts
