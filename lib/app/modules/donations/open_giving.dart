import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/sanctuary.dart';
import '../../core/theme/sanctuary_icons.dart';
import '../../routes/app_routes.dart';
import '../../widgets/website_purchase_notice.dart';

Future<void> openGivingPage({BuildContext? context}) async {
  if (kIsWeb) {
    Get.toNamed(Routes.DONATIONS);
    return;
  }
  final sheetContext = context ?? Get.overlayContext;
  if (sheetContext == null) return;
  await showModalBottomSheet<void>(
    context: sheetContext,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Sanctuary.of(sheetContext).card,
    constraints: BoxConstraints(
      maxWidth: 640,
      maxHeight: MediaQuery.sizeOf(sheetContext).height * .85,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => const GivingInformationSheet(),
  );
}

class GivingInformationSheet extends StatelessWidget {
  const GivingInformationSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: colors.gold,
              shape: BoxShape.circle,
            ),
            child: Icon(QuietIcons.handHeart, size: 36, color: colors.onGold),
          ),
          const SizedBox(height: 20),
          Text(
            'Support Mission For Nation',
            textAlign: TextAlign.center,
            style: colors.heading('Support Mission For Nation'),
          ),
          const SizedBox(height: 16),
          const WebsitePurchaseNotice.donation(),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('close'.tr),
          ),
        ],
      ),
    );
  }
}
