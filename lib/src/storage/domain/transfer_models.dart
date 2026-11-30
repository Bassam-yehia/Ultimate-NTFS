import 'package:flutter/foundation.dart';

import '../../core/errors/storage_exception.dart';
import 'file_entry.dart';

/// Cooperative cancellation token shared across long-running storage tasks.
class CancellationToken {
  bool _isCancelled = false;
  final List<VoidCallback> _listeners = [];

  bool get isCancelled => _isCancelled;

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    for (final listener in List<VoidCallback>.from(_listeners)) {
      listener();
    }
    _listeners.clear();
  }

  void addListener(VoidCallback listener) {
    if (_isCancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void throwIfCancelled() {
    if (_isCancelled) {
      throw const StorageException(
        StorageErrorCode.cancelled,
        'Operation was cancelled by user.',
      );
    }
  }
}

enum ConflictAction {
  replace,
  skip,
  rename,
  cancel,
}

@immutable
class ConflictResolution {
  final ConflictAction action;
  final bool applyToAll;

  const ConflictResolution({
    required this.action,
    this.applyToAll = false,
  });
}

@immutable
class ConflictPromptRequest {
  final String fileName;
  final FileEntry? existingTarget;
  final int? incomingBytes;

  const ConflictPromptRequest({
    required this.fileName,
    this.existingTarget,
    this.incomingBytes,
  });
}

typedef ConflictResolver = Future<ConflictResolution> Function(
  ConflictPromptRequest request,
);

enum TransferOperationType {
  copy,
  move,
  compress,
  extract,
}

@immutable
class TransferProgress {
  final TransferOperationType operationType;
  final String currentItemName;
  final int completedItems;
  final int totalItems;
  final int bytesTransferred;
  final int totalBytes;
  final bool isCompleted;
  final bool isCancelled;

  const TransferProgress({
    required this.operationType,
    required this.currentItemName,
    required this.completedItems,
    required this.totalItems,
    required this.bytesTransferred,
    required this.totalBytes,
    this.isCompleted = false,
    this.isCancelled = false,
  });

  double? get fraction {
    if (totalBytes <= 0) {
      if (totalItems <= 0) return null;
      return (completedItems / totalItems).clamp(0.0, 1.0);
    }
    return (bytesTransferred / totalBytes).clamp(0.0, 1.0);
  }
}

@immutable
class TransferResult {
  final int succeededCount;
  final int skippedCount;
  final List<String> verifiedDestinationPaths;
  final List<String> warnings;

  const TransferResult({
    required this.succeededCount,
    required this.skippedCount,
    required this.verifiedDestinationPaths,
    this.warnings = const [],
  });
}

enum ClipboardOperation {
  copy,
  cut,
}

@immutable
class ClipboardState {
  final ClipboardOperation operation;
  final String sourceVolumeId;
  final List<FileEntry> entries;

  const ClipboardState({
    required this.operation,
    required this.sourceVolumeId,
    required this.entries,
  });

  bool get isEmpty => entries.isEmpty;
}
