import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../widgets/sanctuary_components.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../controller/event_details_controller.dart';

class EventDetailsView extends StatelessWidget {
  const EventDetailsView({super.key, this.detail});
  final EventDetailsController? detail;
  @override
  Widget build(BuildContext context) {
    final c = detail ?? Get.find<EventDetailsController>(),
        t = Sanctuary.of(context);
    final e = c.event;
    if (e == null) {
      return const ScreenScaffold(
        'Event details',
        children: [Text('Event unavailable.')],
      );
    }
    return ScreenScaffold(
      'Event details',
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: cover(
            e.imageUrl,
            asset: 'assets/images/event_placeholder.png',
          ),
        ),
        const SizedBox(height: 20),
        Text(e.title, style: t.heading(e.title)),
        for (final info in [
          (
            QuietIcons.calendarBlank,
            e.date.isNotEmpty ? e.date : 'Date not set',
          ),
          (QuietIcons.clock, e.time.isNotEmpty ? e.time : 'Time not set'),
          (QuietIcons.mapPin, e.location),
        ])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(info.$1, color: t.primary),
            title: Text(info.$2),
          ),
        AppParagraph(e.description, style: t.body(e.description)),
        const SizedBox(height: 20),
        Obx(() {
          if (c.isLoading.value) {
            return const Center(child: CircularProgressIndicator());
          }
          if (c.registrationError.value case final error?) {
            return TextButton(
              onPressed: c.syncRegistrationStatus,
              child: Text('$error Try again'),
            );
          }
          if (!c.isRegistered.value) {
            if (!e.allowsRegistration) {
              return const Text('Registration closed.');
            }
            if (c.isFull.value) return const Text('This event is full.');
          }
          return FilledButton(
            onPressed: c.toggleRegistration,
            child: Text(
              c.isRegistered.value ? 'Cancel registration' : 'Join event',
            ),
          );
        }),
      ],
    );
  }
}
