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

bool get nativeWebsiteCheckoutEnabled =>
    !kIsWeb &&
    !isGooglePlayBuild &&
    const bool.fromEnvironment(
      'ENABLE_NATIVE_WEB_CHECKOUT',
      defaultValue: kDebugMode,
    ) &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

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
  'subscription' => Routes.SUBSCRIPTIONS,
  _ => Routes.PAYMENT_HISTORY,
};

Uri paymentAppLink(String type) =>
    Uri.https('app.mfni.church', Routes.PAYMENT_COMPLETE, {'type': type});

String? paymentSignInDestination(String? value) {
  final route = value == null ? null : Uri.tryParse(value);
  if (route == null ||
      route.hasScheme ||
      route.hasAuthority ||
      route.hasFragment) {
    return null;
  }
  if (kIsWeb && route.path == Routes.BOOK_CHECKOUT) {
    final id = checkoutItemId(route.queryParameters['book']);
    return id == null ? null : bookCheckoutRoute(id);
  }
  if (kIsWeb && route.path == Routes.DONATIONS) return Routes.DONATIONS;
  if (route.path == Routes.SUBSCRIPTIONS) {
    return subscriptionPlansRoute(route.queryParameters['plan']);
  }
  if (route.path == Routes.PAYMENT_HISTORY) return route.path;
  if (!kIsWeb &&
      route.path == Routes.STORE &&
      route.queryParameters['library'] == '1') {
    return paymentAccountRoute('book');
  }
  return null;
}

String signInRouteFor(String? destination) {
  final next = paymentSignInDestination(destination);
  return next == null
      ? Routes.SIGN_IN
      : Uri(path: Routes.SIGN_IN, queryParameters: {'next': next}).toString();
}
