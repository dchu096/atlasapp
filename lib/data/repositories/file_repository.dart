import 'dart:typed_data';

import '../../../core/api/api_client.dart';
import '../../../data/models/file_entry.dart';
import '../../../data/services/file_service.dart';

/// File operations, with the path handling that the daemon is picky about kept
/// out of the view models.
class FileRepository {
  FileRepository(this._service);

  FileRepository.fromClient(ApiClient client) : this(FileService(client));

  final FileService _service;

  Future<List<FileEntry>> list(String identifier, String directory) =>
      _service.list(identifier, directory);

  Future<String> contents(String identifier, String path) =>
      _service.contents(identifier, path);

  Future<void> upload({
    required String identifier,
    required String directory,
    required String fileName,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) => _service.upload(
    identifier: identifier,
    directory: directory,
    fileName: fileName,
    bytes: bytes,
    onProgress: onProgress,
  );

  Future<void> createFolder(String identifier, String root, String name) =>
      _service.createFolder(identifier, root, name);

  Future<void> delete(String identifier, String root, List<String> names) =>
      _service.delete(identifier, root, names);

  Future<String> downloadUrl(String identifier, String path) =>
      _service.downloadUrl(identifier, path);
}
