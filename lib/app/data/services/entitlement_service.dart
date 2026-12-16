import 'dart:async';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/subscription_model.dart';
import 'auth_service.dart';
import 'subscription_repository.dart';

/// Shared, reactive access state. Only a successful server check grants access.
class EntitlementService extends GetxService {
  Timer? _pendingPoll;
  Timer? _expiryTimer;
  Worker? _sessionWorker;
  int _checkRevision = 0;
  final value = const Entitlement(active: false).obs;
  final checking = false.obs;
  final checkFailed = false.obs;
  Entitlement get current => value.value;
  bool get active =>
      current.active &&
      (current.expiresAt == null || current.expiresAt!.isAfter(DateTime.now()));

  @override
  void onInit() {
    super.onInit();
    _sessionWorker = ever<bool>(Get.find<AuthService>().isLoggedIn, (signedIn) {
      if (signedIn) {
        refresh();
        final pending = GetStorage().read<String>(
          'pending_subscription_tx_ref',
        );
        if (pending != null && pending.isNotEmpty) watchPendingPayment(pending);
      } else {
        _checkRevision++;
        _expiryTimer?.cancel();
        _pendingPoll?.cancel();
        value.value = const Entitlement(active: false);
        checking.value = false;
        checkFailed.value = false;
      }
    });
    if (Get.find<AuthService>().isLoggedIn.value) {
      final pending = GetStorage().read<String>('pending_subscription_tx_ref');
      if (pending != null && pending.isNotEmpty) watchPendingPayment(pending);
    }
  }

  Future<void> refresh() async {
    final auth = Get.find<AuthService>();
    final revision = ++_checkRevision;
    final account = auth.signedInUserId;
    if (account == null) {
      _expiryTimer?.cancel();
      value.value = const Entitlement(active: false);
      checking.value = false;
      checkFailed.value = false;
      return;
    }

    bool currentCheck() =>
        !isClosed &&
        revision == _checkRevision &&
        auth.signedInUserId == account;

    checking.value = true;
    checkFailed.value = false;
    try {
      final entitlement = await Get.find<SubscriptionRepository>()
          .getEntitlement();
      if (!currentCheck()) return;
      value.value = entitlement;
      if (entitlement.active) {
        GetStorage().remove('pending_subscription_tx_ref');
      }
      _expiryTimer?.cancel();
      final expiry = value.value.expiresAt;
      if (value.value.active && expiry != null) {
        _expiryTimer = Timer(
          expiry.difference(DateTime.now()) + const Duration(milliseconds: 50),
          () {
            refresh();
          },
        );
      }
    } catch (_) {
      if (!currentCheck()) return;
      value.value = const Entitlement(active: false);
      checkFailed.value = true;
    } finally {
      if (currentCheck()) checking.value = false;
    }
  }

  void watchPendingPayment(String reference) {
    _pendingPoll?.cancel();
    var attempts = 0;
    _pendingPoll = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (attempts++ >= 40 || active) {
        timer.cancel();
        return;
      }
      await Get.find<SubscriptionRepository>().triggerSubscriptionVerification(
        reference,
      );
      await refresh();
      if (active) timer.cancel();
    });
  }

  @override
  void onClose() {
    _sessionWorker?.dispose();
    _pendingPoll?.cancel();
    _expiryTimer?.cancel();
    super.onClose();
  }
}

EntitlementService useEntitlement() => Get.find<EntitlementService>();
