import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/core/errors/storage_exception.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/domain/transfer_models.dart';
import 'package:nova_files/src/storage/services/archive_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;

class MockBridge extends Mock implements NativeStorageBridge {}

class MockSafProvider extends Mock implements SafStorageProvider {}

void main() {
  late Directory tempRoot;
  late Directory workDir;
  late Directory stageDir;
  late StorageVolumeInfo volume;
  late InternalStorageProvider provider;
  late ArchiveService archiveService;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('novafiles_archive_test_');
    workDir = await Directory(p.join(tempRoot.path, 'work')).create();
    stageDir = await Directory(p.join(tempRoot.path, 'stage')).create();

    volume = StorageVolumeInfo(
      id: 'local',
      label: 'Internal',
      providerKind: StorageProviderKind.internal,
      filesystemFormat: 'Internal',
      rootPath: workDir.path,
      totalBytes: 100 * 1024 * 1024,
      freeBytes: 50 * 1024 * 1024,
    );
    provider = InternalStorageProvider();
    final repo = StorageRepository(
      bridge: MockBridge(),
      safProvider: MockSafProvider(),
      providers: [provider],
    );
    archiveService = ArchiveService(
      repo,
      tempDirOverride: () async => stageDir,
    );
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('compresses nested folder and extracts cleanly into destination', () async {
    final folder = await Directory(p.join(workDir.path, 'Bundle')).create();
    await File(p.join(folder.path, 'readme.txt')).writeAsString('Hello NTFS!');
    final bundleEntry = (await provider.stat(volume, '/Bundle'))!;

    final zipEntry = await archiveService.compressEntries(
      sourceVolume: volume,
      entries: [bundleEntry],
      targetVolume: volume,
      targetDirectoryPath: '/',
      archiveFileName: 'bundle.zip',
    );
    expect(zipEntry.name, 'bundle.zip');
    expect(zipEntry.sizeBytes, greaterThan(0));

    final outDir = await provider.createDirectory(volume, '/', 'Extracted');
    final extracted = await archiveService.extractZip(
      sourceVolume: volume,
      zipEntry: zipEntry,
      targetVolume: volume,
      targetDirectoryPath: outDir.path,
      resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
    );

    expect(extracted.succeededCount, 1);
    expect(
      await File(p.join(workDir.path, 'Extracted', 'Bundle', 'readme.txt')).readAsString(),
      'Hello NTFS!',
    );
  });

  test('blocks zip-slip path traversal entries during extraction', () async {
    final maliciousArchive = Archive()
      ..addFile(ArchiveFile.bytes('../../escaped.txt', [1, 2, 3]));
    final bytes = ZipEncoder().encode(maliciousArchive);
    await File(p.join(workDir.path, 'evil.zip')).writeAsBytes(bytes);
    final zipEntry = (await provider.stat(volume, '/evil.zip'))!;

    await expectLater(
      archiveService.extractZip(
        sourceVolume: volume,
        zipEntry: zipEntry,
        targetVolume: volume,
        targetDirectoryPath: '/',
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
    expect(await File(p.join(tempRoot.path, 'escaped.txt')).exists(), isFalse);
  });
}
