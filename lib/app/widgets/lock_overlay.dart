import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/theme/sanctuary.dart';
import '../core/theme/sanctuary_icons.dart';
import '../data/models/sermon_model.dart';
import '../data/services/entitlement_service.dart';

enum ContentAccess { free, locked, unlocked, soon }

ContentAccess contentAccess(SermonModel item) {
  if (item.comingSoon) return ContentAccess.soon;
  if (!item.isPremium || item.isFreePreview) return ContentAccess.free;
  return Get.isRegistered<EntitlementService>() && useEntitlement().active
      ? ContentAccess.unlocked
      : ContentAccess.locked;
}

class LockOverlay extends StatelessWidget {
  const LockOverlay({
    super.key,
    required this.title,
    required this.state,
    this.small = false,
  });
  final String title;
  final ContentAccess state;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return AnimatedOpacity(
      opacity: state == ContentAccess.locked || state == ContentAccess.soon
          ? 1
          : 0,
      duration: const Duration(milliseconds: 250),
      child: IgnorePointer(
        child: Semantics(
          label: state == ContentAccess.locked
              ? 'premiumLockedLabel'.trParams({'title': title})
              : state == ContentAccess.soon
              ? 'comingSoon'.tr
              : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (state == ContentAccess.locked)
                ColoredBox(color: Colors.black.withValues(alpha: .30)),
              Center(
                child: state == ContentAccess.soon
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .45),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .5),
                          ),
                        ),
                        child: Text(
                          'comingSoon'.tr,
                          style: t
                              .label('comingSoon'.tr)
                              .copyWith(color: Colors.white),
                        ),
                      )
                    : ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                          child: Container(
                            width: small ? 36 : 44,
                            height: small ? 36 : 44,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .45),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: t.goldLight.withValues(alpha: .6),
                              ),
                            ),
                            child: Icon(
                              QuietIcons.lockSimpleFill,
                              size: 20,
                              color: t.goldLight,
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
