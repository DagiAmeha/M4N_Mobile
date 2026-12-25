import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/data/models/book_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/books_repository.dart';
import 'package:church_app/app/data/services/payment_checkout_service.dart';
import 'package:church_app/app/modules/store/controllers/store_controller.dart';
import 'package:church_app/app/modules/store/views/store_view.dart';
import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'copy_website.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Library extends Fake implements BooksRepository {
  bool owned = false;
  int checkouts = 0;

  @override
  Future<Uri?> startPayment(String bookId) async {
    checkouts++;
    return Uri.https('checkout.chapa.co', '/checkout/book-1');
  }

  BookModel get book => BookModel(
    id: 'book-1',
    title: 'Community prayer',
    author: 'Church',
    price: '100',
    imageUrl: '',
    category: 'Prayer',
    isPurchased: owned,
  );

  @override
  Future<List<BookModel>> getBooks() async => [book];
}

class _Checkout extends Fake implements PaymentCheckoutService {
  Uri? opened;
  String? kind;
  @override
  Future<void> open(Uri url, {required String type}) async {
    opened = url;
    kind = type;
  }
}

void main() {
  testWidgets(
    'mobile book details only copy purchase instructions while website checkout remains available',
    (tester) async {
      Get.testMode = true;
      addTearDown(Get.reset);
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final session = Get.put<AuthService>(_Session());
      session.isLoggedIn.value = true;
      session.userProfile['id'] = 'member';
      final library = _Library();
      Get.put<BooksRepository>(library);
      final checkout =
          Get.put<PaymentCheckoutService>(_Checkout()) as _Checkout;
      final store = Get.put(StoreController());
      await tester.pumpWidget(
        GetMaterialApp(
          translations: PremiumStrings(),
          locale: const Locale('en', 'US'),
          theme: const Sanctuary(false).theme,
          home: BookDetails(library.book, store),
          getPages: [
            GetPage(
              name: '/payment-result',
              page: () => const Scaffold(body: Text('Payment result')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final buy = find.text('Buy · 100 ETB');
      if (kIsWeb) {
        await tester.ensureVisible(buy);
        await tester.tap(buy);
        await tester.pumpAndSettle();
        expect(library.checkouts, 1);
        expect(checkout.kind, 'book');
      } else {
        expect(buy, findsNothing);
        expect(find.byType(WebsitePurchaseNotice), findsOneWidget);
        await store.buyBook(library.book);
        expect(library.checkouts, 0);
        await tapWebsiteAddress(tester);
        expect(copied, 'mfni.church/portal');
        expect(find.text('Copied').hitTestable(), findsOneWidget);
        expect(checkout.opened, isNull);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
      }
      expect(find.text('Payment result'), findsNothing);
      expect(
        find.text('Complete payment on the website using the same account.'),
        findsNothing,
      );
      expect(find.text('Read book'), findsNothing);
      library.owned = true;
      await store.fetchStoreData();
      await tester.pumpAndSettle();
      expect(find.text('Read book'), findsOneWidget);
      expect(find.byType(WebsitePurchaseNotice), findsNothing);
      expect(buy, findsNothing);
    },
  );
}
