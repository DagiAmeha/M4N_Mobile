import 'package:church_app/app/core/utils/auth_error_message.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final code in [
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'user-not-found',
  ]) {
    test('$code has a simple sign-in message', () {
      expect(
        AuthErrorMessage.userFriendly(
          FirebaseAuthException(
            code: code,
            message:
                'The supplied auth credential is incorrect, malformed or has expired.',
          ),
        ),
        'Incorrect email or password. Please try again.',
      );
    });
  }
  test(
    'unknown Firebase errors do not expose provider messages or error codes',
    () {
      expect(
        AuthErrorMessage.userFriendly(
          FirebaseAuthException(
            code: 'internal-error',
            message: '{"backend":"provider details"}',
          ),
        ),
        'Something went wrong. Please try again.',
      );
    },
  );
  test('weak passwords and connection errors explain the next action', () {
    expect(
      AuthErrorMessage.userFriendly(
        FirebaseAuthException(code: 'weak-password'),
      ),
      'Use a password with at least 6 characters.',
    );
    expect(
      AuthErrorMessage.userFriendly(
        FirebaseAuthException(code: 'network-request-failed'),
      ),
      'Check your internet connection and try again.',
    );
  });
}
