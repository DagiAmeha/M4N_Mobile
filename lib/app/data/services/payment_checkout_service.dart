import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils/payment_return.dart';

/// Opens the server-created Chapa URL without transferring app credentials.
class PaymentCheckoutService {
  PaymentCheckoutService({Future<bool> Function(Uri, LaunchMode)? launcher})
    : _launcher = launcher ?? _launch;

  final Future<bool> Function(Uri, LaunchMode) _launcher;

  static Future<bool> _launch(Uri url, LaunchMode mode) =>
      launchUrl(url, mode: mode, webOnlyWindowName: '_self');

  Future<void> open(Uri url, {required String type}) async {
    if (!kIsWeb) {
      throw StateError('Purchases and donations are available on our website.');
    }
    if (url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        !const ['book', 'donation'].contains(type)) {
      throw StateError('Payment checkout is unavailable.');
    }
    if (!await _launcher(url, LaunchMode.platformDefault)) {
      throw StateError('Could not open payment checkout.');
    }
  }

  Future<PaymentCheckoutResult?> verify(String type, String reference) async {
    final verifier = paymentVerificationUri(type, reference);
    final client = Dio(
      BaseOptions(connectTimeout: const Duration(seconds: 15)),
    );
    try {
      final response = await client.get<String>(
        verifier.toString(),
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status == 302 || status == 303,
          sendTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      final result = paymentCheckoutResult(
        response.headers.value('location') ?? '',
      );
      return result?.type == type && result?.reference == reference
          ? result
          : null;
    } on DioException {
      return null;
    } finally {
      client.close();
    }
  }
}

PaymentCheckoutService usePaymentCheckout() =>
    Get.isRegistered<PaymentCheckoutService>()
    ? Get.find<PaymentCheckoutService>()
    : Get.put(PaymentCheckoutService());
