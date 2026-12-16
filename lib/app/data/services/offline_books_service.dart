import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import '../api_constants.dart';
import '../models/book_model.dart';
import '../models/downloaded_book.dart';
import 'auth_service.dart';
import 'offline_book_store.dart';
import 'offline_teachings_service.dart';

typedef _Session = ({String uid, int revision});

class BookAccessException implements Exception {
  const BookAccessException(this.messageKey);
  final String messageKey;
}

class BookDownloadTask {
  BookDownloadTask(this.book, {this.removing = false});

  final BookModel book;
  final bool removing;
  final progress = RxnDouble();
  final _cancel = CancelToken();

  void cancel() => _cancel.cancel();
}

class OfflineBooksService extends GetxService {
  OfflineBooksService(this._auth);

  static bool get supported => OfflineTeachingsService.supported;

  final AuthService _auth;
  final _store = OfflineBookStore();
  final _http = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  final _owner = RxnString();
  final _entries = <String, DownloadedBook>{}.obs;
  final _tasks = <String, BookDownloadTask>{}.obs;
  final _workers = <Worker>[];
  final loading = false.obs;
  final loadFailed = false.obs;
  Future<void> _ready = Future.value();
  int _revision = 0;

  String? get owner => _owner.value;
  Future<void> forgetAccount(String uid) => _store.forgetAccount(uid);
  DownloadedBook? entry(String id) => _entries[id];
  BookDownloadTask? task(String id) => _tasks[id];
  List<DownloadedBook> get entries =>
      _entries.values.toList()..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  List<BookDownloadTask> get tasks => _tasks.values.toList();
  Worker watchOwner(void Function(String?) callback) => ever(_owner, callback);

  @override
  void onInit() {
    super.onInit();
    _workers.add(ever(_auth.isLoggedIn, (_) => _syncAccount()));
    _workers.add(ever(_auth.userProfile, (_) => _syncAccount()));
    _syncAccount();
  }

  void _syncAccount() {
    final uid = _auth.signedInUserId;
    if (uid == owner) return;
    _revision++;
    for (final task in _tasks.values) {
      task.cancel();
    }
    _tasks.clear();
    _entries.clear();
    _owner.value = uid;
    loadFailed.value = false;
    loading.value = uid != null;
    _ready = uid == null
        ? Future.value()
        : _restore((uid: uid, revision: _revision));
  }

  _Session _session() {
    _syncAccount();
    final uid = owner;
    if (uid == null) throw const BookAccessException('signInToContinue');
    return (uid: uid, revision: _revision);
  }

  bool _isCurrent(_Session session) =>
      !isClosed &&
      session.revision == _revision &&
      session.uid == _auth.signedInUserId;

  void _check(_Session session, [CancelToken? cancel]) {
    if (cancel?.cancelError case final error?) throw error;
    if (!_isCurrent(session)) {
      throw const BookAccessException('signInToContinue');
    }
  }

  Future<void> _restore(_Session session) async {
    try {
      final saved = await _store.load(session.uid);
      if (_isCurrent(session)) {
        _entries.assignAll({for (final item in saved) item.book.id: item});
      }
    } catch (_) {
      if (_isCurrent(session)) loadFailed.value = true;
    } finally {
      if (_isCurrent(session)) loading.value = false;
    }
  }

  void retryLoad() {
    if (owner == null || loading.value || _tasks.isNotEmpty) return;
    final session = _session();
    loading.value = true;
    loadFailed.value = false;
    _ready = _restore(session);
  }

  Future<bool> download(BookModel book) async {
    final session = _session();
    final id = book.id;
    if (task(id) != null) return false;
    final transfer = BookDownloadTask(book);
    _tasks[id] = transfer;
    void checkAccess() => _check(session, transfer._cancel);
    try {
      await _ready;
      checkAccess();
      if (entry(id) != null) return false;
      final saved = await _store.save(
        uid: session.uid,
        book: book,
        pdf: _pdf(
          id,
          session,
          transfer._cancel,
          onProgress: (value) => transfer.progress.value = value,
        ),
        checkAccess: checkAccess,
      );
      checkAccess();
      _entries[id] = saved;
      return true;
    } on DioException catch (error) {
      if (!CancelToken.isCancel(error)) rethrow;
      return false;
    } finally {
      if (identical(task(id), transfer)) _tasks.remove(id);
    }
  }

  Future<void> remove(String id) async {
    final session = _session();
    final saved = entry(id);
    if (saved == null || task(id) != null) return;
    final transfer = BookDownloadTask(saved.book, removing: true);
    _tasks[id] = transfer;
    try {
      await _store.remove(session.uid, id);
      if (_isCurrent(session)) _entries.remove(id);
    } finally {
      if (identical(task(id), transfer)) _tasks.remove(id);
    }
  }

  Future<Uint8List> read(String id, CancelToken cancel) async {
    final session = _session();
    await _ready;
    _check(session, cancel);
    final saved = entry(id);
    if (saved != null) {
      void checkAccess() {
        _check(session, cancel);
        if (!identical(entry(id), saved) || task(id)?.removing == true) {
          throw const BookAccessException('bookPdfUnavailable');
        }
      }

      try {
        return await _store.read(session.uid, id, checkAccess);
      } on BookAccessException {
        rethrow;
      } on DioException {
        rethrow;
      } catch (_) {
        throw const BookAccessException('offlineBookDamaged');
      }
    }

    final bytes = BytesBuilder(copy: false);
    await for (final chunk in _pdf(id, session, cancel)) {
      bytes.add(chunk);
    }
    _check(session, cancel);
    return bytes.takeBytes();
  }

  Stream<Uint8List> _pdf(
    String id,
    _Session session,
    CancelToken cancel, {
    void Function(double)? onProgress,
  }) async* {
    final api = ApiConstants.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final url = Uri.parse('$api/books/${Uri.encodeComponent(id)}/content');
    if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty) {
      throw const BookAccessException('bookPdfUnavailable');
    }
    Future<Response<ResponseBody>> request({bool refresh = false}) async {
      _check(session, cancel);
      final token = await _auth.tokenForUser(
        session.uid,
        forceRefresh: refresh,
      );
      _check(session, cancel);
      return _http.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(
          followRedirects: false,
          responseType: ResponseType.stream,
          receiveDataWhenStatusError: false,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/pdf',
            'Accept-Encoding': 'identity',
          },
        ),
      );
    }

    Response<ResponseBody> response;
    try {
      try {
        response = await request();
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
        response = await request(refresh: true);
      }
    } on DioException catch (error) {
      switch (error.response?.statusCode) {
        case 401:
          throw const BookAccessException('signInToContinue');
        case 403:
          throw const BookAccessException('bookPurchaseRequired');
        case 404:
          throw const BookAccessException('bookPdfUnavailable');
        default:
          rethrow;
      }
    }

    final type = response.headers.value('content-type')?.split(';').first;
    final total = int.tryParse(response.headers.value('content-length') ?? '');
    final body = response.data;
    if (type != 'application/pdf' ||
        body == null ||
        (total != null && (total <= 0 || total > maxBookPdfBytes))) {
      if (body != null) await body.stream.listen(null).cancel();
      throw const BookAccessException('bookPdfUnavailable');
    }

    var size = 0;
    // Allow a PDF header anywhere in the first 1024 bytes, as readers do.
    final prefix = BytesBuilder();
    var foundHeader = false;
    await for (final chunk in body.stream) {
      _check(session, cancel);
      size += chunk.length;
      if (size > maxBookPdfBytes || (total != null && size > total)) {
        throw const BookAccessException('bookPdfUnavailable');
      }
      if (!foundHeader) {
        prefix.add(chunk.take(1024 - prefix.length).toList());
        foundHeader = latin1.decode(prefix.toBytes()).contains('%PDF-');
        if (!foundHeader && prefix.length == 1024) {
          throw const BookAccessException('bookPdfUnavailable');
        }
      }
      if (total != null) onProgress?.call(size / total);
      yield chunk;
    }
    if (!foundHeader || (total != null && size != total)) {
      throw const BookAccessException('bookPdfUnavailable');
    }
  }

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    for (final task in _tasks.values) {
      task.cancel();
    }
    _http.close(force: true);
    super.onClose();
  }
}
