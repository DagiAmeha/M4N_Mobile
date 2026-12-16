import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:church_app/app/widgets/app_feedback.dart';
import '../../../core/utils/website_checkout.dart';
import '../../../data/mock_data.dart';
import '../../../data/models/book_model.dart';
import '../../../data/services/books_repository.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/offline_books_service.dart';
import '../../../routes/app_routes.dart';

class StoreController extends GetxController {
  final booksRepository = Get.find<BooksRepository>();
  final authService = Get.find<AuthService>();
  OfflineBooksService? get downloads => Get.isRegistered<OfflineBooksService>()
      ? Get.find<OfflineBooksService>()
      : null;

  var isCartView = true.obs;
  var isLoading = true.obs;
  final error = RxnString();
  var allBooks = <BookModel>[].obs;
  bool get canBuyBooks => kIsWeb || nativeWebsiteCheckoutEnabled;

  String get _account =>
      (authService.userProfile['firebaseUid'] ??
              authService.userProfile['id'] ??
              '')
          .toString();

  // 🔥 RESTORED: The missing Verse variables for the UI
  var dailyVerse = "".obs;
  var dailyVerseRef = "".obs;
  var dailyVerseBg = "".obs;

  @override
  void onInit() {
    super.onInit();
    _loadDailyVerse(); // Initialize header data
    fetchStoreData(); // Fetch API data
  }

  // Load from Mock for now as discussed for App 8 logic
  void _loadDailyVerse() {
    final verses = MockDatabase.dailyVerseCards;
    if (verses.isNotEmpty) {
      final now = DateTime.now();
      final dayIndex = now.difference(DateTime(now.year, 1, 1)).inDays;
      final selected = verses[dayIndex % verses.length];
      dailyVerse.value = selected['text'] ?? MockDatabase.dailyVerse;
      dailyVerseRef.value = selected['ref'] ?? MockDatabase.dailyVerseRef;
      dailyVerseBg.value = selected['bg'] ?? MockDatabase.dailyVerseBg;
    }
  }

  Future<void> fetchStoreData() async {
    final account = _account;
    error.value = null;
    isLoading(true);
    try {
      final books = await booksRepository.getBooks();
      if (account == _account && !isClosed) {
        allBooks.assignAll(books);
      }
    } catch (e) {
      if (account == _account && !isClosed) {
        error.value = 'Unable to load the library.';
      }
    } finally {
      if (account == _account && !isClosed) isLoading(false);
    }
  }

  Future<void> buyBook(BookModel book) async {
    if (!canBuyBooks || isLoading.value || book.isPurchased) return;
    if (!authService.isLoggedIn.value || _account.isEmpty) {
      Get.toNamed(Routes.SIGN_IN);
      return;
    }

    final account = _account;
    isLoading(true);
    try {
      if (!kIsWeb) {
        if (!await openWebsiteCheckout(bookId: book.id)) {
          throw StateError('Could not open the website checkout.');
        }
        return;
      }
      final url = await booksRepository.startPayment(book.id);
      if (_account != account || isClosed) return;
      if (url == null) {
        showAppFeedback('Book purchase', 'bookAlreadyOwned'.tr);
        await _syncOwnedBook(account, book.id).catchError((Object _) => false);
        return;
      }
      if (!await launchUrl(url, webOnlyWindowName: '_self')) {
        throw StateError('Could not open payment checkout.');
      }
    } catch (e) {
      showAppFeedback("Payment Error", e, type: AppFeedbackType.error);
    } finally {
      isLoading(false);
    }
  }

  Future<bool> _syncOwnedBook(String account, String bookId) async {
    if (!authService.isLoggedIn.value || _account != account || isClosed) {
      return false;
    }
    final owned = await booksRepository.getOwnedBook(bookId);
    if (owned == null || _account != account || isClosed) return false;
    final index = allBooks.indexWhere((book) => book.id == bookId);
    if (index < 0) {
      allBooks.add(owned);
    } else {
      allBooks[index] = owned;
    }
    return true;
  }

  void readBook(String bookId) {
    if (kIsWeb || downloads == null) return;
    Get.toNamed(Routes.BOOK_READER, arguments: bookId);
  }

  Future<void> downloadBook(BookModel book) async {
    final library = downloads;
    final owner = library?.owner;
    if (library == null || owner == null) return;
    if (!book.isPurchased) {
      showAppFeedback(
        'Access denied',
        'Purchase access before downloading this book.',
        type: AppFeedbackType.warning,
      );
      return;
    }
    try {
      if (await library.download(book) && library.owner == owner && !isClosed) {
        showAppFeedback(
          'offlineSaved'.tr,
          'offlineBookSaved'.tr,
          type: AppFeedbackType.success,
        );
      }
    } catch (e) {
      if (library.owner != owner || isClosed) return;
      showAppFeedback(
        'downloadFailed'.tr,
        e is BookAccessException ? e.messageKey.tr : 'offlineDownloadRetry'.tr,
      );
    }
  }

  List<BookModel> get purchasedBooks {
    if (kIsWeb || !authService.isLoggedIn.value) return [];
    return <String, BookModel>{
      for (final item in downloads?.entries ?? []) item.book.id: item.book,
      for (final book in allBooks)
        if (book.isPurchased) book.id: book,
    }.values.toList();
  }

  List<BookModel> get availableBooks =>
      allBooks.where((b) => !b.isPurchased).toList();
  void toggleView(bool val) => isCartView.value = val;
}
