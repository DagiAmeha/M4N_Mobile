import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../core/utils/payment_return.dart';

class PaymentWebView extends StatefulWidget {
  const PaymentWebView({super.key, this.verifyBookPayment});

  final Future<String?> Function(String reference)? verifyBookPayment;

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController _controller;
  bool _verifying = false;
  bool _returning = false;

  Future<void> _verifyBookReturn(String reference) async {
    if (_verifying || _returning || !mounted) return;
    setState(() => _verifying = true);
    String? status;
    try {
      status = await widget.verifyBookPayment!(reference);
    } catch (_) {
      // Let the caller refresh the library when confirmation is unavailable.
    }
    if (!mounted) return;
    if (ModalRoute.isCurrentOf(context) != true) {
      setState(() => _verifying = false);
      return;
    }
    _returning = true;
    Navigator.of(context).pop(
      status == 'success'
          ? true
          : status == 'failed'
          ? false
          : null,
    );
  }

  @override
  void initState() {
    super.initState();
    final String url = Get.arguments;

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (!request.isMainFrame) return NavigationDecision.navigate;
            if (widget.verifyBookPayment != null) {
              final reference = bookPaymentReference(request.url);
              if (reference == null) return NavigationDecision.navigate;
              _verifyBookReturn(reference);
              return NavigationDecision.prevent;
            }
            final status = paymentReturnStatus(request.url);
            if (status == 'success' || status == 'failed') {
              Get.back(result: status == 'success');
              return NavigationDecision.prevent;
            }

            // Let Chapa navigate normally, including reaching the backend /verify endpoint
            return NavigationDecision.navigate;
          },
          onPageStarted: (url) {
            if (widget.verifyBookPayment == null) return;
            final reference = bookPaymentReference(url);
            if (reference != null) _verifyBookReturn(reference);
          },
        ),
      )
      ..loadRequest(Uri.parse(url));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.setBackgroundColor(Sanctuary.of(context).background);
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text("Secure Payment"),
        backgroundColor: ThemeProvider.colors.gold,
        foregroundColor: ThemeProvider.colors.onGold,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          WebViewWidget(controller: _controller),
          if (_verifying)
            const ColoredBox(
              color: Colors.black54,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
