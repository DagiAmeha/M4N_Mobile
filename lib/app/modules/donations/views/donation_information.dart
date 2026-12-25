import 'package:flutter/material.dart';

import '../../../core/branding.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../widgets/main_bottom_nav.dart';
import '../../../widgets/website_purchase_notice.dart';

class DonationInformation extends StatelessWidget {
  const DonationInformation({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(QuietIcons.handHeart, color: colors.goldText, size: 44),
          const SizedBox(height: 16),
          Text('GIVE', style: colors.heading()),
          const SizedBox(height: 8),
          Text(
            AppBrand.ministry,
            style: colors.overline(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          const WebsitePurchaseNotice.donation(),
        ],
      ),
    );
  }
}

class DonationInformationPage extends StatelessWidget {
  const DonationInformationPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(QuietIcons.caretLeft),
        onPressed: MainBottomNav.backOrHome,
      ),
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: const DonationInformation(),
        ),
      ),
    ),
  );
}
