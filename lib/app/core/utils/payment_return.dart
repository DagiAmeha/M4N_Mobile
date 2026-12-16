import '../../data/api_constants.dart';
import 'website_checkout.dart';

String? bookPaymentReference(String value) {
  final url = Uri.tryParse(value);
  final api = Uri.parse(ApiConstants.baseUrl);
  final basePath = api.path.replaceFirst(RegExp(r'/+$'), '');
  final prefix = '$basePath/payments/book/verify/';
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
  return RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(reference) ? reference : null;
}

/// Only the final return page can finish the embedded checkout.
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
  if (!trusted) return null;
  final fragment = Uri.tryParse(url.fragment);
  final isFragment = fragment?.path == '/payment-result';
  if (url.path != '/payment-result' && !isFragment) return null;
  final status = (isFragment
      ? fragment!.queryParameters
      : url.queryParameters)['status'];
  return ['success', 'failed', 'pending'].contains(status) ? status : null;
}
