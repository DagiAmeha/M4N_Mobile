import 'package:flutter_test/flutter_test.dart';
import 'package:church_app/app/core/utils/payment_return.dart';
import 'package:church_app/app/core/utils/website_checkout.dart';

void main() {
  test('the selected membership plan survives web sign-in', () {
    final url = websiteCheckoutUrl(planId: 'annual-123');
    expect(url.fragment, '/subscriptions?plan=annual-123');
    final signIn = Uri.parse(signInRouteFor(url.fragment));
    expect(signIn.queryParameters['next'], url.fragment);
    expect(
      paymentSignInDestination('/subscriptions?plan=annual-123&status=success'),
      url.fragment,
    );
    expect(
      paymentSignInDestination('/subscriptions?plan=/store'),
      '/subscriptions',
    );
  });

  test('extracts book references only from the API verifier', () {
    expect(
      bookPaymentReference(
        'https://app.mfni.church/api/payments/book/verify/church-tx-123?status=ignored',
      ),
      'church-tx-123',
    );
    for (final url in [
      'https://checkout.chapa.co/api/payments/book/verify/church-tx-123',
      'https://app.mfni.church/api/payments/subscription/verify/church-tx-123',
      'https://app.mfni.church/api/payments/book/verify/ref%2Fnested',
      'https://app.mfni.church/payment-result?status=success',
    ]) {
      expect(bookPaymentReference(url), isNull, reason: url);
    }
  });

  test('accepts final results only on trusted return pages', () {
    expect(
      paymentReturnStatus(
        'https://mfni.church/portal/#/payment-result?status=success',
      ),
      'success',
    );
    expect(
      paymentReturnStatus(
        'https://app.mfni.church/#/payment-result?status=failed',
      ),
      'failed',
    );
    expect(
      paymentReturnStatus(
        'https://app.mfni.church/payment-result?status=pending',
      ),
      'pending',
    );
    expect(
      paymentReturnStatus('https://checkout.chapa.co/payment-success'),
      isNull,
    );
    expect(
      paymentReturnStatus(
        'https://untrusted.test/payment-result?status=success',
      ),
      isNull,
    );
    expect(
      paymentReturnStatus(
        'https://app.mfni.church/api/payments/book/verify/ref',
      ),
      isNull,
    );
    expect(paymentReturnStatus('about:blank'), isNull);
  });

  test(
    'the app link carries only a destination and sign-in accepts local routes',
    () {
      expect(
        paymentAppLink('book').toString(),
        'https://app.mfni.church/payment-complete?type=book',
      );
      expect(paymentAccountRoute('book'), '/store?library=1');
      expect(
        paymentSignInDestination('/store?library=1&status=success'),
        '/store?library=1',
      );
      expect(paymentSignInDestination('//other.example/subscriptions'), isNull);
      expect(
        paymentSignInDestination('https://mfni.church/subscriptions'),
        isNull,
      );
    },
  );
}
