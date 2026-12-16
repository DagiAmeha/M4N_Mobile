class SubscriptionPlan {
  final String id;
  final String name;
  final double price;
  final int durationDays;
  final String currency;
  final String description;
  final double? usd;

  SubscriptionPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.durationDays,
    required this.currency,
    required this.description,
    this.usd,
  });

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) =>
      SubscriptionPlan(
        id: (json['_id'] ?? json['id'] ?? '').toString(),
        name: json['name'] ?? '',
        price: (json['price'] ?? 0).toDouble(),
        durationDays: (json['durationDays'] ?? json['days'] ?? 30) as int,
        currency: json['currency'] ?? 'ETB',
        description: json['description'] ?? '',
        usd: (json['usd'] as num?)?.toDouble(),
      );

  double get monthlyPrice => price * 30 / durationDays;
  int savingsAgainst(SubscriptionPlan monthly) =>
      ((1 - price / (monthly.price * durationDays / monthly.durationDays)) *
              100)
          .round()
          .clamp(0, 100)
          .toInt();
}

class Entitlement {
  const Entitlement({
    required this.active,
    this.expiresAt,
    this.planId,
    this.planName,
  });
  final bool active;
  final DateTime? expiresAt;
  final String? planId;
  final String? planName;

  factory Entitlement.fromJson(dynamic data) {
    if (data is! Map) return const Entitlement(active: false);
    final status = (data['status'] ?? '').toString().toLowerCase();
    final rawExpiry =
        data['expiresAt'] ??
        data['expires_at'] ??
        data['endDate'] ??
        data['end_date'];
    final expiry = DateTime.tryParse(rawExpiry?.toString() ?? '')?.toLocal();
    final plan = data['plan'];
    final snapshotName = data['planName']?.toString().trim();
    final marked =
        data['active'] == true ||
        status == 'active' ||
        status == 'cancelled' ||
        (status.isEmpty && data.isNotEmpty);
    return Entitlement(
      active: marked && (expiry == null || expiry.isAfter(DateTime.now())),
      expiresAt: expiry,
      planId:
          (data['planId'] ??
                  data['plan_id'] ??
                  (plan is Map ? plan['_id'] : plan))
              ?.toString(),
      planName: snapshotName != null && snapshotName.isNotEmpty
          ? snapshotName
          : (plan is Map ? plan['name']?.toString().trim() : null),
    );
  }

  DateTime expiresAfter(int days) {
    final now = DateTime.now();
    final base = active && expiresAt != null && expiresAt!.isAfter(now)
        ? expiresAt!
        : now;
    return base.add(Duration(days: days));
  }
}
