import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/api_constants.dart';
import '../../../routes/app_routes.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../core/utils/auth_error_message.dart';

class AuthController extends GetxController {
  AuthController({FirebaseAuth? firebaseAuth, GetConnect? accountApi})
    : _firebaseAuth = firebaseAuth,
      _connect = accountApi ?? GetConnect(timeout: Duration(seconds: 30));

  static const String _baseUrl = '${ApiConstants.baseUrl}/auth';
  final FirebaseAuth? _firebaseAuth;
  FirebaseAuth get _auth => _firebaseAuth ?? FirebaseAuth.instance;
  final GetConnect _connect;
  final _authService = Get.find<AuthService>();

  var isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    _authService.postSignInRoute =
        paymentSignInDestination(Get.parameters['next']) ??
        _authService.postSignInRoute;
  }

  void _showMessage(String title, String message, {Duration? duration}) {
    Get.closeCurrentSnackbar();
    Get.snackbar(
      title,
      message,
      titleText: Text(title, style: ThemeProvider.colors.subtitle(title)),
      messageText: Text(
        message,
        style: ThemeProvider.colors
            .bodySmall(message)
            .copyWith(color: ThemeProvider.colors.text),
      ),
      snackPosition: SnackPosition.TOP,
      backgroundColor: ThemeProvider.colors.background,
      borderColor: ThemeProvider.colors.primary,
      borderWidth: 1,
      borderRadius: 12,
      margin: EdgeInsets.all(16),
      duration: duration ?? Duration(seconds: 5),
      boxShadows: [
        BoxShadow(
          color: ThemeProvider.colors.background,
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    );
  }

  String _errorMessage(Object error) => AuthErrorMessage.userFriendly(error);

  Future<void> signUp(
    String username,
    String email,
    String password,
    String confirmPassword,
    String phone,
  ) async {
    if (isLoading.value) return;
    username = username.trim();
    email = email.trim();
    phone = phone.replaceAll(RegExp(r'\D'), '');
    if (username.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        phone.isEmpty) {
      _showMessage('Registration', 'Please fill all required fields.');
      return;
    }
    if (username.length < 3 || username.length > 30) {
      _showMessage(
        'Registration',
        'Username must contain between 3 and 30 characters.',
      );
      return;
    }
    if (!GetUtils.isEmail(email)) {
      _showMessage('Registration', 'Enter a valid email address.');
      return;
    }
    if (!RegExp(r'^9\d{8}$').hasMatch(phone)) {
      _showMessage(
        'Registration',
        'Enter 9 digits after +251, starting with 9 (for example 912345678).',
      );
      return;
    }
    if (password.length < 6) {
      _showMessage(
        'Registration',
        'Password must contain at least 6 characters.',
      );
      return;
    }
    if (password != confirmPassword) {
      _showMessage('Registration', 'The passwords do not match.');
      return;
    }

    final normalizedPhone = '+251$phone';

    isLoading(true);
    _authService.beginSignIn();
    User? createdUser;
    bool databaseRequestStarted = false;
    bool databaseRejected = false;
    bool databaseSaved = false;
    try {
      // 1. Create user in Firebase
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      createdUser = credential.user;
      if (createdUser == null) throw Exception('Firebase returned no account.');
      String? idToken = await credential.user?.getIdToken();
      String? firebaseUid = credential.user?.uid;

      // 2. Sync with Backend
      final requestBody = <String, dynamic>{
        "username": username,
        "email": email,
        "password": password,
        "phone_number": normalizedPhone,
        "firebaseUid": firebaseUid,
      };

      databaseRequestStarted = true;
      final response = await _connect
          .post(
            '$_baseUrl/register',
            requestBody,
            headers: {"Authorization": "Bearer $idToken"},
          )
          .timeout(Duration(seconds: 30));

      // --- 🔥 FIX: NULL-SAFE RESPONSE HANDLING ---
      if (response.status.isOk && response.body != null) {
        databaseSaved = true;
        // Safe access to 'data'
        var userData = response.body['data'];
        if (userData != null) {
          _authService.setUser(userData);
        }
        await _completeBackendSession(createdUser, destination: Routes.HOME);
      } else {
        // If the server failed, we show a friendly message instead of crashing
        debugPrint("❌ BACKEND SYNC FAILED: Status ${response.statusCode}");
        debugPrint("❌ BODY: ${response.body}");

        String errorMessage = response.statusCode == null
            ? 'Cannot reach the backend. Check your connection and server.'
            : 'Registration failed (HTTP ${response.statusCode}).';

        // Safely check for message in body
        if (response.body != null &&
            response.body is Map &&
            response.body['message'] != null) {
          errorMessage = response.body['message'];
        }

        databaseRejected = response.statusCode == 400;
        throw Exception(errorMessage);
      }
    } catch (e) {
      var message = _errorMessage(e);
      if (createdUser != null && !databaseSaved) {
        if (!databaseRequestStarted || databaseRejected) {
          try {
            await createdUser.delete();
            _authService.logout();
            message +=
                ' The new Firebase account was deleted. Please register again.';
          } catch (cleanupError) {
            message +=
                ' Account cleanup failed: ${_errorMessage(cleanupError)}';
          }
        } else {
          message +=
              ' Database save could not be confirmed. The Firebase account was retained because the server may have saved it before the connection failed.';
        }
      }
      _showMessage(
        'Registration failed',
        message,
        duration: Duration(seconds: 10),
      );
    } finally {
      _authService.finishSignIn();
      isLoading(false);
    }
  }

  Future<void> signIn(String email, String password) async {
    if (isLoading.value) return;
    if (!GetUtils.isEmail(email.trim())) {
      _showMessage('Sign in', 'Enter a valid email address.');
      return;
    }
    if (password.isEmpty) {
      _showMessage('Sign in', 'Enter your password.');
      return;
    }
    isLoading(true);
    _authService.beginSignIn();
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;
      if (user == null) throw Exception('Please sign in again.');
      await _completeBackendSession(user);
    } catch (e) {
      _showMessage('Couldn’t sign in', _errorMessage(e));
    } finally {
      _authService.finishSignIn();
      isLoading(false);
    }
  }

  Future<void> _completeBackendSession(User user, {String? destination}) async {
    final String? idToken = await user.getIdToken(true);
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Missing Firebase token. Please sign in again.');
    }

    final response = await _connect.post(
      '$_baseUrl/session',
      {"idToken": idToken, "firebaseUid": user.uid},
      headers: {"Authorization": "Bearer $idToken"},
    );
    if (_auth.currentUser?.uid != user.uid) return;

    if (response.status.isOk && response.body != null) {
      if (response.body['data'] != null) {
        // replaceUser ensures the profile is a fresh copy from the server,
        // not merged with a stale cache from a previous session.
        _authService.replaceUser(
          Map<String, dynamic>.from(response.body['data']),
        );
      }
      await _syncProfileCache(idToken);
      if (_auth.currentUser?.uid != user.uid) return;
      _authService.token.value = idToken;
      _authService.isLoggedIn.value = true;
      final next = destination ?? _authService.postSignInRoute ?? Routes.HOME;
      _authService.postSignInRoute = null;
      Get.offAllNamed(next);
      return;
    }

    await _auth.signOut();
    _authService.logout();
    final body = response.body;
    throw Exception(
      body is Map && body['message'] is String
          ? body['message']
          : 'Could not verify the backend session (HTTP ${response.statusCode ?? "unavailable"}).',
    );
  }

  Future<void> _syncProfileCache(String? idToken) async {
    if (idToken == null || idToken.isEmpty) return;

    try {
      final response = await _connect.get(
        '$_baseUrl/profile',
        headers: {"Authorization": "Bearer $idToken"},
      );

      if (!response.status.isOk || response.body == null) return;

      final profile = response.body['data'];
      if (profile is! Map) return;

      final merged = Map<String, dynamic>.from(_authService.userProfile);
      merged.addAll(Map<String, dynamic>.from(profile));
      _authService.setUser(merged);
    } catch (_) {
      // Profile sync is best-effort; signup/signin should still continue.
    }
  }
}
