import 'dart:async';

import 'package:church_app/app/data/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _User extends Fake implements User {
  _User({this.confirmed = true});
  final bool confirmed;
  @override
  String get uid => 'member';
  @override
  bool get emailVerified => confirmed;
  Object? tokenError;
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    if (tokenError != null) throw tokenError!;
    return 'fresh-token';
  }
}

class _Firebase extends Fake implements FirebaseAuth {
  _Firebase(this.restored);
  final Future<User?> restored;
  User? current;
  int signOuts = 0;

  @override
  User? get currentUser => current;
  @override
  Stream<User?> authStateChanges() async* {
    current = await restored;
    yield current;
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    current = null;
  }
}

class _Api extends GetConnect {
  int? status = 204;
  String? code;
  int revocations = 0;
  @override
  Future<Response<T>> get<T>(
    String url, {
    Map<String, String>? headers,
    String? contentType,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
  }) async => Response<T>(
    statusCode: status,
    body: code == null ? null : {'code': code} as T,
  );

  @override
  Future<Response<T>> post<T>(
    String? url,
    dynamic body, {
    String? contentType,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
    Progress? uploadProgress,
  }) async {
    revocations++;
    return Response<T>(statusCode: 204);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'restoration waits for Firebase and does not require a second cached token',
    () async {
      final restored = Completer<User?>();
      final firebase = _Firebase(restored.future);
      final session = AuthService(firebaseAuth: firebase);
      addTearDown(session.onClose);
      final hydration = session.hydrateSession();
      await Future<void>.delayed(Duration.zero);
      expect(session.isLoggedIn.value, isFalse);

      restored.complete(_User());
      await hydration;
      expect(session.isLoggedIn.value, isTrue);
      expect(session.signedInUserId, 'member');
      expect(session.authToken, 'fresh-token');
    },
  );

  test(
    'accounts without email confirmation restore and can access their own downloads',
    () async {
      final api = _Api();
      final session = AuthService(
        firebaseAuth: _Firebase(Future.value(_User(confirmed: false))),
        sessionApi: api,
      );
      addTearDown(session.onClose);
      await session.hydrateSession();
      expect(session.isLoggedIn.value, isTrue);
      expect(session.signedInUserId, 'member');
      expect(await session.tokenForUser('member'), 'fresh-token');
      await expectLater(
        session.tokenForUser('another-member'),
        throwsStateError,
      );
      await session.signOut(everywhere: true);
      expect(api.revocations, 1);
    },
  );

  test(
    'a corrupt profile cache cannot sign out a persisted Firebase user',
    () async {
      FlutterSecureStorage.setMockInitialValues({'user_data': 'invalid-json'});
      final session = AuthService(
        firebaseAuth: _Firebase(Future.value(_User())),
      );
      addTearDown(session.onClose);
      await session.hydrateSession();
      expect(session.isLoggedIn.value, isTrue);
      expect(session.userProfile, {'id': 'member'});
    },
  );

  test(
    'cached data from a different account is discarded during restoration',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'user_data': '{"id":"another-member","username":"Other person"}',
        'token': 'another-token',
      });
      final session = AuthService(
        firebaseAuth: _Firebase(Future.value(_User())),
      );
      addTearDown(session.onClose);
      await session.hydrateSession();
      expect(session.signedInUserId, 'member');
      expect(session.userProfile, {'id': 'member'});
      expect(session.authToken, 'fresh-token');
    },
  );

  test(
    'normal sign-out does not revoke other devices; explicit all-device sign-out does',
    () async {
      for (final everywhere in [false, true]) {
        final firebase = _Firebase(Future.value(_User()));
        final api = _Api();
        final session = AuthService(firebaseAuth: firebase, sessionApi: api);
        await session.hydrateSession();
        if (everywhere) {
          await session.signOut(everywhere: true);
        } else {
          await session.signOut();
        }
        expect(firebase.signOuts, 1);
        expect(api.revocations, everywhere ? 1 : 0);
        expect(session.isLoggedIn.value, isFalse);
        session.onClose();
      }
    },
  );

  test(
    'temporary token or server errors keep the session; confirmed revocation ends it',
    () async {
      final user = _User()
        ..tokenError = FirebaseAuthException(code: 'network-request-failed');
      final firebase = _Firebase(Future.value(user));
      final api = _Api();
      final session = AuthService(firebaseAuth: firebase, sessionApi: api);
      addTearDown(session.onClose);
      await session.hydrateSession();
      expect(session.isLoggedIn.value, isTrue);

      user.tokenError = null;
      for (final status in [null, 503, 401]) {
        api.status = status;
        session.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(session.isLoggedIn.value, isTrue);
        expect(firebase.signOuts, 0);
      }
      api.code = 'SESSION_REVOKED';
      session.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(session.isLoggedIn.value, isFalse);
      expect(firebase.signOuts, 1);
      expect(api.revocations, 0);
    },
  );
}
