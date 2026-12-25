import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../../routes/app_routes.dart';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.destination,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final String? destination;
  final bool isRead;

  static const _destinations = {
    Routes.HOME,
    Routes.SERMONS,
    Routes.EVENTS,
    Routes.PROFILE,
    Routes.PAYMENT_HISTORY,
    '${Routes.STORE}?library=1',
  };

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static AppNotificationItem? fromMessage(RemoteMessage message) {
    final data = message.data;
    final title = _text(message.notification?.title) ?? _text(data['title']);
    final body = _text(message.notification?.body) ?? _text(data['body']) ?? '';
    if (title == null && body.isEmpty) return null;

    final route = _text(data['route']);
    final type = _text(data['type'])?.toLowerCase();
    if (type == 'subscription' || route == Routes.SUBSCRIPTIONS) return null;
    final date =
        DateTime.tryParse(data['receivedAt']?.toString() ?? '') ??
        message.sentTime;
    return AppNotificationItem(
      id:
          _text(data['notificationId']) ??
          _text(message.messageId) ??
          jsonEncode([date?.millisecondsSinceEpoch, title, body, route, type]),
      title: title ?? 'Church update',
      body: body,
      receivedAt: date ?? DateTime.now(),
      destination: _destinations.contains(route)
          ? route
          : _destinationFor(type, '${title ?? ''} $body'),
    );
  }

  static String? _destinationFor(String? type, String message) {
    switch (type) {
      case 'live':
        return Routes.HOME;
      case 'teaching':
      case 'sermon':
        return Routes.SERMONS;
      case 'event':
        return Routes.EVENTS;
      case 'subscription':
        return null;
      case 'donation':
      case 'payment':
        return Routes.PAYMENT_HISTORY;
      case 'book':
        return '${Routes.STORE}?library=1';
    }
    final text = message.toLowerCase();
    if (RegExp(r'\b(live|livestream)\b').hasMatch(text)) return Routes.HOME;
    if (RegExp(r'\b(sermons?|teachings?)\b').hasMatch(text)) {
      return Routes.SERMONS;
    }
    if (RegExp(r'\bevents?\b').hasMatch(text)) return Routes.EVENTS;
    if (RegExp(r'\b(payment|donation)\b').hasMatch(text)) {
      return Routes.PAYMENT_HISTORY;
    }
    return null;
  }

  AppNotificationItem markRead() => isRead
      ? this
      : AppNotificationItem(
          id: id,
          title: title,
          body: body,
          receivedAt: receivedAt,
          destination: destination,
          isRead: true,
        );

  static AppNotificationItem? fromJson(Map json) {
    final id = _text(json['id']);
    final title = _text(json['title']);
    final date = DateTime.tryParse(json['receivedAt']?.toString() ?? '');
    final route = _text(json['destination']);
    final type = _text(json['type']);
    if (type == 'subscription' || route == Routes.SUBSCRIPTIONS) return null;
    if (id == null || title == null || date == null) return null;
    return AppNotificationItem(
      id: id,
      title: title,
      body: _text(json['body']) ?? '',
      receivedAt: date,
      destination: _destinations.contains(route)
          ? route
          : type == null
          ? null
          : _destinationFor(type, ''),
      isRead: json['isRead'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'receivedAt': receivedAt.toIso8601String(),
    'destination': destination,
    'isRead': isRead,
  };
}
