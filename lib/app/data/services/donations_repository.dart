import 'package:get/get.dart';
import 'package:flutter/foundation.dart';

import '../api_constants.dart';
import 'auth_service.dart';

class DonationCheckoutException implements Exception {
  const DonationCheckoutException(this.message);
  final String message;
}

class DonationsRepository extends GetConnect {
  final _auth = Get.find<AuthService>();

  @override
  void onInit() {
    httpClient.baseUrl = ApiConstants.baseUrl;
    httpClient.timeout = const Duration(seconds: 25);
    httpClient.sendContentLength = !kIsWeb;
    super.onInit();
  }

  Future<Uri> initializeDonation({
    required String uid,
    required double amount,
    required String message,
  }) async {
    Future<Response<dynamic>> initialize({bool refresh = false}) async {
      final token = await _auth.tokenForUser(uid, forceRefresh: refresh);
      return post(
        '/donations/initialize',
        {'amount': amount, if (message.isNotEmpty) 'message': message},
        headers: {'Authorization': 'Bearer $token'},
      );
    }

    var response = await initialize();
    if (response.statusCode == 401) response = await initialize(refresh: true);
    final body = response.body;
    if (!response.isOk) {
      final message = body is Map ? body['message'] : null;
      throw DonationCheckoutException(
        response.statusCode == 401
            ? 'Sign in again to give.'
            : message is String && message.isNotEmpty
            ? message
            : 'Couldn’t start checkout. Try again.',
      );
    }
    final url = Uri.tryParse(body is Map ? '${body['checkoutUrl'] ?? ''}' : '');
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      throw const DonationCheckoutException('Payment checkout is unavailable.');
    }
    return url;
  }
}
