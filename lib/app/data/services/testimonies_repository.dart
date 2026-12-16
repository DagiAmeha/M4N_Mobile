import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../api_constants.dart';
import '../models/testimony_model.dart';
import 'auth_service.dart';

class TestimoniesRepository extends GetConnect {
  final _auth = Get.find<AuthService>();

  String? _resolveCurrentUserUid() {
    final profile = _auth.userProfile;
    final profileUid =
        profile['firebaseUid']?.toString() ?? profile['uid']?.toString();
    if (profileUid != null && profileUid.isNotEmpty) {
      return profileUid;
    }
    return FirebaseAuth.instance.currentUser?.uid;
  }

  @override
  void onInit() {
    httpClient.baseUrl = ApiConstants.baseUrl;
    // Browsers control Content-Length and reject attempts to set it manually.
    httpClient.sendContentLength = !kIsWeb;
    super.onInit();
  }

  Future<List<TestimonyModel>> getTestimonies({int page = 1}) async {
    debugPrint('Testimonies GET page=$page');
    final response = await get(
      "/testimonies?page=$page&limit=10",
      headers: {'Authorization': 'Bearer ${_auth.authToken}'},
    );

    if (response.status.isOk) {
      final String? myUid = _resolveCurrentUserUid();
      final List data = response.body['data'] as List;
      debugPrint(
        'Testimonies response ${response.statusCode}: ${data.length} items',
      );
      return data
          .whereType<Map<String, dynamic>>()
          .map((e) => TestimonyModel.fromJson(e, myUid))
          .toList();
    }
    debugPrint(
      'Testimonies response statusCode=${response.statusCode}, statusText=${response.statusText}',
    );
    throw StateError('Unable to load testimonies.');
  }

  // ✅ FIXED: Explicitly pass the action (Like or Unlike)
  Future<bool> toggleLike(String id, bool isCurrentlyLiked) async {
    final uid = _auth.signedInUserId;
    if (uid == null) return false;

    Future<Response<dynamic>> send({bool forceRefresh = false}) async {
      final token = await _auth.tokenForUser(uid, forceRefresh: forceRefresh);
      if (forceRefresh) _auth.token.value = token;
      final headers = {'Authorization': 'Bearer $token'};
      // Use POST for both state changes. Some hosted proxies reject DELETE
      // requests with 415 even when the API application has a DELETE route.
      return isCurrentlyLiked
          ? post(
              '/testimonies/$id/unlike',
              {},
              headers: headers,
              contentType: 'application/json',
            )
          : post(
              '/testimonies/$id/like',
              {},
              headers: headers,
              contentType: 'application/json',
            );
    }

    late final Response<dynamic> res;
    try {
      var response = await send();
      // A testimony may have been liked much earlier, after the cached ID
      // token used by this client has expired. Refresh once on 401 and retry.
      if (response.statusCode == 401) {
        response = await send(forceRefresh: true);
      }
      res = response;
    } catch (error) {
      debugPrint('❌ LIKE TOGGLE REQUEST FAILED | id=$id | error=$error');
      return false;
    }

    // 409 usually means "Already Liked" or "Already Unliked", treat as success
    if (res.statusCode == 409) return true;

    if (!res.status.isOk) {
      debugPrint(
        "❌ LIKE TOGGLE FAILED | id=$id | wasLiked=$isCurrentlyLiked | status=${res.statusCode} | body=${res.body}",
      );
    }

    return res.status.isOk;
  }
}
