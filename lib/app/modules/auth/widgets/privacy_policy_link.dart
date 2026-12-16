import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/website_checkout.dart';
import '../../../widgets/app_feedback.dart';

Future<void> openPrivacyPolicy() async {
  try {
    final policy = Uri.parse(websitePortalUrl).resolve('privacy.html');
    if (await launchUrl(policy, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Use the same message for invalid configuration and unavailable browsers.
  }
  showAppFeedback(
    'Privacy policy',
    'Couldn’t open the privacy policy. Try again.',
  );
}

class PrivacyPolicyLink extends StatelessWidget {
  const PrivacyPolicyLink({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: openPrivacyPolicy,
    child: const Text('Privacy policy'),
  );
}
