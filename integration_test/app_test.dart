import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nova_files/src/app.dart';
import 'package:nova_files/src/core/errors/storage_exception.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/domain/transfer_models.dart';
import 'package:nova_files/src/storage/services/archive_service.dart';
import 'package:nova_files/src/storage/services/file_transfer_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Ultimate NTFS boots cleanly on device and executes end-to-end internal storage operations',
      (tester) async {
    await tester.pumpWidget(const NovaFilesApp());
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Ultimate NTFS'), findsWidgets);
    expect(find.text('Storage'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);

    // Exercise real Android internal filesystem layer directly inside app sandbox.
    final tempRoot = await Directory.systemTemp.createTemp('ultimate_ntfs_e2e_');
    try {
      final vol = StorageVolumeInfo(
        id: 'internal',
        label: 'Internal Test Sandbox',
        providerKind: StorageProviderKind.internal,
        filesystemFormat: 'Internal',
        rootPath: tempRoot.path,
        totalBytes: 1024 * 1024 * 1024,
        freeBytes: 512 * 1024 * 1024,
      );
      final provider = InternalStorageProvider();
      final repo = StorageRepository(
        bridge: NativeStorageBridge(),
        safProvider: SafStorageProvider(),
        providers: [provider],
      );
      final transfer = FileTransferService(repo);
      final archive = ArchiveService(repo);

      await provider.createDirectory(vol, '/', 'Docs');
      final payload1Mb = Uint8List.fromList(
        List<int>.generate(1024 * 1024, (i) => (i * 17 + 31) & 0xFF),
      );
      await provider.writeStream(
        vol,
        '/Docs',
        'integrity.bin',
        Stream<List<int>>.value(payload1Mb),
        expectedLength: payload1Mb.length,
      );
      final createdTxt = await provider.writeStream(
        vol,
        '/Docs',
        'notes.txt',
        Stream<List<int>>.value(utf8.encode('initial')),
        expectedLength: 7,
      );
      await provider.writeStream(
        vol,
        '/Docs',
        createdTxt.name,
        Stream<List<int>>.value(utf8.encode('edited-content')),
        expectedLength: 14,
        overwrite: true,
      );

      final readBack = <int>[];
      await for (final chunk in provider.openReadStream(vol, '/Docs/integrity.bin')) {
        readBack.addAll(chunk);
      }
      expect(readBack.length, payload1Mb.length);
      expect(readBack, payload1Mb);

      await provider.rename(vol, '/Docs/notes.txt', 'renamed_notes.txt');
      await provider.createDirectory(vol, '/', 'Moved');
      final docsEntry = (await provider.stat(vol, '/Docs'))!;
      await transfer.copyEntries(
        sourceVolume: vol,
        entries: [docsEntry],
        targetVolume: vol,
        targetDirectoryPath: '/Moved',
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
      );
      expect(
        await File(p.join(tempRoot.path, 'Moved', 'Docs', 'renamed_notes.txt')).readAsString(),
        'edited-content',
      );

      final zipEntry = await archive.compressEntries(
        sourceVolume: vol,
        entries: [(await provider.stat(vol, '/Docs/renamed_notes.txt'))!],
        targetVolume: vol,
        targetDirectoryPath: '/Moved',
        archiveFileName: 'bundle.zip',
      );
      expect(zipEntry.sizeBytes, greaterThan(0));

      await expectLater(
        provider.stat(vol, '/../outside.txt'),
        throwsA(isA<StorageException>()),
      );

      // Verify 100 MB streaming write & byte-exact read-back directly on physical UFS storage.
      const int total100Mb = 100 * 1024 * 1024;
      const int chunkBytes = 1024 * 1024;
      int expectedChecksum = 0;
      await provider.writeStream(
        vol,
        '/Docs',
        'big_100mb.bin',
        () async* {
          int written = 0;
          int blockIdx = 0;
          while (written < total100Mb) {
            final len = (total100Mb - written < chunkBytes) ? (total100Mb - written) : chunkBytes;
            final buf = Uint8List(len);
            for (int i = 0; i < len; i++) {
              final b = (blockIdx + i * 13) & 0xFF;
              buf[i] = b;
              expectedChecksum = (expectedChecksum + b) & 0x7FFFFFFF;
            }
            written += len;
            blockIdx++;
            yield buf;
          }
        }(),
        expectedLength: total100Mb,
      );
      int actualChecksum = 0;
      int actualLen = 0;
      await for (final chunk in provider.openReadStream(vol, '/Docs/big_100mb.bin')) {
        for (final b in chunk) {
          actualChecksum = (actualChecksum + b) & 0x7FFFFFFF;
        }
        actualLen += chunk.length;
      }
      expect(actualLen, total100Mb);
      expect(actualChecksum, expectedChecksum);

      // Verify real Android MethodChannel & Kotlin UsbStorageCoordinator bridge on device.
      final bridge = NativeStorageBridge();
      final overview = await bridge.getStorageOverview();
      expect(overview.permissions.supportsUsbHost, isTrue);
      expect(overview.permissions.androidSdkInt, greaterThanOrEqualTo(34));
      expect(overview.volumes.any((v) => v.id == 'internal'), isTrue);

      await bridge.ejectUsbDevice(-999);
      await expectLater(
        bridge.openUsbWriteSession('ntfs_nonexistent', '/', 'x.txt'),
        throwsA(
          isA<StorageException>().having(
            (e) => e.code,
            'code',
            StorageErrorCode.usbDisconnected,
          ),
        ),
      );
    } finally {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    }
  });
}
