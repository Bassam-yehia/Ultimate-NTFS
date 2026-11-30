import 'package:flutter/material.dart';

import '../../storage/domain/file_entry.dart';

/// Rounded pastel badge icon matching Samsung My Files–style visual hierarchy.
class FileIconBadge extends StatelessWidget {
  final FileEntry entry;
  final double size;

  const FileIconBadge({
    super.key,
    required this.entry,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = _resolveSpec(entry, isDark);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: spec.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        spec.icon,
        color: spec.foreground,
        size: size * 0.54,
      ),
    );
  }

  _IconVisualSpec _resolveSpec(FileEntry item, bool isDark) {
    if (item.isDirectory) {
      return _IconVisualSpec(
        icon: Icons.folder_rounded,
        foreground: isDark ? const Color(0xFFFFCA62) : const Color(0xFFE59500),
        background: isDark
            ? const Color(0xFF3A2D12)
            : const Color(0xFFFFF4DC),
      );
    }

    final ext = item.extension;
    if (const {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic'}.contains(ext)) {
      return _IconVisualSpec(
        icon: Icons.image_rounded,
        foreground: isDark ? const Color(0xFFF28B82) : const Color(0xFFD93025),
        background: isDark ? const Color(0xFF3A1D1C) : const Color(0xFFFDEAEA),
      );
    }
    if (const {'mp4', 'mkv', 'mov', 'avi', 'webm'}.contains(ext)) {
      return _IconVisualSpec(
        icon: Icons.movie_rounded,
        foreground: isDark ? const Color(0xFFC58AF9) : const Color(0xFF8E24AA),
        background: isDark ? const Color(0xFF311E42) : const Color(0xFFF5E8FA),
      );
    }
    if (const {'mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a'}.contains(ext)) {
      return _IconVisualSpec(
        icon: Icons.audiotrack_rounded,
        foreground: isDark ? const Color(0xFF5BB974) : const Color(0xFF188038),
        background: isDark ? const Color(0xFF1A3423) : const Color(0xFFE6F4EA),
      );
    }
    if (ext == 'apk') {
      return _IconVisualSpec(
        icon: Icons.android_rounded,
        foreground: isDark ? const Color(0xFF81C995) : const Color(0xFF1E8E3E),
        background: isDark ? const Color(0xFF1B3322) : const Color(0xFFE8F5E9),
      );
    }
    if (const {'zip', 'rar', '7z', 'tar', 'gz'}.contains(ext)) {
      return _IconVisualSpec(
        icon: Icons.folder_zip_rounded,
        foreground: isDark ? const Color(0xFFFDD663) : const Color(0xFFB06000),
        background: isDark ? const Color(0xFF382C13) : const Color(0xFFFEF3DC),
      );
    }
    if (const {
      'pdf',
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'txt',
      'md',
      'csv',
      'json',
    }.contains(ext)) {
      return _IconVisualSpec(
        icon: Icons.description_rounded,
        foreground: isDark ? const Color(0xFF8AB4F8) : const Color(0xFF1A73E8),
        background: isDark ? const Color(0xFF1B2B44) : const Color(0xFFE8F0FE),
      );
    }

    return _IconVisualSpec(
      icon: Icons.insert_drive_file_rounded,
      foreground: isDark ? const Color(0xFF9AA0A6) : const Color(0xFF5F6368),
      background: isDark ? const Color(0xFF282A2E) : const Color(0xFFF1F3F4),
    );
  }
}

class _IconVisualSpec {
  final IconData icon;
  final Color foreground;
  final Color background;

  const _IconVisualSpec({
    required this.icon,
    required this.foreground,
    required this.background,
  });
}
