import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import 'views/donation_information.dart';

Future<void> openGivingPage({BuildContext? context}) async {
  if (kIsWeb) {
    Get.toNamed(Routes.DONATIONS);
    return;
  }
  final sheetContext = context ?? Get.context;
  if (sheetContext == null) return;
  await showModalBottomSheet<void>(
    context: sheetContext,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: const DonationInformation(),
    ),
  );
}
