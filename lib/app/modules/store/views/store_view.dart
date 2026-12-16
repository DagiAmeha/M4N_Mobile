import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/link.dart';
import '../../../data/models/book_model.dart';
import '../../../routes/app_routes.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../../widgets/website_purchase_notice.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/website_checkout.dart';
import '../../sermon/views/downloads_view.dart';
import '../controllers/store_controller.dart';

class StoreView extends StatefulWidget {
  const StoreView({super.key, this.showLibrary = false});
  final bool showLibrary;
  @override
  State<StoreView> createState() => _StoreState();
}

class _StoreState extends State<StoreView> {
  final c = Get.find<StoreController>();
  late bool owned = !kIsWeb && widget.showLibrary;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Obx(() {
      final books = owned ? c.purchasedBooks : c.allBooks;
      return ScreenScaffold(
        'Books',
        root: true,
        refresh: c.fetchStoreData,
        actions: [
          if (c.downloads != null)
            IconButton(
              tooltip: 'downloads'.tr,
              icon: const Icon(QuietIcons.downloadSimple),
              onPressed: () => DownloadsView.open(context),
            ),
        ],
        children: [
          if (!kIsWeb)
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('All Books')),
                ButtonSegment(value: true, label: Text('My Library')),
              ],
              selected: {owned},
              onSelectionChanged: (selection) =>
                  setState(() => owned = selection.single),
            ),
          const SizedBox(height: 12),
          StateView(
            loading: c.isLoading.value && books.isEmpty,
            error: books.isEmpty ? c.error.value : null,
            empty: books.isEmpty,
            title: owned ? 'No purchased books yet' : 'No books available',
            hint: owned
                ? 'Books you purchase appear here.'
                : 'Pull down to refresh the catalog.',
            retry: c.fetchStoreData,
            onEmpty: owned ? () => setState(() => owned = false) : null,
            action: owned ? 'Browse books' : 'Refresh',
            content: LayoutBuilder(
              builder: (context, box) {
                final width = (box.maxWidth - 16) / 2;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final b in books)
                      SizedBox(
                        width: width,
                        child: SurfaceCard(
                          padding: 8,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BookDetails(b, c),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 2 / 3,
                                child: cover(b.imageUrl, radius: 12),
                              ),
                              Text(
                                b.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.subtitle(b.title),
                              ),
                              Text(b.author, style: t.caption(b.author)),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      );
    });
  }
}

class BookCheckoutView extends StatelessWidget {
  const BookCheckoutView({
    super.key,
    required this.bookId,
    required this.controller,
  });

  final String? bookId;
  final StoreController controller;

  @override
  Widget build(BuildContext context) => Obx(() {
    final book = controller.allBooks.firstWhereOrNull(
      (book) => book.id == bookId,
    );
    if (book != null) return BookDetails(book, controller);
    return Scaffold(
      appBar: AppBar(title: const Text('Book checkout')),
      body: Center(
        child: StateView(
          loading: controller.isLoading.value,
          error: controller.error.value,
          empty: true,
          title: 'This book is unavailable',
          action: 'Browse books',
          retry: controller.fetchStoreData,
          onEmpty: () => Get.offAllNamed(Routes.STORE),
          content: const SizedBox.shrink(),
        ),
      ),
    );
  });
}

class BookDetails extends StatelessWidget {
  const BookDetails(this.book, this.c, {super.key});
  final BookModel book;
  final StoreController c;
  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Obx(() {
      final b = c.allBooks.firstWhere(
        (x) => x.id == book.id,
        orElse: () => book,
      );
      final signedIn = c.authService.isLoggedIn.value;
      final downloads = c.downloads;
      final saved = downloads?.entry(b.id);
      final owned = signedIn && (b.isPurchased || saved != null);
      final task = downloads?.task(b.id);
      final progress = task?.progress.value;
      return ScreenScaffold(
        'Book details',
        refresh: c.fetchStoreData,
        children: [
          Center(
            child: SizedBox(
              width: 160,
              height: 240,
              child: cover(b.imageUrl, radius: 12),
            ),
          ),
          const SizedBox(height: 20),
          Text(b.title, textAlign: TextAlign.center, style: t.heading(b.title)),
          Text(
            b.author,
            textAlign: TextAlign.center,
            style: t.caption(b.author),
          ),
          const SizedBox(height: 16),
          if (owned && kIsWeb) ...[
            AppParagraph(
              'bookAlreadyOwnedWeb'.tr,
              style: t.body('bookAlreadyOwnedWeb'.tr),
            ),
            Link(
              uri: paymentAppLink('book'),
              builder: (context, followLink) => FilledButton(
                onPressed: followLink,
                child: Text('openBookInApp'.tr),
              ),
            ),
          ] else if (owned)
            FilledButton(
              onPressed: () => c.readBook(b.id),
              child: Text(saved != null ? 'readBookOffline'.tr : 'Read book'),
            )
          else if (c.canBuyBooks || !signedIn)
            FilledButton(
              onPressed: c.isLoading.value
                  ? null
                  : !signedIn
                  ? () => Get.toNamed(Routes.SIGN_IN)
                  : () => c.buyBook(b),
              child: Text(
                !signedIn
                    ? 'Sign in'
                    : 'buyBookPrice'.trParams({'price': b.price}),
              ),
            ),
          if (!owned && !c.canBuyBooks) ...[
            const WebsitePurchaseNotice.books(),
            if (signedIn) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: c.isLoading.value ? null : c.fetchStoreData,
                child: Text('refreshLibrary'.tr),
              ),
            ],
          ],
          if (owned && downloads?.owner != null) ...[
            const SizedBox(height: 8),
            if (task != null)
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.removing
                              ? 'offlineRemoving'.tr
                              : progress == null
                              ? 'offlinePreparing'.tr
                              : 'offlineProgress'.trParams({
                                  'percent': '${(progress * 100).round()}',
                                }),
                          style: t.caption(),
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(value: progress),
                      ],
                    ),
                  ),
                  if (!task.removing)
                    IconButton(
                      tooltip: 'offlineCancel'.tr,
                      onPressed: task.cancel,
                      icon: const Icon(QuietIcons.x),
                    ),
                ],
              )
            else if (saved != null)
              OutlinedButton(
                onPressed: () => DownloadsView.open(context),
                child: Text('offlineSaved'.tr),
              )
            else
              OutlinedButton.icon(
                onPressed: () => c.downloadBook(b),
                icon: const Icon(QuietIcons.downloadSimple),
                label: Text('offlineBookDownload'.tr),
              ),
          ],
          if (b.description?.isNotEmpty == true) ...[
            const SizedBox(height: 20),
            Text(
              '“${b.description!.trim()}”',
              textAlign: TextAlign.center,
              style: t.quote(b.description!).copyWith(color: t.secondary),
            ),
          ],
        ],
      );
    });
  }
}
