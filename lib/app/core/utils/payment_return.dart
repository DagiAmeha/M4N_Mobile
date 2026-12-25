import '../../data/api_constants.dart';
import 'website_checkout.dart';

String? bookPaymentReference(String value) {
  return paymentVerificationReference(value, 'book');
}

String? paymentVerificationReference(String value, String type) {
  if (!const ['book', 'donation'].contains(type)) return null;
  final url = Uri.tryParse(value);
  final api = Uri.parse(ApiConstants.baseUrl);
  final basePath = api.path.replaceFirst(RegExp(r'/+$'), '');
  final prefix = type == 'donation'
      ? '$basePath/donations/verify/'
      : '$basePath/payments/book/verify/';
  if (url == null ||
      !url.hasAuthority ||
      url.scheme != api.scheme ||
      url.host != api.host ||
      url.port != api.port ||
      url.userInfo.isNotEmpty ||
      !url.path.startsWith(prefix)) {
    return null;
  }
  final reference = url.path.substring(prefix.length);
  return validPaymentReference(reference) ? reference : null;
}

bool validPaymentReference(String? reference) =>
    reference != null && RegExp(r'^[a-zA-Z0-9_-]{1,200}$').hasMatch(reference);

Uri paymentVerificationUri(String type, String reference) {
  if (!const ['book', 'donation'].contains(type) ||
      !validPaymentReference(reference)) {
    throw ArgumentError('Invalid payment reference');
  }
  final base = ApiConstants.baseUrl.replaceFirst(RegExp(r'/+$'), '');
  return Uri.parse(
    type == 'donation'
        ? '$base/donations/verify/$reference'
        : '$base/payments/book/verify/$reference',
  );
}

class PaymentCheckoutResult {
  const PaymentCheckoutResult({
    required this.type,
    required this.reference,
    required this.status,
  });

  final String type;
  final String reference;
  final String status;

  static PaymentCheckoutResult? fromParameters(
    Map<String, String?> parameters,
  ) {
    final safe = paymentResultParameters(parameters);
    if (safe.length != 3) return null;
    return PaymentCheckoutResult(
      type: safe['type']!,
      reference: safe['reference']!,
      status: safe['status']!,
    );
  }

  String get route => Uri(
    path: '/payment-result',
    queryParameters: {'type': type, 'reference': reference, 'status': status},
  ).toString();
}

/// Accept payment status hints only from the configured return pages.
String? paymentReturnStatus(String value) {
  final url = Uri.tryParse(value);
  if (url == null ||
      !['http', 'https'].contains(url.scheme) ||
      !url.hasAuthority) {
    return null;
  }
  final configured = Uri.parse(
    const String.fromEnvironment(
      'PAYMENT_RETURN_URL',
      defaultValue: '$websitePortalUrl#/payment-result',
    ),
  );
  final api = Uri.parse(ApiConstants.baseUrl);
  final trusted = [configured.origin, api.origin].contains(url.origin);
  if (!trusted || url.userInfo.isNotEmpty) return null;
  final fragment = Uri.tryParse(url.fragment);
  final isFragment = fragment?.path == '/payment-result';
  if (isFragment) {
    if (url.path != configured.path && url.path != '/' && url.path.isNotEmpty) {
      return null;
    }
  } else if (url.path != '/payment-result') {
    return null;
  }
  final status = (isFragment
      ? fragment!.queryParameters
      : url.queryParameters)['status'];
  return ['success', 'failed', 'pending'].contains(status) ? status : null;
}

PaymentCheckoutResult? paymentCheckoutResult(String value) {
  final status = paymentReturnStatus(value);
  if (status == null) return null;
  final url = Uri.parse(value);
  final fragment = Uri.tryParse(url.fragment);
  final query = fragment?.path == '/payment-result'
      ? fragment!.queryParameters
      : url.queryParameters;
  final type = query['type'];
  final reference = query['reference'];
  if (!const ['book', 'donation'].contains(type) ||
      !validPaymentReference(reference)) {
    return null;
  }
  return PaymentCheckoutResult(
    type: type!,
    reference: reference!,
    status: status,
  );
}
