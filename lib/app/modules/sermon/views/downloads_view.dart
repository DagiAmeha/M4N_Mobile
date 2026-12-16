import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../data/models/downloaded_book.dart';
import '../../../data/models/offline_teaching.dart';
import '../../../data/services/offline_books_service.dart';
import '../../../data/services/offline_teachings_service.dart';
import '../../../routes/app_routes.dart';
import '../../../widgets/app_feedback.dart';
import '../../../widgets/detail_routes.dart';
import '../../../widgets/main_bottom_nav.dart';
import '../../../widgets/sanctuary_components.dart';

class DownloadsView extends StatelessWidget {
  const DownloadsView({super.key});

  static void open(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const DownloadsView()));
  }

  @override
  Widget build(BuildContext context) {
    final library = Get.find<OfflineTeachingsService>();
    final books = Get.isRegistered<OfflineBooksService>()
        ? Get.find<OfflineBooksService>()
        : null;
    return Obx(() {
      final items = library.entries;
      final tasks = library.tasks;
      final bookItems = books?.entries ?? const <DownloadedBook>[];
      final bookTasks = books?.tasks ?? const <BookDownloadTask>[];
      final signedIn = library.owner != null || books?.owner != null;
      final busy = library.loading.value || books?.loading.value == true;
      final failed = library.loadFailed.value;
      final booksFailed = books?.loadFailed.value == true;
      final empty =
          items.isEmpty &&
          tasks.isEmpty &&
          bookItems.isEmpty &&
          bookTasks.isEmpty;
      final active = tasks.map((task) => task.teaching.id).toSet();
      final activeBooks = bookTasks.map((task) => task.book.id).toSet();
      final size =
          items.fold<int>(0, (sum, item) => sum + item.byteCount) +
          bookItems.fold<int>(0, (sum, item) => sum + item.byteCount);
      return ScreenScaffold(
        'downloads'.tr,
        children: [
          if (size > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'downloadsSummary'.trParams({'size': _fileSize(size)}),
                style: Sanctuary.of(context).caption(),
              ),
            ),
          if (!signedIn)
            Text('signInToContinue'.tr)
          else ...[
            if (busy && empty) const Center(child: CircularProgressIndicator()),
            if (failed)
              TextButton(
                onPressed: library.retryLoad,
                child: Text('offlineLibraryRetry'.tr),
              ),
            if (booksFailed)
              TextButton(
                onPressed: books?.retryLoad,
                child: Text('offlineBooksRetry'.tr),
              ),
            if (empty && !busy && !failed && !booksFailed) _EmptyDownloads(),
            if (items.isNotEmpty || tasks.isNotEmpty)
              SectionHeader('teachings'.tr),
            for (final task in tasks)
              _DownloadProgress(
                key: ValueKey('active-${task.teaching.id}'),
                title: task.teaching.title,
                progress: task.progress,
                removing: task.removing,
                cancel: task.cancel,
              ),
            for (final item in items)
              if (!active.contains(item.teaching.id))
                _DownloadedRow(
                  key: ValueKey(item.teaching.id),
                  item: item,
                  open: () => openTeachingDetails(
                    context,
                    item.teaching,
                    fromDownloads: true,
                  ),
                  remove: () async {
                    try {
                      await library.remove(item.teaching.id);
                    } catch (_) {
                      if (context.mounted) {
                        showAppFeedback(
                          'downloads'.tr,
                          'offlineRemoveFailed'.tr,
                        );
                      }
                    }
                  },
                ),
            if (bookItems.isNotEmpty || bookTasks.isNotEmpty)
              SectionHeader('books'.tr),
            for (final task in bookTasks)
              _DownloadProgress(
                key: ValueKey('active-book-${task.book.id}'),
                title: task.book.title,
                progress: task.progress,
                removing: task.removing,
                cancel: task.cancel,
              ),
            for (final item in bookItems)
              if (!activeBooks.contains(item.book.id))
                _DownloadedBookRow(
                  key: ValueKey('book-${item.book.id}'),
                  item: item,
                  open: () =>
                      Get.toNamed(Routes.BOOK_READER, arguments: item.book.id),
                  remove: () async {
                    try {
                      await books!.remove(item.book.id);
                    } catch (_) {
                      if (context.mounted) {
                        showAppFeedback(
                          'downloads'.tr,
                          'offlineRemoveFailed'.tr,
                        );
                      }
                    }
                  },
                ),
          ],
        ],
      );
    });
  }
}

String _fileSize(int bytes) {
  final format = NumberFormat.decimalPatternDigits(
    decimalDigits: bytes >= 1024 * 1024 ? 1 : 0,
  );
  if (bytes >= 1024 * 1024) return '${format.format(bytes / (1024 * 1024))} MB';
  return '${format.format(bytes / 1024)} KB';
}

class _EmptyDownloads extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 52),
      child: Column(
        children: [
          Icon(QuietIcons.downloadSimple, size: 54, color: theme.goldText),
          const SizedBox(height: 14),
          Text('offlineEmpty'.tr, style: theme.heading('offlineEmpty'.tr)),
          const SizedBox(height: 8),
          Text('offlineEmptyHint'.tr, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () {
                  final tabs = TabScope.of(context);
                  if (tabs == null) {
                    Get.offNamed(Routes.SERMONS);
                  } else {
                    Navigator.pop(context);
                    tabs.select(Routes.SERMONS);
                  }
                },
                child: Text('teachings'.tr),
              ),
              OutlinedButton(
                onPressed: () => Get.offNamed('${Routes.STORE}?library=1'),
                child: Text('books'.tr),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress({
    super.key,
    required this.title,
    required this.progress,
    required this.removing,
    required this.cancel,
  });

  final String title;
  final RxnDouble progress;
  final bool removing;
  final VoidCallback cancel;

  @override
  Widget build(BuildContext context) => Obx(() {
    final value = progress.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SurfaceCard(
        padding: 12,
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Text(
                    removing
                        ? 'offlineRemoving'.tr
                        : value == null
                        ? 'offlinePreparing'.tr
                        : 'offlineProgress'.trParams({
                            'percent': '${(value * 100).round()}',
                          }),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: value),
                ],
              ),
            ),
            if (!removing)
              IconButton(
                tooltip: 'offlineCancel'.tr,
                onPressed: cancel,
                icon: const Icon(QuietIcons.x),
              ),
          ],
        ),
      ),
    );
  });
}

class _DownloadedRow extends StatelessWidget {
  const _DownloadedRow({
    super.key,
    required this.item,
    required this.open,
    required this.remove,
  });

  final DownloadedTeaching item;
  final VoidCallback open;
  final VoidCallback remove;

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    final teaching = item.teaching;
    final playable = item.license.permitsPlaybackAt(DateTime.now().toUtc());
    final thumbnail = item.thumbnail;
    final fallback = ColoredBox(
      color: theme.input,
      child: Icon(QuietIcons.speakerHigh, color: theme.goldText),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: 8,
        onTap: open,
        Row(
          children: [
            SizedBox(
              width: 92,
              height: 62,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: thumbnail == null
                    ? fallback
                    : Image.memory(
                        thumbnail,
                        cacheWidth: 240,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => fallback,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    teaching.title,
                    style: theme.subtitle(teaching.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    teaching.pastorName,
                    style: theme.caption(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    playable
                        ? [
                            if (teaching.duration.isNotEmpty) teaching.duration,
                            _fileSize(item.byteCount),
                          ].join(' · ')
                        : 'offlineRenew'.tr,
                    style: theme.caption(),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'offlineOptions'.tr,
              onSelected: (_) => remove(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'remove', child: Text('offlineRemove'.tr)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadedBookRow extends StatelessWidget {
  const _DownloadedBookRow({
    super.key,
    required this.item,
    required this.open,
    required this.remove,
  });

  final DownloadedBook item;
  final VoidCallback open;
  final VoidCallback remove;

  @override
  Widget build(BuildContext context) {
    final theme = Sanctuary.of(context);
    final book = item.book;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: 8,
        onTap: open,
        Row(
          children: [
            Container(
              width: 60,
              height: 72,
              decoration: BoxDecoration(
                color: theme.input,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(QuietIcons.bookOpen, color: theme.goldText),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.title,
                    style: theme.subtitle(book.title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    book.author,
                    style: theme.caption(book.author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(_fileSize(item.byteCount), style: theme.caption()),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'offlineOptions'.tr,
              onSelected: (_) => remove(),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'remove', child: Text('offlineRemove'.tr)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
