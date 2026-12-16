import 'package:flutter_test/flutter_test.dart';
import 'package:church_app/app/data/models/subscription_model.dart';

void main() {
  test('plan calculations use backend prices and duration', () {
    final monthly = SubscriptionPlan.fromJson({
      'id': 'm1',
      'name': 'Month',
      'price': 150,
      'durationDays': 30,
      'currency': 'ETB',
    });
    final halfYear = SubscriptionPlan.fromJson({
      'id': 'm6',
      'name': 'Six months',
      'price': 600,
      'durationDays': 180,
      'currency': 'ETB',
    });
    expect(halfYear.monthlyPrice, 100);
    expect(halfYear.savingsAgainst(monthly), 33);
  });

  test('entitlement expires and extension begins at current expiry', () {
    final end = DateTime.now().add(const Duration(days: 10));
    final entitlement = Entitlement.fromJson({
      'status': 'active',
      'endDate': end.toIso8601String(),
      'plan': {'_id': 'm1'},
    });
    expect(entitlement.active, true);
    expect(entitlement.planId, 'm1');
    expect(entitlement.expiresAfter(30).difference(end).inDays, 30);
    expect(
      Entitlement.fromJson({
        'status': 'active',
        'endDate': DateTime.now()
            .subtract(const Duration(days: 1))
            .toIso8601String(),
      }).active,
      false,
    );
  });
}
