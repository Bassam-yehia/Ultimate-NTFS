import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/storage_exception.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/domain/transfer_models.dart';
import '../../storage/services/archive_service.dart';
import '../../storage/services/file_transfer_service.dart';

enum TransferStatusKind { moved, copied, created, extracted }

@immutable
class TransferStatusFeedback {
  final TransferStatusKind kind;
  final int count;
  final String? itemName;

  const TransferStatusFeedback({
    required this.kind,
    this.count = 0,
    this.itemName,
  });
}

/// Coordinates clipboard state (copy/cut), active transfers, cancellations, and conflict prompts.
class TransferController extends ChangeNotifier {
  final FileTransferService _transferService;
  final ArchiveService _archiveService;

  ClipboardState? _clipboard;
  TransferProgress? _activeProgress;
  CancellationToken? _activeCancelToken;
  int _activeEditSaves = 0;
  String? _statusMessage;
  TransferStatusFeedback? _statusFeedback;
  String? _errorMessage;

  ConflictPromptRequest? _pendingConflict;
  Completer<ConflictResolution>? _conflictCompleter;

  TransferController({
    required this._transferService,
    required this._archiveService,
  });

  ClipboardState? get clipboard => _clipboard;
  TransferProgress? get activeProgress => _activeProgress;
  bool get isBusy => _activeProgress != null && !(_activeProgress!.isCompleted);
  bool get hasActiveOperations => isBusy || _activeEditSaves > 0;

  void beginEditSave() {
    _activeEditSaves++;
    notifyListeners();
  }

  void endEditSave() {
    if (_activeEditSaves > 0) _activeEditSaves--;
    notifyListeners();
  }
  String? get statusMessage => _statusMessage;
  TransferStatusFeedback? get statusFeedback => _statusFeedback;
  String? get errorMessage => _errorMessage;
  ConflictPromptRequest? get pendingConflict => _pendingConflict;

  void setClipboard({
    required ClipboardOperation operation,
    required String sourceVolumeId,
    required List<FileEntry> entries,
  }) {
    _clipboard = ClipboardState(
      operation: operation,
      sourceVolumeId: sourceVolumeId,
      entries: List.unmodifiable(entries),
    );
    notifyListeners();
  }

  void clearClipboard() {
    _clipboard = null;
    notifyListeners();
  }

  void clearFeedback() {
    _statusMessage = null;
    _statusFeedback = null;
    _errorMessage = null;
    notifyListeners();
  }

  void cancelActiveTransfer() {
    _activeCancelToken?.cancel();
    if (_conflictCompleter != null && !_conflictCompleter!.isCompleted) {
      _conflictCompleter!.complete(
        const ConflictResolution(action: ConflictAction.cancel),
      );
      _pendingConflict = null;
      _conflictCompleter = null;
    }
    notifyListeners();
  }

  void respondToConflict(ConflictResolution resolution) {
    final completer = _conflictCompleter;
    _pendingConflict = null;
    _conflictCompleter = null;
    notifyListeners();
    if (completer != null && !completer.isCompleted) {
      completer.complete(resolution);
    }
  }

  Future<TransferResult?> pasteClipboard({
    required StorageVolumeInfo sourceVolume,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    ConflictResolver? conflictResolver,
  }) async {
    final current = _clipboard;
    if (current == null || current.isEmpty) return null;

    final token = CancellationToken();
    _activeCancelToken = token;
    _errorMessage = null;
    _statusMessage = null;
    _statusFeedback = null;
    _activeProgress = TransferProgress(
      operationType: current.operation == ClipboardOperation.cut
          ? TransferOperationType.move
          : TransferOperationType.copy,
      currentItemName: current.entries.first.name,
      completedItems: 0,
      totalItems: current.entries.length,
      bytesTransferred: 0,
      totalBytes: 0,
    );
    notifyListeners();

    try {
      final resolver = conflictResolver ?? _awaitUiConflictDecision;
      final result = current.operation == ClipboardOperation.cut
          ? await _transferService.moveEntries(
              sourceVolume: sourceVolume,
              entries: current.entries,
              targetVolume: targetVolume,
              targetDirectoryPath: targetDirectoryPath,
              resolveConflict: resolver,
              cancelToken: token,
              onProgress: _handleProgress,
            )
          : await _transferService.copyEntries(
              sourceVolume: sourceVolume,
              entries: current.entries,
              targetVolume: targetVolume,
              targetDirectoryPath: targetDirectoryPath,
              resolveConflict: resolver,
              cancelToken: token,
              onProgress: _handleProgress,
            );

      if (current.operation == ClipboardOperation.cut &&
          result.skippedCount == 0) {
        _clipboard = null;
      }
      _statusMessage = current.operation == ClipboardOperation.cut
          ? 'Moved ${result.succeededCount} item(s).'
          : 'Copied ${result.succeededCount} item(s).';
      _statusFeedback = TransferStatusFeedback(
        kind: current.operation == ClipboardOperation.cut
            ? TransferStatusKind.moved
            : TransferStatusKind.copied,
        count: result.succeededCount,
      );
      return result;
    } on StorageException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _activeCancelToken = null;
      _activeProgress = null;
      notifyListeners();
    }
  }

  Future<FileEntry?> compressToZip({
    required StorageVolumeInfo sourceVolume,
    required List<FileEntry> entries,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required String archiveName,
  }) async {
    final token = CancellationToken();
    _activeCancelToken = token;
    _errorMessage = null;
    _statusMessage = null;
    _statusFeedback = null;
    _activeProgress = TransferProgress(
      operationType: TransferOperationType.compress,
      currentItemName: archiveName,
      completedItems: 0,
      totalItems: entries.length,
      bytesTransferred: 0,
      totalBytes: entries.length,
    );
    notifyListeners();

    try {
      final created = await _archiveService.compressEntries(
        sourceVolume: sourceVolume,
        entries: entries,
        targetVolume: targetVolume,
        targetDirectoryPath: targetDirectoryPath,
        archiveFileName: archiveName,
        cancelToken: token,
        onProgress: _handleProgress,
      );
      _statusMessage = 'Created ${created.name}.';
      _statusFeedback = TransferStatusFeedback(
        kind: TransferStatusKind.created,
        itemName: created.name,
      );
      return created;
    } on StorageException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _activeCancelToken = null;
      _activeProgress = null;
      notifyListeners();
    }
  }

  Future<TransferResult?> extractZip({
    required StorageVolumeInfo sourceVolume,
    required FileEntry zipEntry,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    ConflictResolver? conflictResolver,
  }) async {
    final token = CancellationToken();
    _activeCancelToken = token;
    _errorMessage = null;
    _statusMessage = null;
    _statusFeedback = null;
    _activeProgress = TransferProgress(
      operationType: TransferOperationType.extract,
      currentItemName: zipEntry.name,
      completedItems: 0,
      totalItems: 1,
      bytesTransferred: 0,
      totalBytes: zipEntry.sizeBytes,
    );
    notifyListeners();

    try {
      final result = await _archiveService.extractZip(
        sourceVolume: sourceVolume,
        zipEntry: zipEntry,
        targetVolume: targetVolume,
        targetDirectoryPath: targetDirectoryPath,
        resolveConflict: conflictResolver ?? _awaitUiConflictDecision,
        cancelToken: token,
        onProgress: _handleProgress,
      );
      _statusMessage = 'Extracted ${result.succeededCount} file(s).';
      _statusFeedback = TransferStatusFeedback(
        kind: TransferStatusKind.extracted,
        count: result.succeededCount,
      );
      return result;
    } on StorageException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _activeCancelToken = null;
      _activeProgress = null;
      notifyListeners();
    }
  }

  void _handleProgress(TransferProgress progress) {
    _activeProgress = progress;
    notifyListeners();
  }

  Future<ConflictResolution> _awaitUiConflictDecision(
    ConflictPromptRequest request,
  ) {
    final completer = Completer<ConflictResolution>();
    _pendingConflict = request;
    _conflictCompleter = completer;
    notifyListeners();
    return completer.future;
  }
}
