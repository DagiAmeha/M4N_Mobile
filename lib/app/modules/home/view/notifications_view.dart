import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:church_app/app/data/services/notification_service.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final notificationService = Get.find<NotificationService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      notificationService.markAllAsRead();
      await notificationService.refreshInbox();
      if (mounted) notificationService.markAllAsRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeProvider.colors.background,
      appBar: AppBar(
        title: Text('Notifications', style: ThemeProvider.colors.heading()),
        backgroundColor: ThemeProvider.colors.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(QuietIcons.caretLeft, color: ThemeProvider.colors.text),
          onPressed: () => Get.back(),
        ),
        actions: [
          Obx(
            () => TextButton(
              onPressed: notificationService.notifications.isEmpty
                  ? null
                  : notificationService.clearNotifications,
              child: const Text('Clear'),
            ),
          ),
        ],
      ),
      body: Obx(() {
        final items = notificationService.notifications;
        final permissionOff = notificationService.permissionOff.value;

        if (items.isEmpty && !permissionOff) {
          return Center(
            child: Text(
              'No notifications yet.',
              style: ThemeProvider.colors.bodySmall(),
            ),
          );
        }

        return ListView.separated(
          padding: EdgeInsets.all(16),
          itemCount: items.length + (permissionOff ? 1 : 0),
          separatorBuilder: (_, __) => SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (permissionOff && index == 0) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Notifications are off. You can enable them in your device settings.',
                  style: ThemeProvider.colors.bodySmall(),
                ),
              );
            }
            final item = items[index - (permissionOff ? 1 : 0)];
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => notificationService.openNotification(item),
              child: Container(
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ThemeProvider.colors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ThemeProvider.colors.input),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: ThemeProvider.colors.input,
                      child: Icon(
                        QuietIcons.bell,
                        color: ThemeProvider.colors.primary,
                        size: 18,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: ThemeProvider.colors.subtitle(item.title),
                          ),
                          SizedBox(height: 4),
                          AppParagraph(
                            item.body,
                            style: ThemeProvider.colors.bodySmall(item.body),
                          ),
                          SizedBox(height: 8),
                          Text(
                            DateFormat(
                              'MMM d, h:mm a',
                            ).format(item.receivedAt.toLocal()),
                            style: ThemeProvider.colors.caption(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
