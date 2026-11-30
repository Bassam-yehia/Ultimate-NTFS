import 'file_entry.dart';
import 'storage_volume.dart';
import 'transfer_models.dart';

/// Unified filesystem contract implemented across Internal, SAF, FAT32, and NTFS backends.
abstract interface class StorageProvider {
  bool canHandleVolume(StorageVolumeInfo volume);

  Future<List<StorageVolumeInfo>> listVolumes();

  Future<List<FileEntry>> listDirectory(
    StorageVolumeInfo volume,
    String path, {
    bool includeHidden = false,
  });

  Future<FileEntry?> stat(StorageVolumeInfo volume, String path);

  Future<FileEntry> createDirectory(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  );

  Future<FileEntry> createFile(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  );

  Future<FileEntry> rename(
    StorageVolumeInfo volume,
    String path,
    String newName,
  );

  Future<void> delete(
    StorageVolumeInfo volume,
    String path, {
    bool recursive = true,
  });

  Future<FileEntry> moveWithinVolume(
    StorageVolumeInfo volume,
    String sourcePath,
    String targetParentPath,
    String newName,
  );

  Stream<List<int>> openReadStream(
    StorageVolumeInfo volume,
    String path, {
    int offset = 0,
    CancellationToken? cancelToken,
  });

  Future<FileEntry> writeStream(
    StorageVolumeInfo volume,
    String parentPath,
    String fileName,
    Stream<List<int>> data, {
    int? expectedLength,
    bool overwrite = false,
    DateTime? modifiedAt,
    CancellationToken? cancelToken,
    void Function(int bytesWritten)? onProgress,
  });

  Future<int> calculateFolderSize(
    StorageVolumeInfo volume,
    String path, {
    CancellationToken? cancelToken,
  });

  Future<List<FileEntry>> search(
    StorageVolumeInfo volume,
    String rootPath,
    String query, {
    bool includeHidden = false,
    CancellationToken? cancelToken,
  });

  Future<void> ejectVolume(StorageVolumeInfo volume);
}
