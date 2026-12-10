import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../config/atlas_env.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/panel_envelope.dart';
import '../../core/utils/json.dart';
import '../models/file_entry.dart';

/// File management against the existing client API.
///
/// Uploads go straight to Wings using the signed URL the panel hands out — the
/// same path the web manager takes — so file bytes never transit the panel and
/// never sit in app storage. That is why no SFTP is needed here.
class FileService {
  FileService(this._client);

  final ApiClient _client;

  String _base(String identifier) =>
      '${AtlasEnv.clientPrefix}/servers/$identifier/files';

  Future<List<FileEntry>> list(String identifier, String directory) async {
    final body = await _client.get(
      '${_base(identifier)}/list',
      query: {'directory': directory},
    );
    final entries = listItems(body).map(FileEntry.fromAttributes).toList()
      // Folders first, then alphabetical — matches the web manager.
      ..sort((a, b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return entries;
  }

  Future<String> contents(String identifier, String path) async {
    final response = await _client.raw.get<String>(
      '${_base(identifier)}/contents',
      queryParameters: {'file': path},
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  /// `GET /files/download` answers `{object: signed_url, attributes: {url}}`.
  Future<String> downloadUrl(String identifier, String path) async {
    final body = await _client.get(
      '${_base(identifier)}/download',
      query: {'file': path},
    );
    return asStringOr(itemAttributes(body)['url'], '');
  }

  Future<String> uploadUrl(String identifier) async {
    final body = await _client.get('${_base(identifier)}/upload');
    return asStringOr(itemAttributes(body)['url'], '');
  }

  /// Streams the picked file to Wings as multipart, reporting progress so the UI
  /// can show a real percentage instead of an indeterminate spinner.
  Future<void> upload({
    required String identifier,
    required String directory,
    required String fileName,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    final url = await uploadUrl(identifier);
    if (url.isEmpty) {
      throw const ApiException(
        ApiFailure.unknown,
        'The panel did not return an upload URL.',
      );
    }

    // A separate client: the Wings URL is absolute and must not carry the
    // panel's Authorization header.
    final wings = Dio(
      BaseOptions(
        connectTimeout: AtlasEnv.connectTimeout,
        // Phone uploads on a mobile connection can be slow.
        receiveTimeout: const Duration(minutes: 5),
        sendTimeout: const Duration(minutes: 5),
        validateStatus: (status) => status != null && status < 400,
      ),
    );

    final form = FormData.fromMap({
      'files': MultipartFile.fromBytes(bytes, filename: fileName),
    });

    try {
      await wings.post<dynamic>(
        url,
        data: form,
        queryParameters: {'directory': directory},
        onSendProgress: (sent, total) {
          if (onProgress != null && total > 0) onProgress(sent / total);
        },
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    } finally {
      wings.close(force: true);
    }
  }

  Future<void> createFolder(String identifier, String root, String name) =>
      _client.post(
        '${_base(identifier)}/create-folder',
        body: {'root': root, 'name': name},
      );

  Future<void> delete(String identifier, String root, List<String> names) =>
      _client.post(
        '${_base(identifier)}/delete',
        body: {'root': root, 'files': names},
      );
}
