import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../data/models/sermon_model.dart';
import '../data/models/event_model.dart';
import '../data/services/auth_service.dart';
import '../data/services/teaching_playback_service.dart';
import '../modules/sermon/controllers/sermons_controller.dart';
import '../modules/sermon_details/controllers/sermon_details_controller.dart';
import '../modules/sermon_details/view/sermon_details_view.dart';
import '../modules/event_details/controller/event_details_controller.dart';
import '../modules/event_details/views/event_details_view.dart';
import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';
import 'main_bottom_nav.dart';

Future<void> openTeaching(
  BuildContext context,
  SermonsController list,
  SermonModel s,
) => list.onSermonTap(
  s,
  open: () {
    if (context.mounted) openTeachingDetails(context, s);
  },
);

void openTeachingDetails(
  BuildContext context,
  SermonModel teaching, {
  bool fromDownloads = false,
}) {
  final tabs = TabScope.of(context);
  if (tabs != null) {
    tabs.openTeaching(teaching, fromDownloads: fromDownloads);
    return;
  }
  final playback = useTeachingPlayback();
  playback.selectTeaching(teaching.id);
  Navigator.of(context).push(TeachingDetailRoute(
    teaching,
    fromDownloads: fromDownloads,
    stopOnClose: playback.current.value?.teaching.id != teaching.id,
  ));
}

class TeachingDetailRoute extends MaterialPageRoute<void> {
  TeachingDetailRoute(
    this.teaching, {
    required this.fromDownloads,
    bool stopOnClose = false,
  }) : super(
         builder: (_) => GetBuilder<SermonDetailsController>(
           global: false,
           autoRemove: false,
           dispose: (state) => state.controller?.onDelete(),
           init: SermonDetailsController(
             initial: teaching,
             fromDownloads: fromDownloads,
             stopOnClose: stopOnClose,
           ),
           builder: (controller) => SermonDetailsView(detail: controller),
         ),
       );

  final SermonModel teaching;
  final bool fromDownloads;
}

void openEvent(BuildContext context, EventModel e) =>
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GetBuilder<EventDetailsController>(
          global: false,
          autoRemove: false,
          dispose: (state) => state.controller?.onDelete(),
          init: EventDetailsController(e),
          builder: (c) => EventDetailsView(detail: c),
        ),
      ),
    );
// Keep the existing storage key so saved teachings appear in Favorites.
String get _favoritesKey =>
    'savedTeachings.${Get.find<AuthService>().userProfile['email']}';

List<Map<String, dynamic>> _favoriteRows(String key) {
  final store = GetStorage();
  var changed = false;
  final rows = (store.read<List>(key) ?? []).whereType<Map>().map((m) {
    final saved = Map<String, dynamic>.from(m);
    if (saved['is_premium'] == true && saved['audio_file'] != null) {
      saved['audio_file'] = null;
      changed = true;
    }
    return saved;
  }).toList();
  if (changed) store.write(key, rows);
  return rows;
}

List<SermonModel> favoriteTeachings() =>
    _favoriteRows(_favoritesKey).map(SermonModel.fromJson).toList();

final favoritesRevision = ValueNotifier(0);

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.item, {super.key});
  final SermonModel item;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: favoritesRevision,
    builder: (ctx, _, __) {
      final key = _favoritesKey;
      final rows = _favoriteRows(key);
      final marked = rows.any((m) => m['_id'] == item.id);
      return IconButton(
        tooltip: marked ? 'Remove from favorites' : 'Add to favorites',
        isSelected: marked,
        icon: const Icon(QuietIcons.heart),
        selectedIcon: Icon(
          QuietIcons.heartFill,
          color: Sanctuary.of(ctx).goldText,
        ),
        onPressed: () {
          final current = _favoriteRows(key);
          if (current.any((m) => m['_id'] == item.id)) {
            current.removeWhere((m) => m['_id'] == item.id);
          } else {
            current.add({
              '_id': item.id,
              'title': item.title,
              'pastor_name': item.pastorName,
              'date': item.rawDate,
              'cover_image': item.imageUrl,
              'audio_file': item.isPremium ? null : item.audioUrl,
              'audio_available': item.audioAvailable,
              'slug': item.slug,
              'is_premium': item.isPremium,
              'is_free_preview': item.isFreePreview,
              'coming_soon': item.comingSoon,
              'category': {'_id': item.seriesId, 'name': item.series},
              'description': item.description,
              'duration_label': item.duration,
            });
          }
          GetStorage().write(key, current);
          favoritesRevision.value++;
        },
      );
    },
  );
}
