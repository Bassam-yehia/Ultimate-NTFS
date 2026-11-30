import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/features/browser/folder_browser_controller.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;

class MockBridge extends Mock implements NativeStorageBridge {}

class MockSafProvider extends Mock implements SafStorageProvider {}

void main() {
  late Directory tempDir;
  late StorageVolumeInfo volume;
  late FolderBrowserController controller;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('novafiles_browser_test_');
    await Directory(p.join(tempDir.path, 'AlphaFolder')).create();
    await File(p.join(tempDir.path, 'z_small.txt')).writeAsString('a');
    await File(p.join(tempDir.path, 'a_big.txt')).writeAsString('1234567890');

    volume = StorageVolumeInfo(
      id: 'local',
      label: 'Internal',
      providerKind: StorageProviderKind.internal,
      filesystemFormat: 'Internal',
      rootPath: tempDir.path,
    );
    final repo = StorageRepository(
      bridge: MockBridge(),
      safProvider: MockSafProvider(),
      providers: [InternalStorageProvider()],
    );
    controller = FolderBrowserController(repository: repo, volume: volume);
    await controller.loadDirectory();
  });

  tearDown(() async {
    controller.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('keeps folders before files across name and size sorting', () {
    expect(controller.visibleEntries.map((e) => e.name), [
      'AlphaFolder',
      'a_big.txt',
      'z_small.txt',
    ]);

    controller.setSort(SortField.size, SortOrder.descending);
    expect(controller.visibleEntries.map((e) => e.name), [
      'AlphaFolder',
      'a_big.txt',
      'z_small.txt',
    ]);

    controller.setSort(SortField.size, SortOrder.ascending);
    expect(controller.visibleEntries.map((e) => e.name), [
      'AlphaFolder',
      'z_small.txt',
      'a_big.txt',
    ]);
  });

  test('supports multi-selection, folder navigation, and navigateUp precedence', () async {
    final folder = controller.visibleEntries.first;
    controller.toggleSelection(folder);
    expect(controller.isSelectionMode, isTrue);

    // First navigateUp clears selection rather than leaving folder.
    expect(await controller.navigateUp(), isTrue);
    expect(controller.isSelectionMode, isFalse);

    await controller.openFolder(folder);
    expect(controller.currentPath, '/AlphaFolder');
    expect(controller.breadcrumbs.map((b) => b.label), ['Internal', 'AlphaFolder']);

    expect(await controller.navigateUp(), isTrue);
    expect(controller.currentPath, '/');
    expect(await controller.navigateUp(), isFalse);
  });
}
