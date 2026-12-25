import 'dart:async';

import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/modules/auth/controllers/auth_controller.dart';
import 'package:church_app/app/routes/app_routes.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _User extends Fake implements User {
  int verificationEmails = 0;
  @override
  String get uid => 'new-member';
  @override
  bool get emailVerified => false;
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async => 'id-token';
  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    verificationEmails++;
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);
  @override
  final User user;
}

class _Firebase extends Fake implements FirebaseAuth {
  final user = _User();
  User? current;
  final changes = StreamController<User?>.broadcast(sync: true);
  @override
  User? get currentUser => current;
  @override
  Stream<User?> authStateChanges() async* {
    yield current;
  }

  @override
  Stream<User?> idTokenChanges() => changes.stream;
  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    current = user;
    changes.add(user);
    return _Credential(user);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => createUserWithEmailAndPassword(email: email, password: password);
  @override
  Future<void> signOut() async {
    current = null;
    changes.add(null);
  }
}

class _Api extends GetConnect {
  _Api(this.session);
  final AuthService session;
  final calls = <String>[];
  final authorizations = <String?>[];
  final loginStates = <bool>[];
  Completer<void>? registration;
  final profile = {'id': 'new-member', 'username': 'Member'};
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
    authorizations.add(headers?['Authorization']);
    loginStates.add(session.isLoggedIn.value);
    calls.add(url!.split('/').last);
    if (url.endsWith('/register')) {
      await registration?.future;
    }
    return Response<T>(statusCode: 200, body: {'data': profile} as T);
  }

  @override
  Future<Response<T>> get<T>(
    String url, {
    Map<String, String>? headers,
    String? contentType,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
  }) async => Response<T>(statusCode: 200, body: {'data': profile} as T);
}

void main() {
  setUp(() {
    Get.testMode = true;
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(Get.reset);

  for (final signup in [true, false]) {
    testWidgets(
      signup
          ? 'signup saves the profile and opens Home signed in without sending verification'
          : 'login accepts accounts without email confirmation and keeps return navigation',
      (tester) async {
        final firebase = _Firebase();
        final session = Get.put(AuthService(firebaseAuth: firebase));
        await session.hydrateSession();
        await tester.pump();
        final api = _Api(session);
        if (signup) api.registration = Completer<void>();
        final controller = AuthController(
          firebaseAuth: firebase,
          accountApi: api,
        );
        session.postSignInRoute = Routes.PAYMENT_HISTORY;
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.SIGN_UP,
            getPages: [
              GetPage(
                name: Routes.SIGN_UP,
                page: () => const Scaffold(body: Text('form')),
              ),
              GetPage(
                name: Routes.HOME,
                page: () => const Scaffold(body: Text('Home')),
              ),
              GetPage(
                name: Routes.PAYMENT_HISTORY,
                page: () => const Scaffold(body: Text('History')),
              ),
            ],
          ),
        );

        final action = signup
            ? controller.signUp(
                'Member',
                'member@example.org',
                'password123',
                'password123',
                '912345678',
              )
            : controller.signIn('member@example.org', 'password123');
        if (signup) {
          await tester.pumpAndSettle();
          expect(
            api.calls,
            ['register'],
            reason: tester
                .widgetList<Text>(find.byType(Text))
                .map((text) => text.data)
                .join(' | '),
          );
          expect(session.isLoggedIn.value, isFalse);
          expect(find.text('form'), findsOneWidget);
          api.registration!.complete();
        }
        await action;
        await tester.pumpAndSettle();
        expect(api.calls, signup ? ['register', 'session'] : ['session']);
        expect(api.loginStates, everyElement(isFalse));
        expect(api.authorizations, everyElement('Bearer id-token'));
        expect(firebase.user.verificationEmails, 0);
        expect(firebase.currentUser, same(firebase.user));
        expect(session.isLoggedIn.value, isTrue);
        expect(session.signedInUserId, 'new-member');
        expect(session.postSignInRoute, isNull);
        expect(find.text(signup ? 'Home' : 'History'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await Get.delete<AuthService>(force: true);
        await firebase.changes.close();
      },
    );
  }
}
