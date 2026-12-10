import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../../../data/models/file_entry.dart';
import '../../../data/repositories/file_repository.dart';
import '../../core/widgets/state_view.dart';

class FileViewModel extends ChangeNotifier {
  FileViewModel({required this._repository, required this.identifier});

  final FileRepository _repository;
  final String identifier;

  String _directory = '/';
  List<FileEntry> _entries = const [];
  ViewState _state = ViewState.loading;
  Object? _error;
  String? _uploadingName;
  double? _uploadProgress;
  String? _notice;

  String get directory => _directory;
  List<FileEntry> get entries => _entries;
  ViewState get state => _state;
  String? get errorMessage => _error == null ? null : describeFailure(_error!);
  String? get uploadingName => _uploadingName;
  double? get uploadProgress => _uploadProgress;
  String? get notice => _notice;
  bool get isUploading => _uploadingName != null;
  bool get isRoot => _directory == '/' || _directory.isEmpty;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      _state = ViewState.loading;
      _error = null;
      notifyListeners();
    }
    try {
      _entries = await _repository.list(identifier, _directory);
      _state = _entries.isEmpty ? ViewState.empty : ViewState.ready;
      _error = null;
    } on Object catch (error) {
      _error = error;
      _state = viewStateFor(error);
      if (silent && _entries.isNotEmpty) _state = ViewState.ready;
    }
    notifyListeners();
  }

  Future<void> openPath(String path) async {
    _directory = path.isEmpty ? '/' : path;
    await load();
  }

  Future<void> openEntry(FileEntry entry) async {
    if (entry.isDirectory) {
      await openPath(joinPath(_directory, entry.name));
    }
  }

  Future<void> up() => openPath(parentOf(_directory));

  /// Breadcrumbs for the path bar, each with the directory it points at.
  List<(String label, String path)> get crumbs {
    final segments = _directory.split('/').where((s) => s.isNotEmpty).toList();
    final out = <(String, String)>[('/', '/')];
    var built = '';
    for (final segment in segments) {
      built = '$built/$segment';
      out.add((segment, built));
    }
    return out;
  }

  Future<void> upload(String fileName, Uint8List bytes) async {
    _uploadingName = fileName;
    _uploadProgress = 0;
    _notice = null;
    notifyListeners();
    try {
      await _repository.upload(
        identifier: identifier,
        directory: _directory,
        fileName: fileName,
        bytes: bytes,
        onProgress: (progress) {
          _uploadProgress = progress;
          notifyListeners();
        },
      );
      _notice = 'Uploaded $fileName.';
      await load(silent: true);
    } on Object catch (error) {
      _notice = describeFailure(error);
    } finally {
      _uploadingName = null;
      _uploadProgress = null;
      notifyListeners();
    }
  }

  Future<void> createFolder(String name) async {
    if (name.trim().isEmpty) return;
    try {
      await _repository.createFolder(identifier, _directory, name.trim());
      _notice = 'Created $name.';
      await load(silent: true);
    } on Object catch (error) {
      _notice = describeFailure(error);
      notifyListeners();
    }
  }

  Future<void> delete(List<String> names) async {
    if (names.isEmpty) return;
    try {
      await _repository.delete(identifier, _directory, names);
      _notice = 'Deleted ${names.length} item${names.length == 1 ? '' : 's'}.';
      await load(silent: true);
    } on Object catch (error) {
      _notice = describeFailure(error);
      notifyListeners();
    }
  }

  Future<String?> readContents(String path) async {
    try {
      return await _repository.contents(identifier, path);
    } on Object catch (error) {
      _notice = describeFailure(error);
      notifyListeners();
      return null;
    }
  }

  void clearNotice() {
    if (_notice == null) return;
    _notice = null;
    notifyListeners();
  }
}
