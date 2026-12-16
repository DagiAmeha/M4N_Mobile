import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../api_constants.dart';
import '../models/offline_teaching.dart';
import 'auth_service.dart';
import 'offline_teaching_store.dart';

class TeachingDownloadException implements Exception {
  const TeachingDownloadException(this.messageKey);

  final String messageKey;
}

typedef TeachingDownloadGrant = ({TeachingOfflineLicense license, Uri url});
typedef TeachingAudio = ({
  Stream<List<int>> bytes,
  int? length,
  String extension,
});

class OfflineTeachingApi {
  OfflineTeachingApi(this._auth)
    : _http = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );

  final AuthService _auth;
  final Dio _http;
  final _api = Uri.parse(ApiConstants.baseUrl);

  static const _extensions = {
    'audio/mpeg': 'mp3',
    'audio/mp3': 'mp3',
    'audio/mp4': 'm4a',
    'audio/x-m4a': 'm4a',
    'audio/aac': 'aac',
    'audio/wav': 'wav',
    'audio/x-wav': 'wav',
    'audio/vnd.wave': 'wav',
    'audio/ogg': 'ogg',
    'application/ogg': 'ogg',
    'audio/webm': 'webm',
    'video/webm': 'webm',
  };

  Uri _route(String id, String suffix) => Uri.parse(
    '${ApiConstants.baseUrl.replaceFirst(RegExp(r'/+$'), '')}'
    '/sermons/${Uri.encodeComponent(id)}/$suffix',
  );

  bool _isHttps(Uri url) =>
      url.scheme == 'https' && url.host.isNotEmpty && url.userInfo.isEmpty;

  Future<Response<T>> _authorizedGet<T>(
    Uri url,
    String uid,
    CancelToken cancel, {
    required ResponseType type,
  }) async {
    Future<Response<T>> send({bool refresh = false}) async {
      final cancellation = cancel.cancelError;
      if (cancellation != null) throw cancellation;
      final token = await _auth.tokenForUser(uid, forceRefresh: refresh);
      return _http.getUri<T>(
        url,
        cancelToken: cancel,
        options: Options(
          responseType: type,
          followRedirects: false,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
    }

    try {
      return await send();
    } on DioException catch (error) {
      if (error.response?.statusCode != 401) rethrow;
      return send(refresh: true);
    }
  }

  Future<TeachingDownloadGrant> getGrant(
    String id,
    String uid,
    CancelToken cancel,
  ) async {
    final endpoint = _route(id, 'offline-license');
    if (!_isHttps(endpoint)) {
      throw const TeachingDownloadException('offlineAudioUnavailable');
    }
    final Map<String, dynamic>? response;
    try {
      response = (await _authorizedGet<Map<String, dynamic>>(
        endpoint,
        uid,
        cancel,
        type: ResponseType.json,
      )).data;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw TeachingDownloadException(switch (error.response?.statusCode) {
        401 => 'signInToContinue',
        403 => 'offlineMembershipRequired',
        404 || 409 => 'offlineAudioUnavailable',
        _ => 'offlineConnectionRequired',
      });
    }
    final data = response?['data'];
    if (data is! Map<String, dynamic> || data['ownerUid'] != uid) {
      throw const TeachingDownloadException('offlineAudioUnavailable');
    }
    final license = TeachingOfflineLicense.fromJson(data);
    final url = Uri.tryParse(data['downloadUrl']?.toString() ?? '');
    if (license.teaching.id != id ||
        url == null ||
        !_isHttps(url) ||
        (license.teaching.isPremium && !_isProtectedFile(url, id))) {
      throw const TeachingDownloadException('offlineAudioUnavailable');
    }
    return (license: license, url: url);
  }

  bool _isProtectedFile(Uri url, String id) =>
      url.origin == _api.origin && url.path == _route(id, 'offline-file').path;

  Future<TeachingAudio> getAudio(
    TeachingDownloadGrant grant,
    String uid,
    CancelToken cancel,
  ) async {
    final url = grant.url;
    final response = _isProtectedFile(url, grant.license.teaching.id)
        ? await _authorizedGet<ResponseBody>(
            url,
            uid,
            cancel,
            type: ResponseType.stream,
          )
        : await _http.getUri<ResponseBody>(
            url,
            cancelToken: cancel,
            options: Options(responseType: ResponseType.stream),
          );
    final body = response.data;
    final mime = response.headers
        .value(Headers.contentTypeHeader)
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    final filename = response.realUri.pathSegments.lastOrNull ?? '';
    final suffix = filename.split('.').last.toLowerCase();
    final extension =
        _extensions[mime] ??
        (mime == 'application/octet-stream' &&
                teachingAudioExtensions.contains(suffix)
            ? suffix
            : null);
    if (!_isHttps(response.realUri) || body == null || extension == null) {
      await body?.stream.listen(null).cancel();
      throw const TeachingDownloadException('offlineAudioUnavailable');
    }
    final length = int.tryParse(
      response.headers.value(Headers.contentLengthHeader) ?? '',
    );
    return (bytes: body.stream, length: length, extension: extension);
  }

  Future<Uint8List?> thumbnail(String value, CancelToken cancel) async {
    const limit = 384 * 1024;
    final url = Uri.tryParse(value);
    if (url == null || !_isHttps(url)) return null;
    try {
      final response = await _http.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      final length = int.tryParse(
        response.headers.value(Headers.contentLengthHeader) ?? '',
      );
      final type = response.headers.value(Headers.contentTypeHeader) ?? '';
      final body = response.data;
      if (body == null) return null;
      if (!_isHttps(response.realUri) ||
          !type.startsWith('image/') ||
          (length ?? 0) > limit) {
        await body.stream.listen(null).cancel();
        return null;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in body.stream) {
        if (bytes.length + chunk.length > limit) return null;
        bytes.add(chunk);
      }
      return bytes.isEmpty ? null : bytes.takeBytes();
    } on Exception {
      // The cover is optional and never blocks an audio download.
      return null;
    }
  }
}
