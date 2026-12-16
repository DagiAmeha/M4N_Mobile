class PaymentHistoryResponse {
  final List<BookPurchase> purchases;
  final List<DonationHistory> donations;
  final List<SubscriptionPayment> subscriptions;

  PaymentHistoryResponse({
    required this.purchases,
    required this.donations,
    this.subscriptions = const [],
  });

  factory PaymentHistoryResponse.fromJson(Map<String, dynamic> json) {
    return PaymentHistoryResponse(
      purchases:
          (json['purchases'] as List?)
              ?.where(
                (e) => e['status'] == 'completed' || e['status'] == 'duplicate',
              )
              .map((e) => BookPurchase.fromJson(e))
              .toList() ??
          [],
      donations:
          (json['donations'] as List?)
              ?.where((e) => e['status'] == 'completed')
              .map((e) => DonationHistory.fromJson(e))
              .toList() ??
          [],
      subscriptions:
          (json['subscriptions'] as List?)
              ?.map((e) => SubscriptionPayment.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class BookPurchase {
  final String id;
  final double amount;
  final String status;
  final DateTime date;
  final String bookTitle;
  final String bookCover;

  BookPurchase({
    required this.id,
    required this.amount,
    required this.status,
    required this.date,
    required this.bookTitle,
    required this.bookCover,
  });

  factory BookPurchase.fromJson(Map<String, dynamic> json) => BookPurchase(
    id: json['_id'],
    amount: (json['amount'] ?? 0).toDouble(),
    status: json['status'] ?? 'pending',
    date: DateTime.parse(json['paidAt'] ?? json['createdAt']).toLocal(),
    bookTitle: json['bookTitle'] ?? json['book']?['title'] ?? 'Unknown Book',
    bookCover: json['bookCover'] ?? json['book']?['coverImage'] ?? '',
  );
}

class DonationHistory {
  final String id;
  final double amount;
  final String status;
  final DateTime date;
  final String currency;

  DonationHistory({
    required this.id,
    required this.amount,
    required this.status,
    required this.date,
    required this.currency,
  });

  factory DonationHistory.fromJson(Map<String, dynamic> json) =>
      DonationHistory(
        id: json['_id'],
        amount: (json['amount'] ?? 0).toDouble(),
        status: json['status'] ?? 'pending',
        date: DateTime.parse(json['paidAt'] ?? json['createdAt']).toLocal(),
        currency: json['currency'] ?? 'ETB',
      );
}

class SubscriptionPayment {
  final String planName;
  final double amount;
  final String currency;
  final DateTime date;
  final String? status;

  SubscriptionPayment(
    this.planName,
    this.amount,
    this.currency,
    this.date, {
    this.status,
  });

  factory SubscriptionPayment.fromJson(Map<String, dynamic> json) =>
      SubscriptionPayment(
        json['planName'] ?? json['plan']?['name'] ?? 'Subscription',
        (json['amount'] ?? 0).toDouble(),
        json['currency'] ?? json['plan']?['currency'] ?? 'ETB',
        DateTime.parse(
          json['paidAt'] ?? json['startDate'] ?? json['createdAt'],
        ).toLocal(),
        status: json['status'] as String?,
      );
}
