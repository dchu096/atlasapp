import '../../core/utils/json.dart';

/// One row from `GET /api/client/servers/{server}/files/list`, shaped by
/// `FileObjectTransformer`.
class FileEntry {
  const FileEntry({
    required this.name,
    required this.isDirectory,
    required this.size,
    this.mode,
    this.mimetype,
    this.modifiedAt,
    this.isSymlink = false,
  });

  final String name;
  final bool isDirectory;
  final int size;
  final String? mode;
  final String? mimetype;
  final DateTime? modifiedAt;
  final bool isSymlink;

  factory FileEntry.fromAttributes(Map<String, dynamic> json) => FileEntry(
    name: asStringOr(json['name'], ''),
    // The transformer inverts the daemon's `file` flag into `is_file`.
    isDirectory: !asBool(json['is_file'], fallback: true),
    size: asInt(json['size']) ?? 0,
    mode: asString(json['mode']),
    mimetype: asString(json['mimetype']),
    modifiedAt: asDate(json['modified_at']),
    isSymlink: asBool(json['is_symlink']),
  );

  bool get isEditable {
    if (isDirectory) return false;
    final type = mimetype ?? '';
    return type.startsWith('text/') ||
        type == 'application/json' ||
        type == 'application/xml' ||
        type == 'application/x-yaml';
  }
}

/// Joins panel paths the way the daemon expects: always rooted, never doubled
/// slashes, and directories keep no trailing slash so `..` resolves predictably.
String joinPath(String root, String child) {
  if (child == '..') return parentOf(root);
  if (child.startsWith('/')) return child;
  final base = root.endsWith('/') ? root.substring(0, root.length - 1) : root;
  return '$base/$child';
}

String parentOf(String path) {
  final trimmed = path.endsWith('/') && path.length > 1
      ? path.substring(0, path.length - 1)
      : path;
  final index = trimmed.lastIndexOf('/');
  if (index <= 0) return '/';
  return trimmed.substring(0, index);
}
