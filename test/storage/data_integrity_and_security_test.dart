import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nova_files/src/core/errors/storage_exception.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/native_usb_storage_provider.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/domain/transfer_models.dart';
import 'package:nova_files/src/storage/services/file_transfer_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;

/// Pure-Dart FIPS 180-4 SHA-256 digest calculator (avoids external test dependencies).
class _Sha256Sink {
  static const List<int> _k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  final Uint32List _h = Uint32List.fromList(<int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);
  final Uint8List _buf = Uint8List(64);
  final Uint32List _w = Uint32List(64);
  int _bufLen = 0;
  int _totalBytes = 0;

  static int _rotr(int x, int n) => ((x & 0xFFFFFFFF) >> n) | ((x << (32 - n)) & 0xFFFFFFFF);

  void add(List<int> data) {
    int offset = 0;
    _totalBytes += data.length;
    while (offset < data.length) {
      final take = (64 - _bufLen < data.length - offset) ? (64 - _bufLen) : (data.length - offset);
      for (int i = 0; i < take; i++) {
        _buf[_bufLen + i] = data[offset + i];
      }
      _bufLen += take;
      offset += take;
      if (_bufLen == 64) {
        _compress(_buf, 0);
        _bufLen = 0;
      }
    }
  }

  String finishHex() {
    final bitLen = _totalBytes * 8;
    _buf[_bufLen++] = 0x80;
    if (_bufLen > 56) {
      while (_bufLen < 64) {
        _buf[_bufLen++] = 0;
      }
      _compress(_buf, 0);
      _bufLen = 0;
    }
    while (_bufLen < 56) {
      _buf[_bufLen++] = 0;
    }
    for (int i = 7; i >= 0; i--) {
      _buf[_bufLen++] = (bitLen >> (i * 8)) & 0xFF;
    }
    _compress(_buf, 0);

    final out = StringBuffer();
    for (final v in _h) {
      out.write((v & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0'));
    }
    return out.toString();
  }

  void _compress(Uint8List block, int offset) {
    for (int i = 0; i < 16; i++) {
      final j = offset + i * 4;
      _w[i] = ((block[j] << 24) |
              (block[j + 1] << 16) |
              (block[j + 2] << 8) |
              block[j + 3]) &
          0xFFFFFFFF;
    }
    for (int i = 16; i < 64; i++) {
      final w15 = _w[i - 15];
      final w2 = _w[i - 2];
      final s0 = _rotr(w15, 7) ^ _rotr(w15, 18) ^ ((w15 & 0xFFFFFFFF) >> 3);
      final s1 = _rotr(w2, 17) ^ _rotr(w2, 19) ^ ((w2 & 0xFFFFFFFF) >> 10);
      _w[i] = (_w[i - 16] + s0 + _w[i - 7] + s1) & 0xFFFFFFFF;
    }
    int a = _h[0], b = _h[1], c = _h[2], d = _h[3];
    int e = _h[4], f = _h[5], g = _h[6], h = _h[7];
    for (int i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ ((~e) & g);
      final temp1 = (h + s1 + ch + _k[i] + _w[i]) & 0xFFFFFFFF;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xFFFFFFFF;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xFFFFFFFF;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xFFFFFFFF;
    }
    _h[0] = (_h[0] + a) & 0xFFFFFFFF;
    _h[1] = (_h[1] + b) & 0xFFFFFFFF;
    _h[2] = (_h[2] + c) & 0xFFFFFFFF;
    _h[3] = (_h[3] + d) & 0xFFFFFFFF;
    _h[4] = (_h[4] + e) & 0xFFFFFFFF;
    _h[5] = (_h[5] + f) & 0xFFFFFFFF;
    _h[6] = (_h[6] + g) & 0xFFFFFFFF;
    _h[7] = (_h[7] + h) & 0xFFFFFFFF;
  }
}

String _sha256Bytes(List<int> data) => (_Sha256Sink()..add(data)).finishHex();

Stream<List<int>> _deterministicStream(int totalBytes, _Sha256Sink hashOut) async* {
  const int chunkSize = 256 * 1024;
  int offset = 0;
  int state = 0x9E3779B9;
  while (offset < totalBytes) {
    final len = (totalBytes - offset < chunkSize) ? (totalBytes - offset) : chunkSize;
    final chunk = Uint8List(len);
    for (int i = 0; i < len; i++) {
      state = (state * 1664525 + 1013904223) & 0xFFFFFFFF;
      chunk[i] = (state >> 16) & 0xFF;
    }
    hashOut.add(chunk);
    offset += len;
    yield chunk;
  }
}

/// Simulated in-memory NativeStorageBridge backing an NTFS/FAT32 USB volume to verify
/// atomic overwrites, rollback on interrupted stream, concurrent operations, and safe eject.
class _FakeUsbNativeBridge extends NativeStorageBridge {
  final Map<String, Uint8List> files = {};
  final Map<String, DateTime> mtimes = {};
  final Set<String> dirs = {'/'};
  final Map<String, ({String volumeId, String parent, String name, BytesBuilder buf})> sessions = {};
  int _sessionCounter = 0;
  bool ejected = false;
  bool failOnChunkNumber = false;
  int _chunkCallCount = 0;
  int failAfterChunks = -1;

  static String _join(String parent, String name) =>
      parent == '/' ? '/$name' : '$parent/$name';

  @override
  Future<FileEntry?> statUsbEntry(String volumeId, String path) async {
    if (dirs.contains(path)) {
      return FileEntry(
        id: 'ntfs:$path',
        volumeId: volumeId,
        path: path,
        name: p.posix.basename(path),
        isDirectory: true,
        sizeBytes: 0,
      );
    }
    final data = files[path];
    if (data == null) return null;
    return FileEntry(
      id: 'ntfs:$path',
      volumeId: volumeId,
      path: path,
      name: p.posix.basename(path),
      isDirectory: false,
      sizeBytes: data.length,
      modifiedAt: mtimes[path],
    );
  }

  @override
  Future<String> openUsbWriteSession(
    String volumeId,
    String parentPath,
    String fileName, {
    bool overwrite = false,
  }) async {
    final path = _join(parentPath, fileName);
    if (!overwrite && files.containsKey(path)) {
      throw StorageException(StorageErrorCode.alreadyExists, 'Exists: $path');
    }
    if (overwrite && files.containsKey(path)) {
      // Simulates native truncate-in-place if caller did not stage!
      files[path] = Uint8List(0);
    } else {
      files[path] = Uint8List(0);
    }
    final id = 'sess_${++_sessionCounter}';
    sessions[id] = (volumeId: volumeId, parent: parentPath, name: fileName, buf: BytesBuilder());
    return id;
  }

  @override
  Future<void> writeUsbChunk(String sessionId, Uint8List bytes) async {
    _chunkCallCount++;
    if (failAfterChunks >= 0 && _chunkCallCount > failAfterChunks) {
      throw const StorageException(StorageErrorCode.usbDisconnected, 'Simulated USB unplug mid-write');
    }
    sessions[sessionId]!.buf.add(bytes);
  }

  @override
  Future<FileEntry> commitUsbWriteSession(
    String volumeId,
    String sessionId, {
    int? modifiedMs,
  }) async {
    final s = sessions.remove(sessionId)!;
    final path = _join(s.parent, s.name);
    final data = s.buf.takeBytes();
    files[path] = data;
    if (modifiedMs != null && modifiedMs > 0) {
      mtimes[path] = DateTime.fromMillisecondsSinceEpoch(modifiedMs);
    }
    return FileEntry(
      id: 'ntfs:$path',
      volumeId: volumeId,
      path: path,
      name: s.name,
      isDirectory: false,
      sizeBytes: data.length,
      modifiedAt: mtimes[path],
    );
  }

  @override
  Future<void> abortUsbWriteSession(String sessionId) async {
    final s = sessions.remove(sessionId);
    if (s != null) {
      files.remove(_join(s.parent, s.name));
    }
  }

  @override
  Future<FileEntry> renameUsbEntry(String volumeId, String path, String newName) async {
    final parent = p.posix.dirname(path);
    final target = _join(parent, newName);
    final bytes = files.remove(path)!;
    final mt = mtimes.remove(path);
    files[target] = bytes;
    if (mt != null) mtimes[target] = mt;
    return FileEntry(
      id: 'ntfs:$target',
      volumeId: volumeId,
      path: target,
      name: newName,
      isDirectory: false,
      sizeBytes: bytes.length,
      modifiedAt: mt,
    );
  }

  @override
  Future<void> setUsbModifiedTime(String volumeId, String path, int modifiedMs) async {
    mtimes[path] = DateTime.fromMillisecondsSinceEpoch(modifiedMs);
  }

  @override
  Future<void> deleteUsbEntry(String volumeId, String path, {bool recursive = true}) async {
    files.remove(path);
    mtimes.remove(path);
  }

  @override
  Future<Uint8List> readUsbFileChunk(
    String volumeId,
    String path, {
    required int offset,
    required int length,
  }) async {
    final f = files[path]!;
    final end = (offset + length < f.length) ? offset + length : f.length;
    return Uint8List.sublistView(f, offset, end);
  }

  @override
  Future<void> ejectUsbDevice(int deviceId) async {
    if (sessions.isNotEmpty) {
      throw const StorageException(StorageErrorCode.transferInProgress, 'Active sessions open');
    }
    ejected = true;
  }
}

void main() {
  test('SHA-256 helper matches NIST FIPS 180-4 test vectors', () {
    expect(
      _sha256Bytes(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      _sha256Bytes(const <int>[]),
      'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
    );
  });

  group('Layer C - Internal Storage SHA-256 Data Integrity & Stress', () {
    late Directory tempRoot;
    late Directory srcDir;
    late Directory dstDir;
    late StorageVolumeInfo srcVol;
    late StorageVolumeInfo dstVol;
    late InternalStorageProvider provider;
    late FileTransferService transferService;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('novafiles_sha256_');
      srcDir = await Directory(p.join(tempRoot.path, 'src')).create();
      dstDir = await Directory(p.join(tempRoot.path, 'dst')).create();

      srcVol = StorageVolumeInfo(
        id: 'internal_src',
        label: 'Internal Src',
        providerKind: StorageProviderKind.internal,
        filesystemFormat: 'Internal',
        rootPath: srcDir.path,
        totalBytes: 2 * 1024 * 1024 * 1024,
        freeBytes: 1024 * 1024 * 1024,
      );
      dstVol = StorageVolumeInfo(
        id: 'internal_dst',
        label: 'Internal Dst',
        providerKind: StorageProviderKind.internal,
        filesystemFormat: 'Internal',
        rootPath: dstDir.path,
        totalBytes: 2 * 1024 * 1024 * 1024,
        freeBytes: 1024 * 1024 * 1024,
      );

      provider = InternalStorageProvider();
      final repo = StorageRepository(
        bridge: NativeStorageBridge(),
        safProvider: SafStorageProvider(),
        providers: [provider],
      );
      transferService = FileTransferService(repo);
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    Future<void> verifySizeTier(int byteLength, String name) async {
      final writeHash = _Sha256Sink();
      final written = await provider.writeStream(
        srcVol,
        '/',
        name,
        _deterministicStream(byteLength, writeHash),
        expectedLength: byteLength,
      );
      final expectedHex = writeHash.finishHex();
      expect(written.sizeBytes, byteLength);

      final srcEntry = (await provider.stat(srcVol, '/$name'))!;
      await transferService.copyEntries(
        sourceVolume: srcVol,
        entries: [srcEntry],
        targetVolume: dstVol,
        targetDirectoryPath: '/',
        resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
      );

      final readHash = _Sha256Sink();
      int readLen = 0;
      await for (final chunk in provider.openReadStream(dstVol, '/$name')) {
        readHash.add(chunk);
        readLen += chunk.length;
      }
      expect(readLen, byteLength);
      expect(readHash.finishHex(), expectedHex);
    }

    test('verifies exact SHA-256 end-to-end across 1 KB, 1 MB, and 100 MB transfers', () async {
      await verifySizeTier(1024, 'tiny_1kb.bin');
      await verifySizeTier(1024 * 1024, 'medium_1mb.bin');
      await verifySizeTier(100 * 1024 * 1024, 'large_100mb.bin');
    });

    test('preserves original file atomically on interrupted overwrite and handles concurrent transfers', () async {
      final origBytes = utf8.encode('CRITICAL_ORIGINAL_DATA_MUST_SURVIVE');
      final origSha = _sha256Bytes(origBytes);
      await provider.writeStream(
        srcVol,
        '/',
        'critical.txt',
        Stream<List<int>>.value(origBytes),
        expectedLength: origBytes.length,
      );

      final cancelToken = CancellationToken();
      await expectLater(
        provider.writeStream(
          srcVol,
          '/',
          'critical.txt',
          () async* {
            yield utf8.encode('PARTIAL_CORRUPT_');
            cancelToken.cancel();
            yield utf8.encode('SHOULD_NOT_COMPLETE');
          }(),
          overwrite: true,
          cancelToken: cancelToken,
        ),
        throwsA(isA<StorageException>()),
      );

      final intact = await File(p.join(srcDir.path, 'critical.txt')).readAsBytes();
      expect(_sha256Bytes(intact), origSha);
      expect(
        srcDir.listSync().where((e) => p.basename(e.path).contains('.novafiles.tmp.')),
        isEmpty,
      );

      // Concurrent operations across independent subdirectories.
      await provider.createDirectory(srcVol, '/', 'A');
      await provider.createDirectory(srcVol, '/', 'B');
      await provider.writeStream(srcVol, '/A', 'a.bin', Stream<List<int>>.value([1, 2, 3, 4]), expectedLength: 4);
      await provider.writeStream(srcVol, '/B', 'b.bin', Stream<List<int>>.value([5, 6, 7, 8]), expectedLength: 4);
      final dirA = (await provider.stat(srcVol, '/A'))!;
      final dirB = (await provider.stat(srcVol, '/B'))!;

      await Future.wait([
        transferService.copyEntries(
          sourceVolume: srcVol,
          entries: [dirA],
          targetVolume: dstVol,
          targetDirectoryPath: '/',
          resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
        ),
        transferService.copyEntries(
          sourceVolume: srcVol,
          entries: [dirB],
          targetVolume: dstVol,
          targetDirectoryPath: '/',
          resolveConflict: (_) async => const ConflictResolution(action: ConflictAction.replace),
        ),
      ]);

      expect(await File(p.join(dstDir.path, 'A', 'a.bin')).readAsBytes(), [1, 2, 3, 4]);
      expect(await File(p.join(dstDir.path, 'B', 'b.bin')).readAsBytes(), [5, 6, 7, 8]);
    });
  });

  group('Layer A - NativeUsbStorageProvider Atomic Overwrite & Safe Eject Guard', () {
    test('preserves original USB file when overwrite stream fails mid-transfer and commits cleanly when healthy', () async {
      final fakeBridge = _FakeUsbNativeBridge();
      final usbProvider = NativeUsbStorageProvider(fakeBridge);
      const usbVol = StorageVolumeInfo(
        id: 'usb_test',
        label: 'NTFS Test',
        providerKind: StorageProviderKind.usbNtfs,
        filesystemFormat: 'NTFS',
        rootPath: '/',
        usbDeviceId: 7,
        isRemovable: true,
        isUsb: true,
      );

      final originalBytes = utf8.encode('ORIGINAL_USB_FILE_V1');
      final originalSha = _sha256Bytes(originalBytes);
      await usbProvider.writeStream(
        usbVol,
        '/',
        'report.txt',
        Stream<List<int>>.value(originalBytes),
        expectedLength: originalBytes.length,
        overwrite: false,
        modifiedAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
      expect(_sha256Bytes(fakeBridge.files['/report.txt']!), originalSha);

      // Fail mid-chunk during overwrite: original /report.txt must stay intact!
      fakeBridge.failAfterChunks = 1;
      await expectLater(
        usbProvider.writeStream(
          usbVol,
          '/',
          'report.txt',
          Stream<List<int>>.fromIterable([
            utf8.encode('PART_1_'),
            utf8.encode('PART_2_FAILS'),
          ]),
          expectedLength: 19,
          overwrite: true,
        ),
        throwsA(isA<StorageException>()),
      );
      expect(_sha256Bytes(fakeBridge.files['/report.txt']!), originalSha);
      expect(fakeBridge.files.keys.where((k) => k.contains('.novafiles.')), isEmpty);

      // Reset failure injection and verify clean atomic overwrite + mtime preservation.
      fakeBridge.failAfterChunks = -1;
      final v2Bytes = utf8.encode('UPDATED_USB_FILE_V2');
      final v2Mtime = DateTime.fromMillisecondsSinceEpoch(1710000000000);
      final updated = await usbProvider.writeStream(
        usbVol,
        '/',
        'report.txt',
        Stream<List<int>>.value(v2Bytes),
        expectedLength: v2Bytes.length,
        overwrite: true,
        modifiedAt: v2Mtime,
      );
      expect(_sha256Bytes(fakeBridge.files['/report.txt']!), _sha256Bytes(v2Bytes));
      expect(updated.modifiedAt?.millisecondsSinceEpoch, 1710000000000);
      expect(fakeBridge.files.keys.where((k) => k.contains('.novafiles.')), isEmpty);

      await usbProvider.ejectVolume(usbVol);
      expect(fakeBridge.ejected, isTrue);
    });
  });
}
