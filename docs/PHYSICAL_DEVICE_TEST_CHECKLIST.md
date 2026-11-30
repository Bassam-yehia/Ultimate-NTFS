# Physical Android Device & Filesystem Verification Checklist

> **Safety Warning:** Never run destructive or experimental write tests against personal drives holding irreplaceable data. Use a **disposable** USB flash drive or backed-up test drive.

## Prerequisites
- Android 8.0+ phone with USB OTG adapter/cable
- Two disposable USB drives (or dual-partition drive):
  1. Formatted **FAT32**
  2. Formatted **NTFS** on Windows (cleanly ejected via *Safely Remove Hardware*)
- Optional: A third Windows NTFS drive with **Fast Startup / unclean unmount** to test read-only protection

## Verification Matrix

### 1. Internal Storage & Permissions
- [ ] Launch NovaFiles; verify Internal Storage displays verified used/total/free space matching Android Settings.
- [ ] Grant All Files Access when prompted; verify Downloads, Documents, Images, Videos, Audio, APKs, Archives load real files.
- [ ] Create folder, create file, rename, multi-select copy/cut/paste, compress ZIP, extract ZIP, and delete with confirmation.

### 2. FAT32 USB OTG
- [ ] Plug in FAT32 drive; verify whether Android OS mounts it (SAF flow) or NovaFiles detects it via USB Host (`libaums`).
- [ ] Copy small file, nested directory, Unicode filename (e.g., Arabic + emoji), and empty folder to/from FAT32.
- [ ] Attempt copying a >4 GiB file onto FAT32 and verify upfront rejection (`fileTooLargeForFilesystem`) before copying starts.
- [ ] Safely eject USB drive.

### 3. NTFS USB OTG (Core Target)
- [ ] Plug in clean NTFS drive. Confirm Android OS prompt (if any) is ignored and do NOT tap Android's "Format" notification.
- [ ] Tap **Mount** on the detected USB drive in NovaFiles and grant USB permission.
- [ ] Verify drive displays `NTFS` badge, verified capacity/free space, and Connected status.
- [ ] Browse nested folders, preview an image and a `.txt` file, and open a video/PDF with an external app via `NovaDocumentsProvider`.
- [ ] Copy files & nested folders from Internal → NTFS and NTFS → Internal (small files, Unicode names, and large >4 GiB files).
- [ ] Create folder, rename file/folder, move within NTFS, compress/extract ZIP, and delete item.
- [ ] Verify conflict dialog (`Replace`, `Skip`, `Keep Both`, `Apply to all`).
- [ ] Tap **Safely Eject**, unplug drive, connect to a Windows PC, and run `chkdsk X: /scan` — verify **0 filesystem errors**.

### 4. Fault & Safety Scenarios
- [ ] Connect an NTFS drive unplugged uncleanly from Windows (or with `hiberfil.sys`): verify NovaFiles defaults to **Read-Only** and explains why.
- [ ] Start a large file transfer and cancel mid-way: verify transfer stops cleanly and no corrupt partial destination remains.
- [ ] Start a read/copy from USB and physically unplug the OTG cable mid-operation: verify the app does not crash, surfaces a clear disconnection message, and unmounts the stale volume.
