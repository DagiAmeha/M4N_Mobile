import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../widgets/detail_routes.dart';
import '../../../widgets/event_story_card.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../../data/models/event_model.dart';
import '../controllers/events_controller.dart';

class EventsView extends StatefulWidget {
  const EventsView({super.key});
  @override
  State<EventsView> createState() => _EventsState();
}

class _EventsState extends State<EventsView> {
  final c = Get.find<EventsController>();
  EventType type = EventType.regular;
  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final items = c.filteredEvents.where((e) => e.type == type).toList();
      final showingRegular = type == EventType.regular;
      return ScreenScaffold(
        'Events',
        root: true,
        refresh: c.fetchEvents,
        children: [
          SegmentedButton<EventType>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: EventType.regular, label: Text('Regular')),
              ButtonSegment(value: EventType.special, label: Text('Special')),
            ],
            selected: {type},
            onSelectionChanged: (selection) =>
                setState(() => type = selection.single),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: c.searchController,
            onChanged: c.searchEvents,
            decoration: const InputDecoration(
              hintText: 'Search events',
              prefixIcon: Icon(QuietIcons.magnifyingGlass),
            ),
          ),
          const SizedBox(height: 12),
          StateView(
            loading: c.isLoading.value && items.isEmpty,
            error: c.eventsList.isEmpty ? c.error.value : null,
            empty: items.isEmpty,
            title: showingRegular ? 'No regular events' : 'No special events',
            retry: c.fetchEvents,
            hint: 'Try another search or check the other event type.',
            action: showingRegular ? 'View special' : 'View regular',
            onEmpty: () => setState(
              () =>
                  type = showingRegular ? EventType.special : EventType.regular,
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 252,
                      child: EventStoryCard(
                        event: items[i],
                        onTap: () => openEvent(context, items[i]),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}
