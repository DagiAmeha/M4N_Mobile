enum EventType { regular, special }

class EventModel {
  EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.time,
    required this.location,
    required this.imageUrl,
    required this.regCount,
    required this.capacity,
    this.type = EventType.regular,
    this.isFull = false,
    this.allowsRegistration = true,
    this.isUserRegistered = false,
  });

  final String id;
  final String title;
  final String description;
  final EventType type;
  final String date;
  final String time;
  final String location;
  final String imageUrl;
  final int regCount;
  final int capacity;
  final bool isFull;
  final bool allowsRegistration;
  bool isUserRegistered;

  factory EventModel.fromJson(Map<String, dynamic> json) {
    final schedule = _schedule(json);
    final count = _count(
      json['registration_count'] ?? json['registrationCount'],
    );
    final cap = _count(json['capacity']);
    return EventModel(
      id: _text(json['_id'] ?? json['id']),
      title: _text(json['title']),
      description: _text(json['description']),
      type: json['type'] == 'special' ? EventType.special : EventType.regular,
      date: schedule.date,
      time: schedule.time,
      location: _text(json['location']),
      imageUrl: _text(json['cover_image'] ?? json['bannerImage']),
      regCount: count,
      capacity: cap,
      isFull: json['is_full'] == true || (cap > 0 && count >= cap),
      allowsRegistration: json['allows_registration'] != false,
      isUserRegistered: json['is_user_registered'] == true,
    );
  }

  String get scheduleText =>
      [date, time].where((value) => value.isNotEmpty).join(' · ');

  static String _text(dynamic value) => value is String ? value.trim() : '';

  static int _count(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(_text(value)) ?? 0;

  static ({String date, String time}) _schedule(Map<String, dynamic> json) {
    final date = _text(json['date']).isNotEmpty
        ? _text(json['date'])
        : _text(json['date_label']);
    final time = _text(json['time']).isNotEmpty
        ? _text(json['time'])
        : _text(json['time_label']);
    if (date.isNotEmpty && time.isNotEmpty) return (date: date, time: time);

    final oldTimestamp = DateTime.tryParse(_text(json['date_time']));
    if (oldTimestamp == null) return (date: date, time: time);
    // Match the server's conversion of old church schedules to Addis Ababa time.
    final local = oldTimestamp.toUtc().add(const Duration(hours: 3));
    String pad(int value) => value.toString().padLeft(2, '0');
    return (
      date: date.isNotEmpty
          ? date
          : '${local.year}-${pad(local.month)}-${pad(local.day)}',
      time: time.isNotEmpty ? time : '${pad(local.hour)}:${pad(local.minute)}',
    );
  }
}
