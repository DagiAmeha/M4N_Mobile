import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/sanctuary.dart';
import '../../../../core/theme/sanctuary_icons.dart';
import '../../../../data/services/profile_repository.dart';
import '../../../../widgets/detail_routes.dart';
import '../../../../widgets/sanctuary_components.dart';
import '../../../../routes/app_routes.dart';
import '../../../sermon/controllers/sermons_controller.dart';
import '../../../sermon/views/downloads_view.dart';
import '../profile_controller.dart';
import '../../../../data/services/entitlement_service.dart';
import '../../../../data/services/offline_teachings_service.dart';
import '../../../subscriptions/views/plans_sheet.dart';
import '../../../donations/open_giving.dart';
import '../../../auth/widgets/privacy_policy_link.dart';
import 'about_view.dart';

class ProfileView extends GetView<ProfileController> {
  const ProfileView({super.key});

  Widget _accountCard(BuildContext context) {
    final t = Sanctuary.of(context);
    final name = controller.username.value;
    final photo = controller.profileImage.value;
    final uploading = controller.isUploadingImage.value;
    final editingEnabled = !controller.isLoading.value;
    final joined = controller.joinedAt;
    final welcome = 'Welcome, $name';
    return SurfaceCard(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: IconButton(
              tooltip: 'Change profile photo',
              padding: EdgeInsets.zero,
              onPressed: uploading
                  ? null
                  : controller.pickAndUploadProfileImage,
              icon: CircleAvatar(
                radius: 38,
                backgroundColor: t.gold.withValues(alpha: .16),
                foregroundImage: photo.isEmpty || uploading
                    ? null
                    : NetworkImage(photo),
                onForegroundImageError: photo.isEmpty || uploading
                    ? null
                    : (_, _) {},
                child: uploading
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : Icon(QuietIcons.user, size: 34, color: t.goldText),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(welcome, style: t.heading(welcome), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.gold.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Text(
                  controller.isAdmin ? 'ADMIN' : 'MEMBER',
                  style: t.overline(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _EditableAccountRow(
            key: const ValueKey(_ProfileField.username),
            field: _ProfileField.username,
            icon: QuietIcons.user,
            label: 'Username',
            initialValue: name,
            enabled: editingEnabled,
            onSave: (value) => controller.updateProfileDetails(username: value),
          ),
          const SizedBox(height: 8),
          _AccountRow(
            icon: QuietIcons.envelope,
            label: 'Email address',
            value: controller.email.value,
          ),
          const SizedBox(height: 8),
          _AccountRow(
            icon: QuietIcons.calendarBlank,
            label: 'Joined',
            value: joined == null
                ? 'Unavailable'
                : DateFormat.yMMMd().format(joined),
          ),
          const SizedBox(height: 8),
          _EditableAccountRow(
            key: const ValueKey(_ProfileField.phone),
            field: _ProfileField.phone,
            icon: QuietIcons.deviceMobile,
            label: 'Phone number',
            initialValue: controller.phone.value,
            enabled: editingEnabled,
            onSave: (value) => controller.updateProfileDetails(phone: value),
          ),
        ],
      ),
    );
  }

  Widget _currentPlanCard(BuildContext context, EntitlementService membership) {
    final t = Sanctuary.of(context);
    final plan = membership.current;
    final active = membership.active;
    final checking = membership.checking.value;
    final failed = membership.checkFailed.value;
    final title = active
        ? (plan.planName?.isNotEmpty == true ? plan.planName! : 'premium'.tr)
        : checking
        ? 'Checking your plan…'
        : failed
        ? 'Couldn’t check your plan.'
        : 'No active plan';
    final expiry = plan.expiresAt;
    final until = expiry == null
        ? null
        : 'activeUntil'.trParams({'date': DateFormat.yMMMd().format(expiry)});
    final showPlanAction = !active && !checking && !failed;
    void openPlans() => showPlansSheet(context, source: 'profile');
    const actionStyle = ButtonStyle(
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );

    return SurfaceCard(
      Row(
        children: [
          CircleAvatar(
            backgroundColor: t.gold.withValues(alpha: .12),
            child: Icon(QuietIcons.medal, color: t.goldText),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CURRENT PLAN', style: t.overline()),
                const SizedBox(height: 4),
                Text(title, style: t.title(title)),
                if (active && until != null) ...[
                  const SizedBox(height: 4),
                  Text(until, style: t.bodySmall(until)),
                ] else if (active)
                  Text('Active', style: t.bodySmall('Active')),
              ],
            ),
          ),
          if (showPlanAction) ...[
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: active
                    ? OutlinedButton(
                        style: actionStyle,
                        onPressed: openPlans,
                        child: Text('extend'.tr, textAlign: TextAlign.center),
                      )
                    : FilledButton(
                        style: actionStyle,
                        onPressed: openPlans,
                        child: Text('seePlans'.tr, textAlign: TextAlign.center),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    Widget row(IconData icon, String label, VoidCallback tap) => ListTile(
      leading: Icon(icon, color: t.primary),
      title: Text(label),
      trailing: const Icon(QuietIcons.caretRight),
      onTap: tap,
    );
    return Obx(() {
      final membership = useEntitlement();
      return ScreenScaffold(
        'Profile',
        root: true,
        refresh: () async {
          await Future.wait([
            controller.fetchProfileData(),
            membership.refresh(),
          ]);
        },
        children: [
          StateView(
            loading:
                controller.isLoading.value && controller.username.value.isEmpty,
            error: controller.error.value,
            empty: controller.username.value.isEmpty,
            title: 'Profile unavailable',
            retry: controller.fetchProfileData,
            content: _accountCard(context),
          ),
          const SizedBox(height: 16),
          _currentPlanCard(context, membership),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: 4,
            Column(
              children: [
                row(
                  QuietIcons.palette,
                  'Appearance',
                  () => showModalBottomSheet(
                    context: context,
                    showDragHandle: true,
                    builder: (ctx) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: ValueListenableBuilder(
                          valueListenable: ThemeProvider.instance,
                          builder: (_, mode, __) => SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                              ),
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('System'),
                              ),
                            ],
                            selected: {mode},
                            onSelectionChanged: (s) =>
                                ThemeProvider.instance.select(s.first),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                row(
                  QuietIcons.bell,
                  'Notifications',
                  () => Get.toNamed(Routes.NOTIFICATIONS),
                ),
                if (Get.isRegistered<OfflineTeachingsService>())
                  row(
                    QuietIcons.downloadSimple,
                    'downloads'.tr,
                    () => DownloadsView.open(context),
                  ),
                row(
                  QuietIcons.heart,
                  'Favorites',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ValueListenableBuilder(
                        valueListenable: favoritesRevision,
                        builder: (ctx, _, __) {
                          final items = favoriteTeachings();
                          return Obx(() {
                            useEntitlement().value.value;
                            return ScreenScaffold(
                              'Favorites',
                              children: [
                                if (items.isEmpty)
                                  const Text(
                                    'Tap the heart on a teaching to add it here.',
                                  ),
                                for (final s in items)
                                  ContentRow(
                                    s,
                                    () => openTeaching(
                                      ctx,
                                      Get.find<SermonsController>(),
                                      s,
                                    ),
                                    trailing: FavoriteButton(s),
                                  ),
                              ],
                            );
                          });
                        },
                      ),
                    ),
                  ),
                ),
                row(
                  QuietIcons.info,
                  'About',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AboutView()),
                  ),
                ),
                row(QuietIcons.info, 'Privacy policy', openPrivacyPolicy),
                row(
                  QuietIcons.userCircle,
                  'Delete account',
                  () => Get.toNamed(Routes.deleteAccount),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: 4,
            Column(
              children: [
                row(
                  QuietIcons.handHeart,
                  'Give',
                  () => openGivingPage(context: context),
                ),
                row(
                  QuietIcons.medal,
                  'subscription'.tr,
                  () => showPlansSheet(context, source: 'profile_row'),
                ),
                row(
                  QuietIcons.clock,
                  'Payment history',
                  () => Get.toNamed(Routes.PAYMENT_HISTORY),
                ),
                ListTile(
                  title: const Text('Total donations'),
                  trailing: Text('${controller.totalDonations.value} ETB'),
                ),
                ExpansionTile(
                  title: Text(
                    'Event registrations (${controller.eventsRegistered.value})',
                  ),
                  children: [
                    for (final e in controller.eventHistory)
                      ListTile(
                        title: Text(e.eventTitle ?? 'Event registration'),
                        subtitle: Text(
                          'Registered · ${DateFormat.yMMMd().format(e.createdAt.toLocal())}',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: 4,
            row(
              QuietIcons.signOut,
              'Sign out',
              () => showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text(
                    'This signs you out on this device. Your other devices stay signed in.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.logout();
                      },
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    final text = value.isEmpty ? 'Not added' : value;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: t.input,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.outline),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: t.goldText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: t.overline(label)),
                const SizedBox(height: 3),
                Text(text, style: t.body(text)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _ProfileField {
  username('Username'),
  phone('Phone number');

  const _ProfileField(this.label);
  final String label;
}

class _EditableAccountRow extends StatefulWidget {
  const _EditableAccountRow({
    super.key,
    required this.field,
    required this.icon,
    required this.label,
    required this.initialValue,
    required this.enabled,
    required this.onSave,
  });

  final _ProfileField field;
  final IconData icon;
  final String label;
  final String initialValue;
  final bool enabled;
  final Future<void> Function(String) onSave;

  @override
  State<_EditableAccountRow> createState() => _EditableAccountRowState();
}

class _EditableAccountRowState extends State<_EditableAccountRow> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _text = TextEditingController(
    text: widget.initialValue,
  );
  bool _editing = false;
  bool _saving = false;
  String? _error;

  bool get _isPhone => widget.field == _ProfileField.phone;
  String _clean(String value) =>
      _isPhone ? value.replaceAll(RegExp(r'[\s().-]'), '') : value.trim();

  String? _validate(String? value) {
    final clean = _clean(value ?? '');
    if (_isPhone && !RegExp(r'^\+?\d{7,15}$').hasMatch(clean)) {
      return 'Enter a valid phone number.';
    }
    if (!_isPhone && (clean.length < 3 || clean.length > 30)) {
      return 'Use 3–30 characters.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_clean(_text.text));
      if (mounted) {
        setState(() {
          _editing = false;
          _saving = false;
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Profile updated.')));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is ProfileUpdateException
            ? error.message
            : 'Couldn’t save your changes. Try again.';
      });
    }
  }

  @override
  void didUpdateWidget(covariant _EditableAccountRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue && !_editing) {
      _text.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: t.input,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.outline),
      ),
      child: Row(
        children: [
          Icon(widget.icon, size: 22, color: t.goldText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label.toUpperCase(),
                  style: t.overline(widget.label),
                ),
                const SizedBox(height: 3),
                if (_editing)
                  Form(
                    key: _form,
                    child: TextFormField(
                      controller: _text,
                      autofocus: true,
                      enabled: !_saving && widget.enabled,
                      keyboardType: _isPhone
                          ? TextInputType.phone
                          : TextInputType.text,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: t.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: t.goldText),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: t.gold, width: 1.5),
                        ),
                        errorText: _error,
                      ),
                      validator: _validate,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      onFieldSubmitted: (_) => _save(),
                    ),
                  )
                else
                  Text(
                    widget.initialValue.isEmpty
                        ? 'Not added'
                        : widget.initialValue,
                    style: t.body(widget.initialValue),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_editing)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: t.gold.withValues(alpha: .18),
                foregroundColor: t.goldText,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 42),
              ),
              onPressed: _saving || !widget.enabled ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            )
          else
            TextButton(
              onPressed: widget.enabled
                  ? () => setState(() {
                      _text.text = widget.initialValue;
                      _editing = true;
                      _error = null;
                    })
                  : null,
              child: const Text('Edit'),
            ),
        ],
      ),
    );
  }
}
