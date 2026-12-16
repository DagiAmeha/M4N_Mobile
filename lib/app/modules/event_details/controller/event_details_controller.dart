import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:church_app/app/widgets/app_feedback.dart';
import '../../events/controllers/events_controller.dart';
import '../../../data/models/event_model.dart';
import '../../../data/services/events_repository.dart';
import '../../../routes/app_routes.dart';

class EventDetailsController extends GetxController {
  final _repo = Get.find<EventsRepository>();
  EventDetailsController([this.event]);
  EventModel? event;

  final isRegistered = false.obs;
  final isFull = false.obs;
  final isLoading = false.obs;
  final registrationError = RxnString();

  @override
  void onInit() {
    super.onInit();
    if ((event ?? Get.arguments) is EventModel) {
      event ??= Get.arguments;
      isRegistered.value = event!.isUserRegistered;
      isFull.value = event!.isFull;
      syncRegistrationStatus();
    }
  }

  Future<void> syncRegistrationStatus() async {
    final current = event;
    if (current == null) return;
    isLoading.value = true;
    registrationError.value = null;
    try {
      final joinedIds = await _repo.getMyJoinedEventIds();
      isRegistered.value = joinedIds.contains(current.id);
      current.isUserRegistered = isRegistered.value;
    } catch (_) {
      registrationError.value = 'Unable to check your registration.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> toggleRegistration() async {
    final current = event;
    if (current == null || isLoading.value || registrationError.value != null) {
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Get.toNamed(Routes.SIGN_IN);
      return;
    }

    final join = !isRegistered.value;
    isLoading.value = true;
    try {
      if (join) {
        await user.reload();
        if (FirebaseAuth.instance.currentUser?.emailVerified != true) {
          showAppFeedback(
            'Verify Email',
            'Please verify your email before registering for events.',
            type: AppFeedbackType.warning,
          );
          Get.toNamed(Routes.VERIFY_EMAIL);
          return;
        }
      }

      final full = await _repo.setRegistration(current.id, join: join);
      if (full != null) isFull.value = full;
      isRegistered.value = join;
      current.isUserRegistered = join;
      if (Get.isRegistered<EventsController>()) {
        Get.find<EventsController>().fetchEvents();
      }
      showAppFeedback('Success', join ? 'Joined!' : 'Unregistered');
    } on EventRegistrationError catch (error) {
      showAppFeedback('Registration', error.message);
      await syncRegistrationStatus();
    } catch (_) {
      showAppFeedback('Registration', 'Unable to update registration.');
      await syncRegistrationStatus();
    } finally {
      isLoading.value = false;
    }
  }

  String get formattedFullDate {
    if (event == null) return '';
    return event!.scheduleText;
  }
}
