import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../widgets/main_bottom_nav.dart';
import '../controllers/donation_controller.dart';
import 'donation_information.dart';
import '../../../core/branding.dart';

class DonationView extends GetView<DonationController> {
  const DonationView({super.key});

  static const _amounts = [100, 500, 1000, 5000];

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const DonationInformationPage();
    final colors = Sanctuary.of(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(QuietIcons.caretLeft),
          onPressed: MainBottomNav.backOrHome,
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/images/MissionForNation.png',
                    height: 96,
                    semanticLabel: 'Mission For Nation logo',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    AppBrand.ministry,
                    textAlign: TextAlign.center,
                    style: colors.display().copyWith(color: colors.goldText),
                  ),
                  Text(
                    'SUPPORT OUR MINISTRY',
                    textAlign: TextAlign.center,
                    style: colors.subtitle().copyWith(color: colors.secondary),
                  ),
                  const SizedBox(height: 32),
                  Text('Select gift amount', style: colors.label()),
                  const SizedBox(height: 12),
                  Obx(() {
                    final selected = controller.selectedAmount.value;
                    final busy = controller.isLoading.value;
                    return LayoutBuilder(
                      builder: (context, box) => Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final amount in _amounts)
                            SizedBox(
                              width: (box.maxWidth - 12) / 2,
                              child: Semantics(
                                selected: selected == amount,
                                child: FilledButton(
                                  onPressed: busy
                                      ? null
                                      : () => controller.selectAmount(amount),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 70),
                                    backgroundColor: selected == amount
                                        ? colors.gold
                                        : colors.input,
                                    foregroundColor: selected == amount
                                        ? colors.onGold
                                        : colors.text,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: Text('$amount ETB'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 26),
                  Obx(() {
                    final busy = controller.isLoading.value;
                    final error = controller.error.value;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: controller.amountController,
                          enabled: !busy,
                          onChanged: controller.editAmount,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Custom amount',
                            hintText: 'Enter amount',
                            suffixText: 'ETB',
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: controller.messageController,
                          enabled: !busy,
                          maxLines: 2,
                          maxLength: 1000,
                          decoration: const InputDecoration(
                            labelText: 'Note / Purpose',
                            hintText: 'ለወንጌል ስርጭት ስጦታ',
                            prefixIcon: Icon(QuietIcons.notePencil),
                            counterText: '',
                          ),
                        ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                error,
                                style: colors.bodySmall().copyWith(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 28),
                        FilledButton(
                          onPressed: busy ? null : controller.startDonation,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 56),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            busy ? 'Opening checkout…' : 'Give securely',
                          ),
                        ),
                      ],
                    );
                  }),
                  const SizedBox(height: 12),
                  Text(
                    'Powered by Chapa',
                    textAlign: TextAlign.center,
                    style: colors.caption(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
