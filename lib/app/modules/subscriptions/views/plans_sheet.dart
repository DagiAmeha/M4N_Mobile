import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:get_storage/get_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../data/models/subscription_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/entitlement_service.dart';
import '../../../data/services/subscription_repository.dart';
import '../../../widgets/website_purchase_notice.dart';

enum _PaymentState { plans, processing, pending, success, failed }

/// Uses the app's existing backend checkout. The server must calculate the
/// actual expiry and authorize media; the date shown here is a preview.
abstract class PaymentProvider {
  Future<String> start(SubscriptionPlan plan, Map<String, dynamic> customer);
  Future<void> verify(String reference);
}

class BackendPaymentProvider implements PaymentProvider {
  BackendPaymentProvider(this.repository);
  final SubscriptionRepository repository;
  @override
  Future<String> start(SubscriptionPlan plan, Map<String, dynamic> customer) =>
      repository.initiateSubscription(plan.id, customer);
  @override
  Future<void> verify(String reference) async {
    if (reference.isNotEmpty) {
      await repository.triggerSubscriptionVerification(reference);
    }
  }
}

Future<void> showPlansSheet(
  BuildContext context, {
  String source = 'unknown',
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    useSafeArea: true,
    backgroundColor: Sanctuary.of(context).card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => PlansSheet(source: source),
  );
}

class PlansSheet extends StatefulWidget {
  const PlansSheet({
    super.key,
    required this.source,
    this.initialPlanId,
    this.onClose,
  });
  final String source;
  final String? initialPlanId;
  final VoidCallback? onClose;
  @override
  State<PlansSheet> createState() => _PlansSheetState();
}

class _PlansSheetState extends State<PlansSheet> {
  List<SubscriptionPlan> plans = [];
  SubscriptionPlan? selected;
  _PaymentState state = _PaymentState.plans;
  String? error;
  bool loading = true;
  Timer? poll;
  bool get _canCheckout => kIsWeb || nativeWebsiteCheckoutEnabled;

  void _close() {
    final onClose = widget.onClose;
    if (onClose == null) {
      Navigator.pop(context);
    } else {
      onClose();
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final loaded = (await Get.find<SubscriptionRepository>().getPlans())
          .toList();
      if (!mounted) return;
      loaded.sort((a, b) => a.durationDays.compareTo(b.durationDays));
      setState(() {
        plans = loaded;
        final requestedId = widget.initialPlanId;
        final pendingId = kIsWeb && requestedId == null
            ? GetStorage().read<String>('pending_subscription_plan_id')
            : null;
        selected = loaded.firstWhereOrNull(
          (p) => p.id == (requestedId ?? pendingId),
        );
        if (requestedId == null && loaded.isNotEmpty) {
          selected ??= loaded.last;
        } else if (requestedId != null &&
            selected == null &&
            loaded.isNotEmpty) {
          error = 'selectedPlanUnavailable'.tr;
        }
        if (pendingId != null) {
          GetStorage().remove('pending_subscription_plan_id');
        }
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'plansUnavailable'.tr;
        });
      }
    }
  }

  String _date(DateTime date) =>
      DateFormat.yMMMd(Intl.defaultLocale).format(date);
  String _money(num amount) => NumberFormat.decimalPattern().format(amount);
  String _price(SubscriptionPlan plan) =>
      '${_money(plan.price)} ${plan.currency}';
  String _duration(SubscriptionPlan plan) {
    if (plan.durationDays % 365 == 0) {
      final count = plan.durationDays ~/ 365;
      return (count == 1 ? 'year' : 'years').trParams({'count': '$count'});
    }
    if (plan.durationDays % 30 == 0) {
      final count = plan.durationDays ~/ 30;
      return (count == 1 ? 'month' : 'months').trParams({'count': '$count'});
    }
    return 'days'.trParams({'count': '${plan.durationDays}'});
  }

  bool _alreadySubscribed(SubscriptionPlan? plan) {
    final membership = useEntitlement();
    final entitlement = membership.current;
    return plan != null && membership.active && entitlement.planId == plan.id;
  }

  Future<void> _checkout() async {
    final plan = selected;
    if (!_canCheckout || plan == null || state == _PaymentState.processing) {
      return;
    }
    if (_alreadySubscribed(plan)) {
      setState(() => error = 'alreadySubscribedPlan'.tr);
      return;
    }
    if (!kIsWeb) {
      setState(() {
        state = _PaymentState.processing;
        error = null;
      });
      var opened = false;
      try {
        opened = await openWebsiteCheckout(planId: plan.id);
      } catch (_) {
        // Display a retryable error here if the browser cannot be opened.
      }
      if (!mounted) return;
      setState(() {
        state = _PaymentState.plans;
        error = opened ? null : 'websiteOpenFailed'.tr;
      });
      return;
    }
    final auth = Get.find<AuthService>();
    if (!auth.isLoggedIn.value) {
      final destination = subscriptionPlansRoute(plan.id);
      auth.postSignInRoute = destination;
      await Get.toNamed(signInRouteFor(destination));
      return;
    }
    setState(() {
      state = _PaymentState.processing;
      error = null;
    });
    try {
      final user = FirebaseAuth.instance.currentUser;
      final profile = auth.userProfile;
      final name = (profile['username'] ?? user?.displayName ?? '')
          .toString()
          .trim()
          .split(RegExp(r'\s+'));
      final customer = <String, dynamic>{
        'email': (profile['email'] ?? user?.email ?? '').toString(),
        'firstName': name.first,
        'lastName': name.length > 1 ? name.skip(1).join(' ') : '',
      };
      final provider = BackendPaymentProvider(
        Get.find<SubscriptionRepository>(),
      );
      final checkoutUrl = await provider.start(plan, customer);
      if (!mounted) return;
      final ref = Uri.tryParse(checkoutUrl)?.queryParameters['tx_ref'] ?? '';
      if (ref.isNotEmpty) {
        GetStorage().write('pending_subscription_tx_ref', ref);
      }
      final opened = await launchUrl(
        Uri.parse(checkoutUrl),
        webOnlyWindowName: '_self',
      );
      if (!opened) throw StateError('paymentUnavailable'.tr);
      if (mounted) setState(() => state = _PaymentState.pending);
      await provider.verify(ref);
      useEntitlement().watchPendingPayment(ref);
      _pollForAccess();
    } on SubscriptionCheckoutConflict catch (conflict) {
      if (mounted) {
        setState(() {
          error = conflict.message;
          state = _PaymentState.plans;
        });
      }
      if (conflict.code == 'PLAN_ALREADY_SUBSCRIBED') {
        unawaited(useEntitlement().refresh());
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          final message = e.toString().replaceFirst('Exception: ', '');
          error =
              message.startsWith('Account profile not found') ||
                  message.startsWith('This subscription plan') ||
                  message.startsWith('Payment service') ||
                  message.startsWith('Payment URL')
              ? message
              : 'paymentUnavailable'.tr;
          state = _PaymentState.failed;
        });
      }
      debugPrint('Checkout failed: $e');
    }
  }

  void _pollForAccess() {
    var attempts = 0;
    poll?.cancel();
    poll = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted || attempts++ >= 40) {
        timer.cancel();
        return;
      }
      await useEntitlement().refresh();
      if (useEntitlement().active && mounted) {
        timer.cancel();
        setState(() => state = _PaymentState.success);
      }
    });
  }

  Widget _planCard(Sanctuary t, SubscriptionPlan plan) {
    final chosen = _canCheckout && selected?.id == plan.id;
    final title = plan.name.isEmpty ? _duration(plan) : plan.name;
    final border = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: chosen ? t.gold : t.outline),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: chosen ? t.gold.withValues(alpha: .08) : t.input,
        shape: border,
        child: InkWell(
          customBorder: border,
          onTap: _canCheckout && state != _PaymentState.processing
              ? () => setState(() {
                  selected = plan;
                  error = null;
                })
              : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                if (_canCheckout) ...[
                  Icon(
                    chosen
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 21,
                    color: chosen ? t.goldText : t.secondary,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.subtitle(title)),
                      if (plan.name.isNotEmpty)
                        Text(_duration(plan), style: t.caption()),
                      if (plan.description.isNotEmpty)
                        Text(
                          plan.description,
                          style: t.caption(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                if (_canCheckout) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: Text(
                      _price(plan),
                      textAlign: TextAlign.end,
                      style: t.subtitle(_price(plan)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final plan = selected;
    final introduction = kIsWeb ? 'onePayment'.tr : null;
    final end = plan == null
        ? null
        : DateTime.now().add(Duration(days: plan.durationDays));
    return PopScope(
      canPop: state != _PaymentState.processing,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .88,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: t.tertiary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'close'.tr,
                onPressed: state == _PaymentState.processing ? null : _close,
                icon: const Icon(QuietIcons.x),
              ),
            ),
            Expanded(
              child:
                  state == _PaymentState.plans ||
                      state == _PaymentState.processing
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      children: [
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: t.gold.withValues(alpha: .15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              QuietIcons.crownFill,
                              color: t.goldText,
                              size: 32,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'membershipPlans'.tr,
                          textAlign: TextAlign.center,
                          style: t.heading('membershipPlans'.tr),
                        ),
                        if (introduction != null) ...[
                          const SizedBox(height: 8),
                          AppParagraph(
                            introduction,
                            style: t
                                .body(introduction)
                                .copyWith(color: t.secondary),
                          ),
                        ],
                        const SizedBox(height: 22),
                        for (final key in ['benefitAll', 'benefitNew'])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Icon(
                                  QuietIcons.check,
                                  color: t.goldText,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(key.tr)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                        if (loading)
                          const Center(child: CircularProgressIndicator())
                        else ...[
                          if (error != null &&
                              error != 'alreadySubscribedPlan'.tr)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: AppParagraph(
                                error!,
                                style: t.body(error!),
                              ),
                            ),
                          if (plans.isEmpty)
                            TextButton(
                              onPressed: _load,
                              child: Text(
                                (error == null
                                        ? 'noMembershipPlans'
                                        : 'tryAgain')
                                    .tr,
                              ),
                            )
                          else
                            for (final plan in plans) _planCard(t, plan),
                        ],
                        if (!_canCheckout) ...[
                          const SizedBox(height: 12),
                          const WebsitePurchaseNotice.membership(),
                        ],
                      ],
                    )
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: state == _PaymentState.success ? 0 : 1,
                                end: 1,
                              ),
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOutBack,
                              builder: (_, scale, child) =>
                                  Transform.scale(scale: scale, child: child),
                              child: Icon(
                                state == _PaymentState.pending
                                    ? QuietIcons.clock
                                    : state == _PaymentState.success
                                    ? QuietIcons.sealCheck
                                    : QuietIcons.warning,
                                size: 64,
                                color: t.goldText,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              (state == _PaymentState.pending
                                      ? 'waiting'
                                      : state == _PaymentState.success
                                      ? 'youreIn'
                                      : 'paymentFailed')
                                  .tr,
                              style: t.heading(''),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 10),
                            AppParagraph(
                              state == _PaymentState.pending
                                  ? 'waitingBody'.tr
                                  : state == _PaymentState.success
                                  ? 'accessUntil'.trParams({
                                      'date': _date(
                                        useEntitlement().current.expiresAt ??
                                            end ??
                                            DateTime.now(),
                                      ),
                                    })
                                  : error ?? 'paymentUnavailable'.tr,
                              style: t
                                  .body(error ?? '')
                                  .copyWith(color: t.secondary),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.paddingOf(context).bottom + 16,
              ),
              decoration: BoxDecoration(
                color: t.card,
                border: Border(top: BorderSide(color: t.outline)),
              ),
              child: Column(
                children: [
                  if (_canCheckout && state != _PaymentState.pending)
                    Obx(() {
                      final alreadySubscribed = _alreadySubscribed(plan);
                      if (state == _PaymentState.plans &&
                          (alreadySubscribed ||
                              error == 'alreadySubscribedPlan'.tr)) {
                        return Text(
                          'alreadySubscribedPlan'.tr,
                          textAlign: TextAlign.center,
                        );
                      }
                      return Column(
                        children: [
                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton(
                              onPressed:
                                  state == _PaymentState.processing ||
                                      state == _PaymentState.plans &&
                                          plan == null
                                  ? null
                                  : state == _PaymentState.success
                                  ? _close
                                  : _checkout,
                              child: state == _PaymentState.processing
                                  ? CircularProgressIndicator(color: t.onGold)
                                  : Text(
                                      state == _PaymentState.success
                                          ? 'startWatching'.tr
                                          : state == _PaymentState.failed
                                          ? 'tryAgain'.tr
                                          : kIsWeb && plan != null
                                          ? 'continueMembershipPrice'.trParams({
                                              'amount': _price(plan),
                                            })
                                          : 'continueOnWebsite'.tr,
                                    ),
                            ),
                          ),
                          if (state == _PaymentState.plans &&
                              kIsWeb &&
                              end != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              'paymentFootnote'.trParams({'date': _date(end)}),
                              textAlign: TextAlign.center,
                              style: t.caption(),
                            ),
                          ],
                        ],
                      );
                    }),
                  if (state == _PaymentState.plans)
                    TextButton(
                      onPressed: () async {
                        await useEntitlement().refresh();
                        if (mounted && useEntitlement().active) {
                          if (_canCheckout) {
                            setState(() => state = _PaymentState.success);
                          } else {
                            _close();
                          }
                        }
                      },
                      child: Text('refreshMembership'.tr),
                    ),
                  if (state == _PaymentState.failed)
                    TextButton(
                      onPressed: () =>
                          setState(() => state = _PaymentState.plans),
                      child: Text('chooseMethod'.tr),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
