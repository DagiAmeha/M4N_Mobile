import 'package:flutter_test/flutter_test.dart';
import 'package:church_app/app/core/utils/payment_return.dart';
import 'package:church_app/app/core/utils/website_checkout.dart';

void main() {
  test('old membership sign-in links lead to free teachings', () {
    final signIn = Uri.parse(signInRouteFor('/subscriptions?plan=annual-123'));
    expect(signIn.queryParameters['next'], '/sermons');
    expect(
      paymentSignInDestination('/subscriptions?plan=annual-123&status=success'),
      '/sermons',
    );
    expect(paymentSignInDestination('/subscriptions?plan=/store'), '/sermons');
  });

  test('payment details survive sign-in and untrusted parameters are removed', () {
    final route =
        '/payment-result?type=donation&reference=church-don-123&status=pending';
    final destination = paymentSignInDestination(route);
    expect(Uri.parse(destination!).queryParameters, {
      'type': 'donation',
      'reference': 'church-don-123',
      'status': 'pending',
    });
    expect(
      Uri.parse(signInRouteFor(route)).queryParameters['next'],
      destination,
    );
    expect(
      paymentSignInDestination(
        '/payment-result?status=evil&reference=../secret&next=https://evil.test',
      ),
      '/payment-result',
    );
  });

  test('returning to the app preserves the reference through sign-in', () {
    final destination = paymentSignInDestination(
      '/payment-complete?type=book&reference=book-ref&status=pending',
    );
    expect(Uri.parse(destination!).path, '/payment-result');
    expect(Uri.parse(destination).queryParameters, {
      'type': 'book',
      'reference': 'book-ref',
      'status': 'pending',
    });
    expect(Uri.parse(paymentHandoffRoute(destination)).path, '/payment-return');
  });

  test('donation verifier and payment results reject spoofed returns', () {
    expect(
      paymentVerificationReference(
        'https://app.mfni.church/api/donations/verify/don-123',
        'donation',
      ),
      'don-123',
    );
    expect(
      paymentVerificationReference(
        'https://app.mfni.church/api/donations/verify/don-123',
        'book',
      ),
      isNull,
    );
    expect(
      paymentCheckoutResult(
        'https://mfni.church/portal/#/payment-result?type=book&reference=ref-1&status=success',
      )?.reference,
      'ref-1',
    );
    for (final url in [
      'https://checkout.chapa.co/payment-result?type=book&reference=ref-1&status=success',
      'https://mfni.church/elsewhere/#/payment-result?type=book&reference=ref-1&status=success',
      'https://mfni.church/portal/#/payment-result?type=subscription&reference=ref-1&status=success',
      'https://mfni.church/portal/#/payment-result?type=book&status=success',
    ]) {
      expect(paymentCheckoutResult(url), isNull, reason: url);
    }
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
