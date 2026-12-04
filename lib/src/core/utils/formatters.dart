/// Formatting helpers for byte sizes, timestamps, and file paths.
abstract final class Formatters {
  static const List<String> _units = ['B', 'KB', 'MB', 'GB', 'TB'];

  static String formatBytes(int? bytes, {String unavailableLabel = 'Unavailable'}) {
    if (bytes == null || bytes < 0) return unavailableLabel;
    if (bytes < 1024) return '$bytes B';
    double value = bytes.toDouble();
    int unitIndex = 0;
    while (value >= 1024 && unitIndex < _units.length - 1) {
      value /= 1024;
      unitIndex++;
    }
    final decimals = value >= 100 || unitIndex == 0 ? 0 : (value >= 10 ? 1 : 2);
    return '${value.toStringAsFixed(decimals)} ${_units[unitIndex]}';
  }

  static String formatDateTime(DateTime? dt, {String unknownLabel = 'Unknown'}) {
    if (dt == null) return unknownLabel;
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  static String fileExtension(String name) {
    final idx = name.lastIndexOf('.');
    if (idx <= 0 || idx == name.length - 1) return '';
    return name.substring(idx + 1).toLowerCase();
  }

  static String joinPath(String parent, String child) {
    final cleanChild = child.replaceAll('\\', '/').replaceAll(RegExp(r'^/+'), '');
    if (parent.isEmpty || parent == '/') {
      return '/$cleanChild';
    }
    final cleanParent = parent.endsWith('/')
        ? parent.substring(0, parent.length - 1)
        : parent;
    return '$cleanParent/$cleanChild';
  }

  static String parentPath(String path) {
    if (path.isEmpty || path == '/') return '/';
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '/';
    return normalized.substring(0, idx);
  }

  static String baseName(String path) {
    if (path.isEmpty || path == '/') return '/';
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = normalized.lastIndexOf('/');
    return idx < 0 ? normalized : normalized.substring(idx + 1);
  }
}
