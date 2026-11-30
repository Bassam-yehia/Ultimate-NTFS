/// Typed storage exceptions with user-friendly messages and machine-readable codes.
enum StorageErrorCode {
  permissionDenied,
  notFound,
  alreadyExists,
  insufficientSpace,
  fileTooLargeForFilesystem,
  readOnlyFilesystem,
  dirtyNtfsVolume,
  corruptFilesystem,
  transferInProgress,
  ejectFailed,
  usbDisconnected,
  unsupportedFilesystem,
  unsupportedTransport,
  invalidPath,
  cancelled,
  ioError,
}

class StorageException implements Exception {
  final StorageErrorCode code;
  final String message;
  final Object? cause;

  const StorageException(this.code, this.message, {this.cause});

  @override
  String toString() => 'StorageException($code): $message';
}
