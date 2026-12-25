import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../core/theme/sanctuary.dart';

/// Purchase information for the reader app. Tapping the emphasized address
/// copies it; it never opens the external checkout.
class WebsitePurchaseNotice extends StatefulWidget {
  const WebsitePurchaseNotice.books({super.key})
    : messageKey = 'bookReaderAccess';
  const WebsitePurchaseNotice.membership({super.key})
    : messageKey = 'membershipReaderAccess';
  const WebsitePurchaseNotice.donation({super.key})
    : messageKey = 'donationWebsiteInformation';

  final String messageKey;
  static const website = 'mfni.church/portal';

  @override
  State<WebsitePurchaseNotice> createState() => _WebsitePurchaseNoticeState();
}

class _WebsitePurchaseNoticeState extends State<WebsitePurchaseNotice> {
  late final TapGestureRecognizer _websiteTap;

  @override
  void initState() {
    super.initState();
    _websiteTap = TapGestureRecognizer()..onTap = _copyWebsite;
  }

  Future<void> _copyWebsite() async {
    await Clipboard.setData(
      const ClipboardData(text: WebsitePurchaseNotice.website),
    );
    if (!mounted) return;
    final colors = Sanctuary.of(context);
    // Use the app overlay so the confirmation stays above the Give sheet.
    Get.closeCurrentSnackbar();
    Get.rawSnackbar(
      messageText: Text(
        'Copied',
        style: colors.body().copyWith(color: colors.text),
      ),
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: colors.card,
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
      duration: const Duration(milliseconds: 1400),
      animationDuration: const Duration(milliseconds: 180),
    );
  }

  @override
  void dispose() {
    _websiteTap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final parts = widget.messageKey.tr.split('@website');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.input,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.goldText.withValues(alpha: .25)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                for (var i = 0; i < parts.length; i++) ...[
                  if (i > 0)
                    TextSpan(
                      text: WebsitePurchaseNotice.website,
                      semanticsLabel:
                          '${WebsitePurchaseNotice.website}. Tap to copy website address.',
                      style: TextStyle(
                        color: colors.goldText,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: colors.goldText,
                        decorationThickness: 1.5,
                      ),
                      recognizer: _websiteTap,
                    ),
                  TextSpan(text: parts[i]),
                ],
              ],
            ),
            textAlign: TextAlign.center,
            style: colors.body(parts.join(WebsitePurchaseNotice.website)),
          ),
          const SizedBox(height: 12),
          Text(
            'Tap the website address to copy',
            textAlign: TextAlign.center,
            style: colors.caption(),
          ),
        ],
      ),
    );
  }
}
