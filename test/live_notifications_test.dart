import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/data/models/app_notification.dart';
import 'package:church_app/app/data/models/live_stream_model.dart';
import 'package:church_app/app/modules/home/widgets/home_dashboard.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('live status builds the exact YouTube watch URL', () {
    const id = 'abcdefghijk';
    final live = LiveStreamModel.fromJson({
      'isLiveNow': true,
      'youtubeVideoId': 'https://www.youtube.com/live/$id',
    });
    expect(live.watchUrl, Uri.https('www.youtube.com', '/watch', {'v': id}));
    final ended = LiveStreamModel.fromJson({
      'isLiveNow': true,
      'youtubeLive': false,
      'youtubeVideoId': id,
    });
    expect(ended.isLiveNow, isFalse);
    expect(ended.watchUrl, isNull);
    expect(
      LiveStreamModel.fromJson({
        'isLiveNow': true,
        'youtubeVideoId': 'https://example.org/watch?v=$id',
      }).isLiveNow,
      isFalse,
    );
  });

  testWidgets(
    'live button shows the broadcast glyph and opens the video action',
    (tester) async {
      const palette = Sanctuary(false);
      var opened = 0;
      Future<void> show({required bool live}) => tester.pumpWidget(
        MaterialApp(
          theme: palette.theme,
          home: HomeDashboard(
            isLive: live,
            sermons: const [],
            events: const [],
            testimonies: const [],
            onSermon: (_) {},
            onEvent: (_) {},
            onRoute: (_) {},
            onNotifications: () {},
            onWatchLive: () => opened++,
          ),
        ),
      );

      await show(live: true);
      final broadcast = find.byIcon(QuietIcons.broadcast);
      expect(broadcast, findsOneWidget);
      expect(
        find.ancestor(
          of: broadcast,
          matching: find.byWidgetPredicate(
            (widget) => widget is Material && widget.color == palette.gold,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(broadcast);
      expect(opened, 1);
      expect(find.text('Join us for our next service'), findsNothing);

      await show(live: false);
      expect(find.byIcon(QuietIcons.broadcast), findsNothing);
      await tester.tap(find.text('LIVE'));
      await tester.pumpAndSettle();
      expect(find.text('Join us for our next service'), findsOneWidget);
      expect(opened, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('notification taps use typed data and preserve inbox read status', () {
    final item = AppNotificationItem.fromMessage(
      const RemoteMessage(
        messageId: 'new-teaching',
        data: {
          'type': 'teaching',
          'title': 'አዲስ ትምህርት',
          'route': '/unrecognized',
        },
      ),
    )!;
    expect(item.destination, Routes.SERMONS);
    final fromDisk = AppNotificationItem.fromJson(item.markRead().toJson())!;
    expect(fromDisk.id, 'new-teaching');
    expect(fromDisk.title, 'አዲስ ትምህርት');
    expect(fromDisk.destination, Routes.SERMONS);
    expect(fromDisk.isRead, isTrue);
  });

  test('ordinary Firebase alerts stay in the inbox unless a topic matches', () {
    final update = AppNotificationItem.fromMessage(
      const RemoteMessage(
        notification: RemoteNotification(title: 'Our team will deliver meals'),
      ),
    );
    expect(update?.destination, isNull);
    expect(
      AppNotificationItem.fromMessage(
        const RemoteMessage(
          notification: RemoteNotification(title: 'New events'),
        ),
      )?.destination,
      Routes.EVENTS,
    );
    expect(AppNotificationItem.fromMessage(const RemoteMessage()), isNull);
  });

  test('saved payment alerts open the relevant account screen', () {
    final destinations = {
      'donation': Routes.PAYMENT_HISTORY,
      'book': '${Routes.STORE}?library=1',
    };
    for (final entry in destinations.entries) {
      final item = AppNotificationItem.fromJson({
        'id': 'receipt-${entry.key}',
        'type': entry.key,
        'title': 'Payment confirmed',
        'body': 'Your payment was received.',
        'receivedAt': '2026-12-06T09:00:00Z',
      })!;
      expect(item.destination, entry.value);
    }
    expect(
      AppNotificationItem.fromJson({
        'id': 'old-membership-alert',
        'type': 'subscription',
        'title': 'Membership update',
        'receivedAt': '2026-12-06T09:00:00Z',
      }),
      isNull,
    );
  });
}
