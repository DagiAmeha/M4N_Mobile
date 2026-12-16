import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/utils/website_checkout.dart';
import 'package:church_app/app/data/models/book_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/books_repository.dart';
import 'package:church_app/app/modules/store/controllers/store_controller.dart';
import 'package:church_app/app/modules/store/views/store_view.dart';
import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Library extends Fake implements BooksRepository {
  bool owned = false;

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

void main() {
  testWidgets(
    'mobile checkout opens the website and API refresh unlocks the book',
    (tester) async {
      Get.testMode = true;
      addTearDown(Get.reset);
      final session = Get.put<AuthService>(_Session());
      session.isLoggedIn.value = true;
      session.userProfile['id'] = 'member';
      final library = _Library();
      Get.put<BooksRepository>(library);
      final store = Get.put(StoreController());
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final launches = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        launches.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        GetMaterialApp(
          translations: PremiumStrings(),
          locale: const Locale('en', 'US'),
          theme: const Sanctuary(false).theme,
          home: BookDetails(library.book, store),
        ),
      );
      await tester.pumpAndSettle();

      final buy = find.text('Buy · 100 ETB');
      if (nativeWebsiteCheckoutEnabled) {
        await tester.ensureVisible(buy);
        await tester.tap(buy);
        await tester.pumpAndSettle();
        expect(
          launches.single.arguments['url'],
          'https://mfni.church/portal/#/book-checkout?book=book-1',
        );
        expect(launches.single.arguments['useWebView'], false);
      } else {
        expect(buy, findsNothing);
        expect(find.text('Refresh My Library'), findsOneWidget);
        expect(find.byType(WebsitePurchaseNotice), findsOneWidget);
        expect(
          find.text(
            'To purchase books, visit mfni.church/portal in your browser. Then sign in to this app with the same account to read or download your books.',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(launches, isEmpty);
      }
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
