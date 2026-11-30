import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/core/errors/storage_exception.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/domain/transfer_models.dart';
import 'package:nova_files/src/storage/services/file_transfer_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;

class MockBridge extends Mock implements NativeStorageBridge {}

class MockSafProvider extends Mock implements SafStorageProvider {}

void main() {
  late Directory tempRoot;
  late Directory srcDir;
  late Directory dstDir;
  late StorageVolumeInfo srcVol;
  late StorageVolumeInfo dstVol;
  late InternalStorageProvider internalProvider;
  late StorageRepository repo;
  late FileTransferService transferService;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('novafiles_transfer_test_');
    srcDir = await Directory(p.join(tempRoot.path, 'src')).create();
    dstDir = await Directory(p.join(tempRoot.path, 'dst')).create();

    srcVol = StorageVolumeInfo(
      id: 'vol_src',
      label: 'Internal',
      providerKind: StorageProviderKind.internal,
      filesystemFormat: 'Internal',
      rootPath: srcDir.path,
      totalBytes: 1024 * 1024 * 1024,
      freeBytes: 512 * 1024 * 1024,
    );
    dstVol = StorageVolumeInfo(
      id: 'vol_dst',
      label: 'USB NTFS',
      providerKind: StorageProviderKind.internal,
      filesystemFormat: 'NTFS',
      rootPath: dstDir.path,
      totalBytes: 1024 * 1024 * 1024,
      freeBytes: 512 * 1024 * 1024,
    );

    internalProvider = InternalStorageProvider();
    repo = StorageRepository(
      bridge: MockBridge(),
      safProvider: MockSafProvider(),
      providers: [internalProvider],
    );
    transferService = FileTransferService(repo);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('InternalStorageProvider blocks path traversal and hidden filtering works', () async {
    await File(p.join(srcDir.path, '.secret')).writeAsString('hidden');
    await File(p.join(srcDir.path, 'visible.txt')).writeAsString('hello');

    final visibleOnly = await internalProvider.listDirectory(srcVol, '/');
    expect(visibleOnly.map((e) => e.name), ['visible.txt']);

    final withHidden = await internalProvider.listDirectory(
      srcVol,
      '/',
      includeHidden: true,
    );
    expect(withHidden.map((e) => e.name).toSet(), {'.secret', 'visible.txt'});

    await expectLater(
      internalProvider.stat(srcVol, '/../escape.txt'),
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.invalidPath,
        ),
      ),
    );
  });

  test('copies nested folder and verifies contents across volumes', () async {
    final nested = await Directory(p.join(srcDir.path, 'Docs', 'Sub')).create(recursive: true);
    await File(p.join(srcDir.path, 'Docs', 'a.txt')).writeAsString('alpha');
    await File(p.join(nested.path, 'b.bin')).writeAsBytes([1, 2, 3, 4, 5]);

    final docsEntry = (await internalProvider.stat(srcVol, '/Docs'))!;
    final result = await transferService.copyEntries(
      sourceVolume: srcVol,
      entries: [docsEntry],
      targetVolume: dstVol,
      targetDirectoryPath: '/',
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.skip),
    );

    expect(result.succeededCount, 4); // Docs, Sub, a.txt, b.bin
    expect(await File(p.join(dstDir.path, 'Docs', 'a.txt')).readAsString(), 'alpha');
    expect(
      await File(p.join(dstDir.path, 'Docs', 'Sub', 'b.bin')).readAsBytes(),
      [1, 2, 3, 4, 5],
    );
  });

  test('moves files across volumes and deletes source only after verification', () async {
    await File(p.join(srcDir.path, 'report.txt')).writeAsString('final-data');
    final entry = (await internalProvider.stat(srcVol, '/report.txt'))!;

    final result = await transferService.moveEntries(
      sourceVolume: srcVol,
      entries: [entry],
      targetVolume: dstVol,
      targetDirectoryPath: '/',
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
    );

    expect(result.succeededCount, 1);
    expect(await File(p.join(srcDir.path, 'report.txt')).exists(), isFalse);
    expect(await File(p.join(dstDir.path, 'report.txt')).readAsString(), 'final-data');
  });

  test('conflict resolver supports rename (Keep Both), skip, and replace', () async {
    await File(p.join(srcDir.path, 'photo.jpg')).writeAsBytes(utf8.encode('NEW'));
    await File(p.join(dstDir.path, 'photo.jpg')).writeAsBytes(utf8.encode('OLD'));
    final entry = (await internalProvider.stat(srcVol, '/photo.jpg'))!;

    await transferService.copyEntries(
      sourceVolume: srcVol,
      entries: [entry],
      targetVolume: dstVol,
      targetDirectoryPath: '/',
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.rename),
    );

    expect(await File(p.join(dstDir.path, 'photo.jpg')).readAsString(), 'OLD');
    expect(await File(p.join(dstDir.path, 'photo (1).jpg')).readAsString(), 'NEW');

    await transferService.copyEntries(
      sourceVolume: srcVol,
      entries: [entry],
      targetVolume: dstVol,
      targetDirectoryPath: '/',
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
    );
    expect(await File(p.join(dstDir.path, 'photo.jpg')).readAsString(), 'NEW');
  });

  test('rejects FAT32 >4GiB file upfront and rejects insufficient space', () async {
    final fat32Vol = dstVol.copyWith(
      filesystemFormat: 'FAT32',
      capabilities: const StorageCapabilities(maxFileSizeBytes: 0xFFFFFFFF),
      freeBytes: 10 * 1024 * 1024 * 1024,
      totalBytes: 16 * 1024 * 1024 * 1024,
    );
    const hugeFakeEntry = FileEntry(
      id: 'huge',
      volumeId: 'vol_src',
      path: '/backup.iso',
      name: 'backup.iso',
      isDirectory: false,
      sizeBytes: 5 * 1024 * 1024 * 1024,
    );

    await expectLater(
      transferService.copyEntries(
        sourceVolume: srcVol,
        entries: const [hugeFakeEntry],
        targetVolume: fat32Vol,
        targetDirectoryPath: '/',
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.skip),
      ),
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.fileTooLargeForFilesystem,
        ),
      ),
    );

    await File(p.join(srcDir.path, 'medium.bin')).writeAsBytes(List.filled(200, 7));
    final medEntry = (await internalProvider.stat(srcVol, '/medium.bin'))!;
    final tinyDst = dstVol.copyWith(freeBytes: 50);

    await expectLater(
      transferService.copyEntries(
        sourceVolume: srcVol,
        entries: [medEntry],
        targetVolume: tinyDst,
        targetDirectoryPath: '/',
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.skip),
      ),
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.insufficientSpace,
        ),
      ),
    );
  });

  test('rejects writes to read-only NTFS dirty volume and guards self-containment', () async {
    await File(p.join(srcDir.path, 'note.txt')).writeAsString('hi');
    final note = (await internalProvider.stat(srcVol, '/note.txt'))!;
    final roVol = dstVol.copyWith(
      status: VolumeConnectionStatus.readOnly,
      capabilities: const StorageCapabilities.readOnly(),
    );

    await expectLater(
      transferService.copyEntries(
        sourceVolume: srcVol,
        entries: [note],
        targetVolume: roVol,
        targetDirectoryPath: '/',
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.skip),
      ),
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.readOnlyFilesystem,
        ),
      ),
    );

    final folder = await internalProvider.createDirectory(srcVol, '/', 'Folder');
    final sub = await internalProvider.createDirectory(srcVol, '/Folder', 'Sub');
    await expectLater(
      transferService.copyEntries(
        sourceVolume: srcVol,
        entries: [folder],
        targetVolume: srcVol,
        targetDirectoryPath: sub.path,
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.skip),
      ),
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.invalidPath,
        ),
      ),
    );
  });

  test('cancellation cleans up staging file without leaving corrupt destination', () async {
    final payload = List<int>.filled(1024 * 512, 42);
    await File(p.join(srcDir.path, 'large.dat')).writeAsBytes(payload);
    final entry = (await internalProvider.stat(srcVol, '/large.dat'))!;
    final token = CancellationToken();

    final future = transferService.copyEntries(
      sourceVolume: srcVol,
      entries: [entry],
      targetVolume: dstVol,
      targetDirectoryPath: '/',
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
      cancelToken: token,
      onProgress: (p) {
        if (p.bytesTransferred > 0) {
          token.cancel();
        }
      },
    );

    await expectLater(
      future,
      throwsA(
        isA<StorageException>().having(
          (e) => e.code,
          'code',
          StorageErrorCode.cancelled,
        ),
      ),
    );

    final leftover = dstDir.listSync();
    expect(leftover, isEmpty);
  });
}
