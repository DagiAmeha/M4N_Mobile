import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../api_constants.dart';
import '../models/event_model.dart';

class EventsRepository extends GetConnect {
  @override
  void onInit() {
    httpClient.baseUrl = ApiConstants.baseUrl;
    httpClient.timeout = const Duration(seconds: 30);
    super.onInit();
  }

  Future<List<EventModel>> getEvents() async {
    final events = <EventModel>[];
    var pages = 1;
    for (var page = 1; page <= pages; page++) {
      final res = await get(
        '/events',
        query: {'page': '$page', 'limit': '100'},
      );
      if (!res.isOk) throw StateError('Unable to load events.');
      final body = res.body;
      final rows = body is Map ? body['data'] : null;
      if (rows is! List) throw StateError('Unable to load events.');
      events.addAll(
        rows.whereType<Map>().map(
          (row) => EventModel.fromJson(Map<String, dynamic>.from(row)),
        ),
      );
      final pagination = body is Map ? body['pagination'] : null;
      final pageCount = pagination is Map ? pagination['pages'] : null;
      pages = pageCount is num
          ? pageCount.toInt()
          : int.tryParse('$pageCount') ?? 1;
    }
    // Registration is checked on the event detail screen. A separate account
    // request must not prevent this public list from being displayed.
    return events;
  }

  Future<bool?> setRegistration(String eventId, {required bool join}) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken(join);
    if (token == null) {
      throw const EventRegistrationError('Please sign in first.');
    }
    final headers = {'Authorization': 'Bearer $token'};
    final response = join
        ? await post('/events/$eventId/register', {}, headers: headers)
        : await delete('/events/$eventId/unregister', headers: headers);
    if (!response.isOk) {
      final body = response.body;
      final message = body is Map ? body['message'] : null;
      throw EventRegistrationError(
        message is String ? message : 'Unable to update registration.',
      );
    }
    return response.body['data']?['is_full'] as bool?;
  }

  Future<Set<String>> getMyJoinedEventIds() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};
    Future<Response<dynamic>> send({bool refresh = false}) async {
      final token = await user.getIdToken(refresh);
      if (token == null || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw StateError('Please sign in again.');
      }
      return get(
        '/events/my-events',
        headers: {'Authorization': 'Bearer $token'},
      );
    }

    var res = await send();
    if (res.statusCode == 401) res = await send(refresh: true);
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Please sign in again.');
    }
    final body = res.body;
    if (!res.isOk || body is! Map || body['data'] is! List) {
      throw StateError('Unable to check registration.');
    }
    return (body['data'] as List)
        .whereType<Map>()
        .map((row) => row['event_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
  }
}

class EventRegistrationError implements Exception {
  final String message;
  const EventRegistrationError(this.message);
}
