import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/link.dart';

import '../core/utils/website_checkout.dart';

class ReturnToAppButton extends StatelessWidget {
  const ReturnToAppButton({
    super.key,
    required this.type,
    required this.reference,
    required this.status,
  });

  final String type, reference, status;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Link(
        uri: browserPaymentAppLink(type, reference: reference, status: status),
        target: LinkTarget.self,
        builder: (context, followLink) => FilledButton(
          onPressed: followLink,
          child: const Text('Return to app'),
        ),
      ),
      if (defaultTargetPlatform == TargetPlatform.android)
        Link(
          uri: paymentAppSchemeLink(type, reference: reference, status: status),
          target: LinkTarget.self,
          builder: (context, followLink) => TextButton(
            onPressed: followLink,
            child: const Text('App not opening? Try this link'),
          ),
        ),
    ],
  );
}
