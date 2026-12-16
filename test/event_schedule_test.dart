import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/data/models/event_model.dart';
import 'package:church_app/app/data/services/events_repository.dart';
import 'package:church_app/app/widgets/event_story_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _PublicEvents extends EventsRepository {
  final requests = <String>[];
  var registrationChecks = 0;

  @override
  Future<Response<T>> get<T>(
    String url, {
    Map<String, String>? headers,
    String? contentType,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
  }) async {
    requests.add(url);
    if (url != '/events') throw StateError('Account request unavailable');
    final page = query?['page'];
    final body = {
      'data': [
        {
          '_id': 'event-$page',
          'title': 'Sunday service $page',
          'date': 'እሁድ',
          'time': 'ከ 3 ሰዓት ጀምሮ',
          'capacity': null,
          'registration_count': '0',
        },
      ],
      'pagination': {'pages': '2'},
    };
    return Response<T>(statusCode: 200, body: body as T);
  }

  @override
  Future<Set<String>> getMyJoinedEventIds() async {
    registrationChecks++;
    throw StateError('Account request unavailable');
  }
}

void main() {
  test('date and time remain independent text through decoding', () {
    final event = EventModel.fromJson({
      '_id': 'weekly-service',
      'date': 'እሁድ',
      'time': 'ከ 3 ሰዓት ጀምሮ',
      'date_time': '2026-12-02T17:09:00Z',
    });
    expect(event.date, 'እሁድ');
    expect(event.time, 'ከ 3 ሰዓት ጀምሮ');
    expect(event.scheduleText, 'እሁድ · ከ 3 ሰዓት ጀምሮ');
  });

  test('old timestamp and old text labels still display correctly', () {
    final old = EventModel.fromJson({'date_time': '2026-12-02T22:15:00Z'});
    expect(old.date, '2026-12-03');
    expect(old.time, '01:15');
    final labeled = EventModel.fromJson({
      'date_label': 'Every Sunday',
      'time_label': 'From 9 AM',
      'date_time': null,
    });
    expect(labeled.date, 'Every Sunday');
    expect(labeled.time, 'From 9 AM');
  });

  test(
    'public events load even when account registration is unavailable',
    () async {
      final repository = _PublicEvents();
      final events = await repository.getEvents();
      expect(events.length, 2);
      expect(events.first.date, 'እሁድ');
      expect(events.first.time, 'ከ 3 ሰዓት ጀምሮ');
      expect(events.first.capacity, 0);
      expect(repository.requests, ['/events', '/events']);
      expect(repository.registrationChecks, 0);
    },
  );

  testWidgets('event card shows the date and time in separate places', (
    tester,
  ) async {
    final event = EventModel.fromJson({
      '_id': 'weekly-service',
      'title': 'Sunday service',
      'date': 'Sunday',
      'time': 'From 9 AM',
      'location': 'Main hall',
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: const Sanctuary(false).theme,
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 252,
            child: EventStoryCard(event: event, onTap: () {}),
          ),
        ),
      ),
    );
    expect(find.text('Sunday'), findsOneWidget);
    expect(find.text('From 9 AM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
