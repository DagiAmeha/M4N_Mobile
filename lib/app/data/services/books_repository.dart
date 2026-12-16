import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../models/book_model.dart';
import 'books_service.dart';
import 'auth_service.dart';

class BooksRepository {
  final BooksService _service = Get.find<BooksService>();
  final AuthService _auth = Get.find<AuthService>();

  Future<List<BookModel>> getBooks() async {
    final response = await _service.getAllBooks();
    final catalog = _rows(response, 'Unable to load books.');
    final library = _auth.isLoggedIn.value
        ? await _getLibrary()
        : <BookModel>[];
    final books = <String, BookModel>{};
    for (final row in catalog.where((row) => row['isActive'] != false)) {
      final book = BookModel.fromJson(Map<String, dynamic>.from(row));
      books[book.id] = book..isPurchased = false;
    }
    for (final book in library) {
      books[book.id] = book;
    }
    return books.values.toList();
  }

  Future<List<BookModel>> _getLibrary() async {
    final response = await _authorized(_service.getLibrary);
    final rows = _rows(response, 'Unable to check your library.');
    return [
      for (final row in rows)
        if (row['book'] case final Map book)
          BookModel.fromJson(Map<String, dynamic>.from(book))
            ..isPurchased = true,
    ];
  }

  Future<BookModel?> getOwnedBook(String bookId) async =>
      (await _getLibrary()).firstWhereOrNull((book) => book.id == bookId);

  /// A null URL means the backend reports an existing purchase.
  Future<Uri?> startPayment(String bookId) async {
    final response = await _authorized(
      (token) => _service.initializePayment(bookId, token),
    );
    final body = response.body;
    if (response.statusCode == 409 && body is Map) {
      if (body['code'] == 'BOOK_ALREADY_OWNED' ||
          body['message'] == 'Book already purchased') {
        return null;
      }
      if (body['code'] == 'CHECKOUT_IN_PROGRESS') {
        throw Exception('checkoutInProgress'.tr);
      }
    }
    return _requiredUrl(response, 'checkoutUrl', 'Unable to start checkout.');
  }

  Future<String?> verifyPayment(String reference) =>
      _service.verifyPayment(reference);

  Future<String> getSecureReadLink(String bookId) async {
    final response = await _authorized(
      (token) => _service.getReadUrl(bookId, token),
    );
    return _requiredUrl(
      response,
      'fileUrl',
      'Unable to open this book.',
    ).toString();
  }

  Future<Response<dynamic>> _authorized(
    Future<Response<dynamic>> Function(String token) send,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    final profileUid =
        _auth.userProfile['firebaseUid'] ?? _auth.userProfile['id'];
    if (!_auth.isLoggedIn.value ||
        user == null ||
        (profileUid != null && profileUid != user.uid)) {
      throw Exception('Please sign in to access your books.');
    }
    Future<Response<dynamic>> request({bool refresh = false}) async {
      final token = await user.getIdToken(refresh);
      if (token == null ||
          token.isEmpty ||
          FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw Exception('Please sign in again to access your books.');
      }
      return send(token);
    }

    final response = await request();
    return response.statusCode == 401 ? request(refresh: true) : response;
  }

  List<Map> _rows(Response<dynamic> response, String fallback) {
    final body = response.body;
    if (!response.isOk || body is! Map || body['data'] is! List) {
      throw Exception(_message(body, fallback));
    }
    return (body['data'] as List).whereType<Map>().toList();
  }

  Uri _requiredUrl(Response<dynamic> response, String field, String fallback) {
    final body = response.body;
    final url = body is Map && body[field] is String
        ? Uri.tryParse(body[field] as String)
        : null;
    if (!response.isOk ||
        url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      throw Exception(_message(body, fallback));
    }
    return url;
  }

  String _message(dynamic body, String fallback) {
    final message = body is Map ? body['message'] : null;
    return message is String && message.isNotEmpty ? message : fallback;
  }
}
