import '../widgets/tab_shell.dart';
import 'package:church_app/app/modules/donations/bindings/donation_binding.dart';
import 'package:church_app/app/modules/donations/views/donation_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:church_app/app/data/services/auth_service.dart';

// 1. Auth Imports (Ensure paths are correct)
import '../modules/auth/bindings/auth_binding.dart';
import '../modules/auth/views/responsive_sign_in_view.dart';
import '../modules/auth/views/responsive_sign_up_view.dart';
import '../modules/auth/views/delete_account_view.dart';

// 2. Mobile Module Imports
import '../modules/home/bindings/home_binding.dart';
import '../modules/home/view/notifications_view.dart';
import '../modules/sermon/bindings/sermons_binding.dart';
import '../data/models/sermon_model.dart';
import '../modules/sermon/views/downloads_view.dart';
import '../data/services/offline_teachings_service.dart';
import '../modules/store/bindings/store_binding.dart';
import '../modules/events/bindings/events_binding.dart';
import '../modules/event_details/bindings/event_details_binding.dart';
import '../modules/event_details/views/event_details_view.dart';
import '../modules/testimonies/bindings/testimonies_binding.dart';
import '../modules/testimonies/views/testimonies_view.dart';
import '../modules/store/views/book_reader_view.dart';
import '../modules/store/views/payment_result_view.dart';
import '../modules/store/views/payment_return_view.dart';
import '../modules/store/views/store_view.dart';
import '../modules/store/controllers/store_controller.dart';
import '../core/utils/website_checkout.dart';
import '../modules/profile/bindings/profile_binding.dart';
import '../modules/profile/controllers/payment_history_controller.dart';
import '../modules/profile/controllers/views/payment_history_view.dart';

// 3. Web Module Imports

import 'app_routes.dart';

class AuthGuard extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final auth = Get.find<AuthService>();
    if (!auth.isLoggedIn.value) {
      final next = paymentSignInDestination(route);
      if (next != null) auth.postSignInRoute = next;
      return RouteSettings(name: signedOutRouteFor(next));
    }
    return null;
  }
}

class RetiredVerificationRoute extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) => RouteSettings(
    name: Get.find<AuthService>().isLoggedIn.value
        ? Routes.HOME
        : Routes.SIGN_IN,
  );
}

class MobilePaymentRouteGuard extends GetMiddleware {
  MobilePaymentRouteGuard() : super(priority: 1);

  @override
  RouteSettings? redirect(String? route) => kIsWeb
      ? null
      : RouteSettings(
          name: paymentAccountRoute(
            Uri.tryParse(route ?? '')?.queryParameters['type'],
          ),
        );
}

class AppPages {
  static List<Bindings> tabBindings() => [
    HomeBinding(),
    SermonsBinding(),
    StoreBinding(),
    EventsBinding(),
    ProfileBinding(),
    TestimoniesBinding(),
  ];
  static final routes = [
    GetPage(name: Routes.deleteAccount, page: () => const DeleteAccountView()),
    if (kIsWeb)
      GetPage(
        name: Routes.PAYMENT_RETURN,
        page: () => const PaymentReturnView(),
      ),
    GetPage(
      name: Routes.PAYMENT_RESULT,
      page: () => kIsWeb ? const PaymentResultView() : const SizedBox.shrink(),
      middlewares: [AuthGuard(), if (!kIsWeb) MobilePaymentRouteGuard()],
    ),
    if (!kIsWeb)
      GetPage(
        name: Routes.PAYMENT_COMPLETE,
        page: () => const SizedBox.shrink(),
        middlewares: [AuthGuard(), MobilePaymentRouteGuard()],
      ),
    if (kIsWeb)
      GetPage(
        name: Routes.BOOK_CHECKOUT,
        page: () => BookCheckoutView(
          bookId: checkoutItemId(Get.parameters['book']),
          controller: Get.find<StoreController>(),
        ),
        binding: StoreBinding(),
        middlewares: [AuthGuard()],
      ),
    // Auth
    GetPage(
      name: Routes.SIGN_IN,
      page: () => const ResponsiveSignInView(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.SIGN_UP,
      page: () => const ResponsiveSignUpView(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: Routes.VERIFY_EMAIL,
      page: () => const SizedBox.shrink(),
      middlewares: [RetiredVerificationRoute()],
    ),

    // Mobile
    GetPage(
      name: Routes.HOME,
      page: () => const TabShell(),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
      transition: kIsWeb ? Transition.noTransition : Transition.rightToLeft,
    ),
    GetPage(
      name: Routes.SERMON_DETAILS,
      page: () {
        final teaching = Get.arguments;
        return TabShell(
          initial: 1,
          initialTeaching: teaching is SermonModel ? teaching : null,
        );
      },
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
    ),
    if (OfflineTeachingsService.supported)
      GetPage(
        name: Routes.downloads,
        page: () => const DownloadsView(),
        middlewares: [AuthGuard()],
      ),
    GetPage(
      name: Routes.SUBSCRIPTIONS,
      // Retire saved membership links without displaying a checkout or plans.
      page: () => const TabShell(initial: 1),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
      transition: kIsWeb ? Transition.noTransition : Transition.rightToLeft,
    ),
    GetPage(
      name: Routes.SERMONS,
      page: () => const TabShell(initial: 1),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.STORE,
      page: () => TabShell(
        initial: 2,
        showLibrary: !kIsWeb && Get.parameters['library'] == '1',
      ),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.DONATIONS,
      page: () => const DonationView(),
      binding: DonationBinding(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.EVENTS,
      page: () => const TabShell(initial: 3),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.EVENT_DETAILS,
      page: () => const EventDetailsView(),
      binding: EventDetailsBinding(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.TESTIMONIES,
      page: () => const TestimoniesView(),
      binding: TestimoniesBinding(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.PROFILE,
      page: () => const TabShell(initial: 4),
      bindings: tabBindings(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.NOTIFICATIONS,
      page: () => const NotificationsView(),
      middlewares: [AuthGuard()],
    ),
    GetPage(
      name: Routes.PAYMENT_HISTORY,
      page: () => const PaymentHistoryView(),
      middlewares: [AuthGuard()],
      binding: BindingsBuilder(() {
        Get.lazyPut<PaymentHistoryController>(() => PaymentHistoryController());
      }),
    ),
    if (!kIsWeb)
      GetPage(
        name: Routes.BOOK_READER,
        page: () {
          final arguments = Get.arguments;
          return BookReaderView(bookId: arguments is String ? arguments : null);
        },
        middlewares: [AuthGuard()],
      ),
  ];
}
