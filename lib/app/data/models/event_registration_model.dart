class EventRegistrationModel {
  final String id;
  final String eventId;
  final String userId;
  final String? eventTitle;
  final DateTime createdAt;
  final DateTime updatedAt;

  EventRegistrationModel({
    required this.id,
    required this.eventId,
    required this.userId,
    this.eventTitle,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EventRegistrationModel.fromJson(Map<String, dynamic> json) {
    return EventRegistrationModel(
      id: (json['_id'] ?? '').toString(),
      eventId: (json['event_id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      eventTitle: json['event']?['title'] as String?,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt:
          DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
