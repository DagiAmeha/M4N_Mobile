import 'package:church_app/app/widgets/app_feedback.dart';
import '../../events/controllers/events_controller.dart';
import '../../testimonies/controllers/testimonies_controller.dart';
import '../../../widgets/main_bottom_nav.dart';
import '../../../widgets/detail_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../data/services/notification_service.dart';
import '../../sermon/controllers/sermons_controller.dart';
import '../controllers/home_controller.dart';
import '../widgets/home_dashboard.dart';
import '../../../data/services/entitlement_service.dart';
import '../../subscriptions/views/plans_sheet.dart';
import '../../donations/open_giving.dart';
import '../../../routes/app_routes.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  @override
  void initState() {
    super.initState();
    if (GetStorage().read<String>('pending_subscription_plan_id') != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showPlansSheet(context, source: 'sign_in_return');
      });
    }
  }

  final home = Get.find<HomeController>();
  final sermons = Get.find<SermonsController>();
  final notifications = Get.find<NotificationService>();

  final events = Get.find<EventsController>();
  final feed = Get.find<TestimoniesController>();
  @override
  Widget build(BuildContext context) => Obx(() {
    if (Get.isRegistered<EntitlementService>()) useEntitlement().value.value;
    final live = home.liveStream.value;
    return HomeDashboard(
      sermons: sermons.sermons.toList(),
      seriesFor: sermons.seriesFor,
      events: events.eventsList.toList(),
      testimonies: feed.testimonies.take(8).toList(),
      feedLoading: feed.isLoading.value,
      feedError: feed.error.value,
      feedRetry: feed.fetchTestimonies,
      eventsError: events.error.value,
      eventsRetry: events.fetchEvents,
      sermonError: sermons.error.value,
      sermonRetry: sermons.loadInitialData,
      onRefresh: () async {
        await Future.wait([
          feed.fetchTestimonies(),
          events.fetchEvents(),
          sermons.loadInitialData(),
          home.loadDashboard(),
          notifications.refreshInbox(),
        ]);
      },
      onSermon: (s) => openTeaching(context, sermons, s),
      onEvent: (event) => openEvent(context, event),
      onRoute: (route) {
        if (route == Routes.DONATIONS) {
          openGivingPage(context: context);
        } else {
          TabScope.go(context, route);
        }
      },
      onNotifications: notifications.openNotificationsInbox,
      unreadCount: notifications.unreadCount.value,
      loading: events.isLoading.value,
      sermonsLoading: sermons.isLoading.value,
      isLive: live.isLiveNow,
      onWatchLive: () async {
        final uri = live.watchUrl;
        if (uri == null) return;
        try {
          if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            showAppFeedback(
              'Live broadcast',
              'Unable to open the broadcast. Please try again.',
            );
          }
        } catch (_) {
          showAppFeedback(
            'Live broadcast',
            'Unable to open the broadcast. Please try again.',
          );
        }
      },
    );
  });
}
