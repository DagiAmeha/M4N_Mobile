import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../routes/app_routes.dart';

const websitePortalUrl = String.fromEnvironment(
  'WEB_PORTAL_URL',
  defaultValue: 'https://mfni.church/portal/',
);

bool get isGooglePlayBuild =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    const bool.fromEnvironment('PLAY_STORE_BUILD', defaultValue: kReleaseMode);

// The mobile app provides website instructions and consumes owned content.
bool get nativeWebsiteCheckoutEnabled => false;

Uri websiteCheckoutUrl({String? bookId, String? planId}) =>
    Uri.parse(websitePortalUrl).replace(
      fragment: bookId == null
          ? subscriptionPlansRoute(planId)
          : bookCheckoutRoute(bookId),
    );

Future<bool> openWebsiteCheckout({String? bookId, String? planId}) =>
    nativeWebsiteCheckoutEnabled
    ? launchUrl(
        websiteCheckoutUrl(bookId: bookId, planId: planId),
        mode: LaunchMode.externalApplication,
      )
    : Future.value(false);

String bookCheckoutRoute(String bookId) => Uri(
  path: Routes.BOOK_CHECKOUT,
  queryParameters: {'book': bookId},
).toString();

String? checkoutItemId(String? id) =>
    id != null && RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(id) ? id : null;

String subscriptionPlansRoute(String? planId) {
  final id = checkoutItemId(planId);
  return id == null
      ? Routes.SUBSCRIPTIONS
      : Uri(
          path: Routes.SUBSCRIPTIONS,
          queryParameters: {'plan': id},
        ).toString();
}

String paymentAccountRoute(String? type) => switch (type) {
  'book' => '${Routes.STORE}?library=1',
  _ => Routes.PAYMENT_HISTORY,
};

Map<String, String> paymentResultParameters(Map<String, String?> parameters) =>
    {
      if (const ['book', 'donation'].contains(parameters['type']))
        'type': parameters['type']!,
      if (const ['success', 'failed', 'pending'].contains(parameters['status']))
        'status': parameters['status']!,
      if (parameters['reference'] != null &&
          RegExp(r'^[a-zA-Z0-9_-]{1,200}$').hasMatch(parameters['reference']!))
        'reference': parameters['reference']!,
    };

Map<String, String> _appReturnParameters(
  String type,
  String? reference,
  String? status,
) {
  if (!const ['book', 'donation'].contains(type)) {
    throw ArgumentError.value(type, 'type', 'Unsupported payment type');
  }
  return paymentResultParameters({
    'type': type,
    'reference': reference,
    'status': status,
  });
}

Uri paymentAppLink(String type, {String? reference, String? status}) =>
    Uri.https(
      'app.mfni.church',
      Routes.PAYMENT_COMPLETE,
      _appReturnParameters(type, reference, status),
    );

Uri paymentAppSchemeLink(String type, {String? reference, String? status}) =>
    Uri(
      scheme: 'mfni',
      host: 'app',
      path: Routes.PAYMENT_COMPLETE,
      queryParameters: _appReturnParameters(type, reference, status),
    );

String paymentHandoffRoute(String resultRoute) {
  final route = Uri.tryParse(resultRoute);
  final parameters = paymentResultParameters(route?.queryParameters ?? {});
  return Uri(
    path: Routes.PAYMENT_RETURN,
    queryParameters: parameters.isEmpty ? null : parameters,
  ).toString();
}

Uri browserPaymentAppLink(
  String type, {
  String? reference,
  String? status,
  TargetPlatform? platform,
}) {
  final native = paymentAppSchemeLink(
    type,
    reference: reference,
    status: status,
  );
  switch (platform ?? defaultTargetPlatform) {
    case TargetPlatform.android:
      final fallback = Uri.parse(websitePortalUrl).replace(
        fragment: Uri(
          path: Routes.PAYMENT_RETURN,
          queryParameters: {...native.queryParameters, 'app': 'unavailable'},
        ).toString(),
      );
      const package = String.fromEnvironment(
        'ANDROID_APP_PACKAGE',
        defaultValue: 'church.mfni.app',
      );
      return Uri.parse(
        'intent://app${native.path}?${native.query}'
        '#Intent;scheme=mfni;package=$package;'
        'S.browser_fallback_url=${Uri.encodeComponent(fallback.toString())};end',
      );
    case TargetPlatform.iOS:
      return native;
    default:
      return paymentAppLink(type, reference: reference, status: status);
  }
}

String? paymentSignInDestination(String? value) {
  final route = value == null ? null : Uri.tryParse(value);
  if (route == null ||
      route.hasScheme ||
      route.hasAuthority ||
      route.hasFragment) {
    return null;
  }
  if (route.path == Routes.BOOK_CHECKOUT) {
    final id = checkoutItemId(route.queryParameters['book']);
    return id == null ? null : bookCheckoutRoute(id);
  }
  if (route.path == Routes.DONATIONS) return Routes.DONATIONS;
  if (route.path == Routes.SUBSCRIPTIONS) {
    return Routes.SERMONS;
  }
  if (route.path == Routes.PAYMENT_RESULT) {
    final parameters = paymentResultParameters(route.queryParameters);
    return Uri(
      path: Routes.PAYMENT_RESULT,
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
  }
  if (const {
    Routes.HOME,
    Routes.SERMONS,
    Routes.STORE,
    Routes.PROFILE,
    Routes.EVENTS,
    Routes.TESTIMONIES,
    Routes.NOTIFICATIONS,
    Routes.PAYMENT_HISTORY,
    Routes.downloads,
  }.contains(route.path)) {
    if (route.path == Routes.STORE &&
        !kIsWeb &&
        route.queryParameters['library'] == '1') {
      return paymentAccountRoute('book');
    }
    return route.path;
  }
  if (route.path == Routes.PAYMENT_COMPLETE) {
    final parameters = paymentResultParameters(route.queryParameters);
    if (parameters.length == 3) {
      return Uri(
        path: Routes.PAYMENT_RESULT,
        queryParameters: parameters,
      ).toString();
    }
    final type = route.queryParameters['type'];
    return const ['book', 'donation'].contains(type)
        ? paymentAccountRoute(type)
        : Routes.HOME;
  }
  if (route.path == Routes.EVENT_DETAILS) return Routes.EVENTS;
  if (route.path == Routes.SERMON_DETAILS) return Routes.SERMONS;
  return null;
}

String signInRouteFor(String? destination) {
  final next = paymentSignInDestination(destination);
  return next == null
      ? Routes.SIGN_IN
      : Uri(path: Routes.SIGN_IN, queryParameters: {'next': next}).toString();
}

String signedOutRouteFor(String? destination, {bool isWeb = kIsWeb}) {
  final next = paymentSignInDestination(destination);
  if (isWeb && next != null) {
    final route = Uri.parse(next);
    if (route.path == Routes.PAYMENT_RESULT &&
        paymentResultParameters(route.queryParameters).length == 3) {
      return paymentHandoffRoute(next);
    }
  }
  return signInRouteFor(next);
}
