import 'package:dio/dio.dart' show Dio, DioException, Options;
import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import '../api_constants.dart';

class BooksService extends GetConnect {
  @override
  void onInit() {
    httpClient.baseUrl = ApiConstants.baseUrl;
    httpClient.timeout = const Duration(seconds: 30);
    httpClient.defaultContentType = 'application/json';
    httpClient.sendContentLength = !kIsWeb;
    super.onInit();
  }

  // GET /api/books (Public)
  Future<Response> getAllBooks() => get("/books");

  // GET /api/purchase/library (Protected)
  Future<Response> getLibrary(String token) =>
      get("/purchase/library", headers: {'Authorization': 'Bearer $token'});

  // POST /api/books/:id/buy (Protected)
  Future<Response> initializePayment(String bookId, String token) => post(
    "/books/$bookId/buy",
    <String, dynamic>{},
    headers: {'Authorization': 'Bearer $token'},
  );

  // Native checkout reads the verifier's redirect without loading the web app.
  Future<String?> verifyPayment(String reference) async {
    final client = Dio();
    try {
      final base = ApiConstants.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final res = await client.get<String>(
        '$base/payments/book/verify/${Uri.encodeComponent(reference)}',
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status == 302 || status == 303,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final location = Uri.tryParse(res.headers.value('location') ?? '');
      final fragment = Uri.tryParse(location?.fragment ?? '');
      final query = fragment?.path == '/payment-result'
          ? fragment?.queryParameters
          : location?.queryParameters;
      if (query?['type'] != 'book' || query?['reference'] != reference) {
        return null;
      }
      final status = query?['status'];
      return ['success', 'pending', 'failed'].contains(status) ? status : null;
    } on DioException {
      return null;
    } finally {
      client.close();
    }
  }

  // GET /api/books/{id}/read (Protected - Returns Signed URL)
  Future<Response> getReadUrl(String id, String token) =>
      get("/books/$id/read", headers: {'Authorization': 'Bearer $token'});
}
