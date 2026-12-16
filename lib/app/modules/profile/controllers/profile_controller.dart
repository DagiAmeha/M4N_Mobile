import 'package:church_app/app/widgets/app_feedback.dart';
import 'dart:io';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/profile_repository.dart';
import '../../../data/models/event_registration_model.dart';

class ProfileController extends GetxController {
  final repository = Get.find<ProfileRepository>();
  final authService = Get.find<AuthService>();

  var isLoading = true.obs;

  // Profile Data
  var username = "".obs;
  var email = "".obs;
  var phone = "".obs;
  var profileImage = "".obs;

  DateTime? get joinedAt => DateTime.tryParse(
    authService.userProfile['createdAt']?.toString() ?? '',
  )?.toLocal();

  bool get isAdmin =>
      authService.userProfile['role'] == 'admin' ||
      authService.userProfile['is_admin'] == true;

  // Stats Data
  var totalDonations = 0.0.obs;
  var eventsRegistered = 0.obs;
  var isPremium = false.obs;
  var isUploadingImage = false.obs;
  var eventHistory = <EventRegistrationModel>[].obs;

  final ImagePicker _picker = ImagePicker();

  @override
  void onInit() {
    super.onInit();
    // Pre-fill from cache immediately so the UI isn't empty on first open.
    _loadFromCache();
    fetchProfileData();
  }

  /// Populates fields instantly from the locally cached profile so the UI
  /// shows something useful while the network request is in-flight.
  void _loadFromCache() {
    final cached = authService.userProfile;
    if (cached.isEmpty) return;
    username.value = cached['username']?.toString() ?? '';
    email.value =
        cached['email']?.toString() ??
        FirebaseAuth.instance.currentUser?.email ??
        '';
    phone.value = cached['phone_number']?.toString() ?? '';
    profileImage.value = cached['profile_image']?.toString() ?? '';
    isPremium.value = cached['is_premium'] == true;
  }

  Future<void> updateProfileDetails({String? username, String? phone}) async {
    final account = authService.signedInUserId;
    final profile = await repository.updateProfileDetails(
      username: username,
      phone: phone,
    );
    if (isClosed || authService.signedInUserId != account) return;
    authService.setUser(profile);
    _loadFromCache();
  }

  final error = RxnString();

  Future<void> fetchProfileData() async {
    final account = authService.signedInUserId;
    bool currentAccount() => !isClosed && authService.signedInUserId == account;
    error.value = null;
    isLoading(true);
    try {
      // The user details are essential; stats and event history are optional.
      // A missing auxiliary endpoint must not hide a valid profile.
      final profileDetails = await repository.getProfileDetails();
      if (!currentAccount()) return;
      if (profileDetails == null) {
        throw StateError('Profile response contained no user');
      }

      if (profileDetails.isNotEmpty) {
        authService.setUser(profileDetails);
        _loadFromCache();
      }

      isLoading(false);

      try {
        final profileStats = await repository.getProfileStats();
        if (!currentAccount()) return;
        if (profileStats != null) {
          totalDonations.value = (profileStats['total_donations'] ?? 0)
              .toDouble();
          eventsRegistered.value = profileStats['events_registered'] ?? 0;
          isPremium.value = profileStats['is_premium'] == true;
          authService.setUser({'is_premium': isPremium.value});
        }
      } catch (e) {
        debugPrint('Profile stats unavailable: $e');
      }

      try {
        final myEvents = await repository.getMyEventHistory();
        if (!currentAccount()) return;
        eventHistory.assignAll(myEvents);
        eventHistory.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        // Keep events registered count accurate even when stats lags behind.
        eventsRegistered.value = eventHistory.length;
      } catch (e) {
        debugPrint('Event history unavailable: $e');
      }
    } catch (e) {
      debugPrint('Profile details unavailable: $e');
      if (!currentAccount()) return;
      error.value = username.value.isEmpty
          ? 'Unable to refresh your profile.'
          : null;
    } finally {
      if (currentAccount()) isLoading(false);
    }
  }

  Future<void> pickAndUploadProfileImage() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked == null) return;

      isUploadingImage(true);
      final updatedProfile = await repository.uploadProfileImage(
        File(picked.path),
      );

      if (updatedProfile == null) {
        showAppFeedback('Upload Failed', 'Could not update profile picture.');
        return;
      }

      profileImage.value = (updatedProfile['profile_image'] ?? '').toString();
      authService.setUser(updatedProfile);
      showAppFeedback('Success', 'Profile picture updated successfully.');
    } catch (_) {
      showAppFeedback('Error', 'Could not update profile picture.');
    } finally {
      isUploadingImage(false);
    }
  }

  Future<void> logout() => authService.signOut();
}
