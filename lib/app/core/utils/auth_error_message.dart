import 'package:firebase_auth/firebase_auth.dart';

import 'app_error_message.dart';

class AuthErrorMessage {
  static String userFriendly(Object error) {
    if (error is! FirebaseAuthException) {
      return AppErrorMessage.userFriendly(error);
    }
    return switch (error.code) {
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'user-not-found' => 'Incorrect email or password. Please try again.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Use a password with at least 6 characters.',
      'email-already-in-use' =>
        'This email is already registered. Sign in instead.',
      'too-many-requests' =>
        'Too many attempts. Please wait a few minutes and try again.',
      'network-request-failed' =>
        'Check your internet connection and try again.',
      'user-disabled' => 'This account is disabled. Contact support for help.',
      'requires-recent-login' ||
      'user-token-expired' ||
      'invalid-user-token' => 'Please sign in again to continue.',
      _ => 'Something went wrong. Please try again.',
    };
  }
}
