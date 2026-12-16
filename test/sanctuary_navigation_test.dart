import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/data/models/book_model.dart';
import 'package:church_app/app/data/models/event_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/books_repository.dart';
import 'package:church_app/app/data/services/events_repository.dart';
import 'package:church_app/app/data/services/offline_media_service.dart';
import 'package:church_app/app/modules/events/controllers/events_controller.dart';
import 'package:church_app/app/modules/store/controllers/store_controller.dart';
import 'package:church_app/app/modules/store/views/store_view.dart';
import 'package:church_app/app/widgets/main_bottom_nav.dart';
import 'package:church_app/app/widgets/tab_shell.dart';

class _Session extends AuthService {
  // This fixture does not start Firebase listeners.
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Library extends Fake implements BooksRepository {
  @override
  Future<List<BookModel>> getBooks() async => [
    BookModel(
      id: 'b1',
      title: 'Community prayer',
      author: 'Church',
      price: '0',
      imageUrl: '',
      category: 'Prayer',
      isPurchased: true,
    ),
  ];
}

class _Calendar extends EventsRepository {
  @override
  Future<List<EventModel>> getEvents() async => [];
}

void main() {
  testWidgets(
    'Book detail survives a tab switch and follows live theme changes',
    (tester) async {
      Get.testMode = true;
      Get.put<AuthService>(_Session());
      Get.put<BooksRepository>(_Library());
      Get.put(OfflineMediaService());
      Get.put<EventsRepository>(_Calendar());
      Get.put(EventsController());
      Get.put(StoreController());
      final mode = ValueNotifier(ThemeMode.dark);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: mode,
          builder: (_, m, __) => GetMaterialApp(
            theme: const Sanctuary(false).theme,
            darkTheme: const Sanctuary(true).theme,
            themeMode: m,
            home: const TabShell(initial: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Community prayer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Community prayer'));
      await tester.pumpAndSettle();
      expect(find.byType(BookDetails), findsOneWidget);
      Finder tab(String s) => find.descendant(
        of: find.byType(MainBottomNav),
        matching: find.text(s),
      );
      await tester.tap(tab('Events'));
      await tester.pumpAndSettle();
      expect(find.text('No regular events'), findsOneWidget);
      await tester.tap(tab('Books'));
      await tester.pumpAndSettle();
      expect(find.byType(BookDetails), findsOneWidget);
      for (final next in [ThemeMode.light, ThemeMode.dark]) {
        mode.value = next;
        await tester.pumpAndSettle();
        final ctx = tester.element(find.byType(BookDetails));
        expect(
          Theme.of(ctx).scaffoldBackgroundColor,
          Sanctuary(next == ThemeMode.dark).background,
        );
      }
      await tester.tap(tab('Books'));
      await tester.pumpAndSettle();
      expect(find.byType(BookDetails), findsNothing);
      expect(find.text('Community prayer'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      mode.dispose();
      Get.reset();
    },
  );
}
