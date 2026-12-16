import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/utils/website_checkout.dart';
import 'package:church_app/app/data/models/subscription_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/entitlement_service.dart';
import 'package:church_app/app/data/services/subscription_repository.dart';
import 'package:church_app/app/modules/subscriptions/views/plans_sheet.dart';
import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Entitlements extends EntitlementService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Plans extends SubscriptionRepository {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<List<SubscriptionPlan>> getPlans() async => [
    SubscriptionPlan(
      id: 'monthly',
      name: 'Monthly Membership',
      price: 125,
      durationDays: 30,
      currency: 'ETB',
      description: 'All premium teachings',
    ),
    SubscriptionPlan(
      id: 'annual',
      name: 'Annual Membership',
      price: 999,
      durationDays: 365,
      currency: 'ETB',
      description: 'All premium teachings',
    ),
  ];
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.put<AuthService>(_Session());
    Get.put<EntitlementService>(_Entitlements());
    Get.put<SubscriptionRepository>(_Plans());
  });
  tearDown(Get.reset);

  Widget app(Widget child) => GetMaterialApp(
    translations: PremiumStrings(),
    locale: const Locale('en', 'US'),
    theme: const Sanctuary(false).theme,
    home: Scaffold(body: child),
  );

  testWidgets(
    'locked teaching opens plans and mobile checkout carries the chosen plan',
    (tester) async {
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      final launches = <MethodCall>[];
      messenger.setMockMethodCallHandler(launcher, (call) async {
        launches.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));

      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => FilledButton(
              onPressed: () => showPlansSheet(context, source: 'teaching'),
              child: const Text('Unlock all teachings'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Unlock all teachings'));
      await tester.pumpAndSettle();

      final monthly = find.text('Monthly Membership');
      expect(find.text('Membership plans'), findsOneWidget);
      expect(find.text('Refresh access'), findsOneWidget);
      expect(
        find.text(
          'Choose a plan here, then sign in with the same account to pay on the website.',
        ),
        findsNothing,
      );
      await tester.scrollUntilVisible(monthly.hitTestable(), 100);
      await tester.pumpAndSettle();
      expect(monthly.hitTestable(), findsOneWidget);
      if (nativeWebsiteCheckoutEnabled) {
        expect(find.text('125 ETB'), findsOneWidget);
        await tester.tap(monthly.hitTestable());
        await tester.pump();
        await tester.tap(find.text('Continue on website'));
        await tester.pumpAndSettle();
        expect(
          launches.single.arguments['url'],
          'https://mfni.church/portal/#/subscriptions?plan=monthly',
        );
        expect(launches.single.arguments['useWebView'], false);
      } else {
        expect(find.text('Continue on website'), findsNothing);
        expect(find.text('125 ETB'), findsNothing);
        expect(launches, isEmpty);
        final information = find.byType(WebsitePurchaseNotice);
        await tester.ensureVisible(information);
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(information).dy,
          greaterThan(tester.getTopLeft(find.text('Annual Membership')).dy),
        );
        expect(
          find.text(
            'Use the account linked to your membership to access premium teachings.',
          ),
          findsNothing,
        );
      }
    },
  );

  testWidgets('review selects the requested plan instead of the longest plan', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const PlansSheet(source: 'checkout', initialPlanId: 'monthly')),
    );
    await tester.pumpAndSettle();
    if (nativeWebsiteCheckoutEnabled) {
      final monthly = find.text('Monthly Membership');
      await tester.scrollUntilVisible(monthly, 140);
      final row = find
          .ancestor(of: monthly, matching: find.byType(InkWell))
          .first;
      expect(
        find.descendant(
          of: row,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets(
    'the active plan shows its existing subscription instead of checkout',
    (tester) async {
      if (!nativeWebsiteCheckoutEnabled) return;
      useEntitlement().value.value = Entitlement(
        active: true,
        planId: 'monthly',
        expiresAt: DateTime.now().add(const Duration(days: 10)),
      );
      await tester.pumpWidget(
        app(const PlansSheet(source: 'checkout', initialPlanId: 'monthly')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('You are already subscribed to this plan.'),
        findsOneWidget,
      );
      expect(find.text('Continue on website'), findsNothing);
    },
  );
}
