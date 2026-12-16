import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../data/models/sermon_model.dart';
import '../../../data/services/entitlement_service.dart';
import '../../../data/services/offline_teachings_service.dart';
import '../../../widgets/image_story_card.dart';
import '../../../widgets/lock_overlay.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../subscriptions/views/plans_sheet.dart';
import '../controllers/sermons_controller.dart';
import 'downloads_view.dart';
import 'series_detail_view.dart';

class SermonsView extends StatefulWidget {
  const SermonsView({super.key});
  @override
  State<SermonsView> createState() => _SermonsViewState();
}

class _SermonsViewState extends State<SermonsView> {
  final controller = Get.find<SermonsController>();
  int filter = 0;
  bool bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    useEntitlement().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Obx(() {
      useEntitlement().value.value;
      final groups = <String, List<SermonModel>>{};
      for (final s in controller.sermons) {
        final premium = s.isPremium && !s.isFreePreview;
        if (filter == 1 && premium || filter == 2 && !premium) continue;
        final key = s.seriesId.isEmpty ? s.id : s.seriesId;
        groups.putIfAbsent(key, () => []).add(s);
      }
      final query = controller.searchQuery.value.trim().toLowerCase();
      final entries =
          groups.entries.where((e) {
            return query.isEmpty ||
                controller
                    .seriesFor(e.value.first)
                    .toLowerCase()
                    .contains(query) ||
                e.value.any((s) => s.title.toLowerCase().contains(query));
          }).toList()..sort(
            (a, b) => b.value.first.rawDate.compareTo(a.value.first.rawDate),
          );
      final expiry = useEntitlement().current.expiresAt;
      final daysLeft = expiry == null
          ? null
          : expiry.difference(DateTime.now()).inDays + 1;
      void open(MapEntry<String, List<SermonModel>> entry) {
        if (entry.value.every((s) => s.comingSoon)) return;
        final name = controller.seriesFor(entry.value.first);
        final category = controller.categoryFor(entry.value.first);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SeriesDetailView(
              title: name.isEmpty ? entry.value.first.title : name,
              parts: entry.value,
              controller: controller,
              description: (category?['description'] ?? '').toString(),
              openingScripture: (category?['openingScripture'] ?? '')
                  .toString(),
            ),
          ),
        );
      }

      Widget card(
        MapEntry<String, List<SermonModel>> entry, {
        bool wide = false,
      }) {
        final parts = entry.value;
        final item = parts.first;
        final name = controller.seriesFor(item);
        final title = name.isEmpty ? item.title : name;
        final accessStates = parts.map(contentAccess).toSet();
        final access = parts.every((s) => s.comingSoon)
            ? ContentAccess.soon
            : !accessStates.contains(ContentAccess.free) &&
                  !accessStates.contains(ContentAccess.unlocked)
            ? ContentAccess.locked
            : ContentAccess.free;
        return AspectRatio(
          aspectRatio: wide ? 16 / 9 : 4 / 5,
          child: ImageStoryCard(
            image: controller.seriesCoverFor(item),
            title: title,
            access: access,
            smallLock: !wide,
            onTap: () => open(entry),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: wide
                      ? t.heading(title).copyWith(color: Colors.white)
                      : t.subtitle(title).copyWith(color: Colors.white),
                ),
                const SizedBox(height: 5),
                Text(
                  'partsCount'.trParams({'count': '${parts.length}'}),
                  style: t.caption().copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        );
      }

      return ScreenScaffold(
        'teachings'.tr,
        root: true,
        actions: [
          if (Get.isRegistered<OfflineTeachingsService>())
            IconButton(
              tooltip: 'downloads'.tr,
              onPressed: () => DownloadsView.open(context),
              icon: const Icon(QuietIcons.downloadSimple),
            ),
        ],
        refresh: () async {
          await controller.loadInitialData();
          await useEntitlement().refresh();
        },
        children: [
          SizedBox(
            height: 48,
            child: TextField(
              controller: controller.searchController,
              onChanged: controller.filterSermons,
              decoration: InputDecoration(
                hintText: 'searchTeachings'.tr,
                prefixIcon: const Icon(QuietIcons.magnifyingGlass),
              ),
            ),
          ),
          if (!bannerDismissed &&
              useEntitlement().active &&
              daysLeft != null &&
              daysLeft >= 0 &&
              daysLeft <= 7)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: t.input,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'accessEnds'.trParams({'days': '$daysLeft'}),
                      style: t.caption(),
                    ),
                  ),
                  TextButton(
                    onPressed: () => showPlansSheet(context, source: 'expiry'),
                    child: Text('extend'.tr),
                  ),
                  IconButton(
                    onPressed: () => setState(() => bannerDismissed = true),
                    icon: const Icon(QuietIcons.x, size: 18),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < 3; i++)
                ChoiceChip(
                  selected: filter == i,
                  onSelected: (_) => setState(() => filter = i),
                  avatar: i == 2
                      ? Icon(
                          QuietIcons.lockSimple,
                          size: 14,
                          color: filter == i ? t.onGold : t.goldText,
                        )
                      : null,
                  label: Text(['all', 'free', 'premium'][i].tr),
                ),
            ],
          ),
          const SizedBox(height: 16),
          StateView(
            loading: controller.isLoading.value,
            error: controller.error.value,
            empty: entries.isEmpty,
            retry: controller.loadInitialData,
            title:
                (groups.isNotEmpty && query.isNotEmpty
                        ? 'noMatchingTeachings'
                        : [
                            'noTeachings',
                            'noFreeTeachings',
                            'noPremiumTeachings',
                          ][filter])
                    .tr,
            hint: groups.isNotEmpty && query.isNotEmpty
                ? 'tryAnotherTeachingSearch'.tr
                : 'checkTeachingsLater'.tr,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entries.isNotEmpty) card(entries.first, wide: true),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = (constraints.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final entry in entries.skip(1))
                          SizedBox(width: width, child: card(entry)),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
