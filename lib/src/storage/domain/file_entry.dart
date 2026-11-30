import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

enum FileCategory {
  images,
  videos,
  audio,
  documents,
  downloads,
  apks,
  archives,
  recent,
}

enum SortField {
  name,
  size,
  dateModified,
  type,
}

enum SortOrder {
  ascending,
  descending,
}

enum BrowserViewMode {
  list,
  grid,
}

@immutable
class FileEntry {
  final String id;
  final String volumeId;
  final String path;
  final String name;
  final bool isDirectory;
  final int sizeBytes;
  final DateTime? modifiedAt;
  final String? mimeType;
  final bool isHidden;
  final bool isReadOnly;
  final String? externalUri;

  const FileEntry({
    required this.id,
    required this.volumeId,
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.sizeBytes,
    this.modifiedAt,
    this.mimeType,
    this.isHidden = false,
    this.isReadOnly = false,
    this.externalUri,
  });

  String get extension => isDirectory ? '' : Formatters.fileExtension(name);

  bool get isZipArchive =>
      !isDirectory && const {'zip'}.contains(extension);

  bool get isImage =>
      !isDirectory &&
      const {
        'jpg',
        'jpeg',
        'png',
        'gif',
        'webp',
        'bmp',
        'heic',
        'heif',
      }.contains(extension);

  bool get isTextPreviewable =>
      !isDirectory &&
      sizeBytes <= 2 * 1024 * 1024 &&
      const {
        'txt',
        'md',
        'json',
        'xml',
        'yaml',
        'yml',
        'csv',
        'log',
        'ini',
        'cfg',
        'dart',
        'kt',
        'java',
        'c',
        'cpp',
        'h',
      }.contains(extension);

  factory FileEntry.fromJson(
    Map<String, dynamic> json, {
    required String volumeId,
  }) {
    final name = json['name'] as String? ?? '';
    final modifiedMs = (json['modifiedMs'] as num?)?.toInt();
    return FileEntry(
      id: json['id'] as String? ?? (json['path'] as String? ?? name),
      volumeId: volumeId,
      path: json['path'] as String? ?? '',
      name: name,
      isDirectory: json['isDirectory'] as bool? ?? false,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      modifiedAt: modifiedMs != null && modifiedMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(modifiedMs)
          : null,
      mimeType: json['mimeType'] as String?,
      isHidden: (json['isHidden'] as bool?) ?? name.startsWith('.'),
      isReadOnly: json['isReadOnly'] as bool? ?? false,
      externalUri: json['externalUri'] as String?,
    );
  }
}
