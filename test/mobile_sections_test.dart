import 'dart:io';

import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/core/theme/sanctuary_icons.dart';
import 'package:church_app/app/data/models/book_model.dart';
import 'package:church_app/app/data/models/event_model.dart';
import 'package:church_app/app/data/models/event_registration_model.dart';
import 'package:church_app/app/data/models/sermon_model.dart';
import 'package:church_app/app/data/models/subscription_model.dart';
import 'package:church_app/app/data/models/testimony_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/books_repository.dart';
import 'package:church_app/app/data/services/entitlement_service.dart';
import 'package:church_app/app/data/services/events_repository.dart';
import 'package:church_app/app/data/services/offline_media_service.dart';
import 'package:church_app/app/data/services/profile_repository.dart';
import 'package:church_app/app/data/services/testimonies_repository.dart';
import 'package:church_app/app/modules/events/controllers/events_controller.dart';
import 'package:church_app/app/modules/events/views/events_view.dart';
import 'package:church_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:church_app/app/modules/profile/controllers/views/profile_view.dart';
import 'package:church_app/app/modules/store/controllers/store_controller.dart';
import 'package:church_app/app/modules/store/views/store_view.dart';
import 'package:church_app/app/modules/testimonies/controllers/testimonies_controller.dart';
import 'package:church_app/app/modules/testimonies/views/testimonies_view.dart';
import 'package:church_app/app/widgets/detail_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'bundled_fonts.dart';

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {
    userProfile.assignAll({
      'id': 'member',
      'username': 'Member',
      'email': 'test-member@example.org',
      'phone_number': '+251912345678',
      'createdAt': '2025-06-01T12:00:00Z',
    });
    isLoggedIn.value = true;
  }

  @override
  String? get signedInUserId => 'member';

  @override
  void setUser(Map<String, dynamic> data) => userProfile.addAll(data);
}

class _Events extends EventsRepository {
  @override
  Future<List<EventModel>> getEvents() async => [
    EventModel.fromJson({
      '_id': 'weekly-service',
      'title': 'Weekly service',
      'location': 'Main hall',
      'date_time': '2035-05-01T12:00:00Z',
    }),
    EventModel.fromJson({
      '_id': 'conference',
      'title': 'Annual conference',
      'type': 'special',
      'location': 'Conference hall',
      'date_time': '2020-04-01T12:00:00Z',
    }),
  ];
}

class _Books extends Fake implements BooksRepository {
  @override
  Future<List<BookModel>> getBooks() async => [
    BookModel(
      id: 'owned',
      title: 'Purchased book',
      author: 'Church',
      price: '90',
      imageUrl: '',
      category: 'Prayer',
      isPurchased: true,
    ),
    BookModel(
      id: 'catalog',
      title: 'Catalog book',
      author: 'Church',
      price: '50',
      imageUrl: '',
      category: 'Study',
    ),
  ];
}

class _Testimonies extends TestimoniesRepository {
  @override
  Future<List<TestimonyModel>> getTestimonies({int page = 1}) async => [
    TestimonyModel.fromJson({
      'id': 1,
      'title': 'A video testimony',
      'text_content': 'A story of answered prayer.',
      'youtube_video_id': 'https://youtu.be/abcdefghijk',
    }, null),
    TestimonyModel.fromJson({
      'id': 2,
      'title': 'A written testimony',
      'text_content': 'A story shared with the community.',
    }, null),
  ];
}

class _Profile extends ProfileRepository {
  final writes = <Map<String, String>>[];

  @override
  Future<Map<String, dynamic>?> getProfileDetails() async =>
      Map.of(Get.find<AuthService>().userProfile);

  @override
  Future<Map<String, dynamic>?> getProfileStats() async => null;

  @override
  Future<List<EventRegistrationModel>> getMyEventHistory() async => [];

  @override
  Future<Map<String, dynamic>> updateProfileDetails({
    String? username,
    String? phone,
  }) async {
    if (username == 'Taken') {
      throw const ProfileUpdateException('That username is taken.');
    }
    final fields = {
      if (username != null) 'username': username,
      if (phone != null) 'phone_number': phone,
    };
    writes.add(fields);
    return fields;
  }
}

class _Membership extends EntitlementService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

Widget _screen(Widget child, {double scale = 1}) => GetMaterialApp(
  theme: const Sanctuary(true).theme,
  translations: PremiumStrings(),
  locale: const Locale('en', 'US'),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);

Finder _goldSegment(String label) {
  const palette = Sanctuary(true);
  return find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (widget) => widget is Material && widget.color == palette.gold,
    ),
  );
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(Get.reset);

  testWidgets('event categories follow type for future and past events', (
    tester,
  ) async {
    Get.put<EventsRepository>(_Events());
    Get.put(EventsController());
    await tester.pumpWidget(_screen(const EventsView()));
    await tester.pumpAndSettle();

    expect(find.text('Weekly service'), findsOneWidget);
    expect(find.text('Annual conference'), findsNothing);
    expect(_goldSegment('Regular'), findsOneWidget);
    await tester.tap(find.text('Special'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly service'), findsNothing);
    expect(find.text('Annual conference'), findsOneWidget);
    expect(_goldSegment('Special'), findsOneWidget);
  });

  testWidgets(
    'All Books includes purchases and My Library only shows purchases',
    (tester) async {
      Get.put<AuthService>(_Session());
      Get.put<BooksRepository>(_Books());
      Get.put(OfflineMediaService());
      Get.put(StoreController());
      await tester.pumpWidget(_screen(const StoreView()));
      await tester.pumpAndSettle();

      expect(find.text('All Books'), findsOneWidget);
      expect(_goldSegment('All Books'), findsOneWidget);
      expect(find.text('Purchased book'), findsOneWidget);
      expect(find.text('Catalog book'), findsOneWidget);
      expect(find.text('Prayer'), findsNothing);
      expect(find.text('Study'), findsNothing);

      await tester.tap(find.text('My Library'));
      await tester.pumpAndSettle();
      expect(find.text('Purchased book'), findsOneWidget);
      expect(find.text('Catalog book'), findsNothing);
      expect(_goldSegment('My Library'), findsOneWidget);
    },
  );

  test('testimonies ignore malformed links and non-YouTube hosts', () {
    for (final link in [
      'https://www.youtube.com/watch?v=%FF',
      'https://example.test/watch?v=abcdefghijk',
    ]) {
      final item = TestimonyModel.fromJson({'youtube_video_id': link}, null);
      expect(item.watchUrl, isNull);
    }
  });

  testWidgets('testimony video button opens the exact video when available', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final requests = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      requests.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Get.put<AuthService>(_Session());
    Get.put<TestimoniesRepository>(_Testimonies());
    Get.put(TestimoniesController());
    await tester.pumpWidget(_screen(const TestimoniesView(), scale: 1.5));
    await tester.pumpAndSettle();

    expect(find.byType(TestimonyStoryCard), findsNWidgets(2));
    await tester.tap(find.text('A video testimony'));
    await tester.pumpAndSettle();
    final watch = find.text('Watch on YouTube');
    expect(watch, findsOneWidget);
    await tester.tap(watch);
    await tester.pumpAndSettle();
    expect(requests.single.method, 'launch');
    expect(
      requests.single.arguments['url'],
      'https://www.youtube.com/watch?v=abcdefghijk',
    );

    Navigator.of(tester.element(watch)).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('A written testimony'));
    await tester.pumpAndSettle();
    expect(find.text('A story shared with the community.'), findsWidgets);
    expect(watch, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'profile edits save without membership UI and About stays available',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await loadBundledFonts(tester);
      Get.put<AuthService>(_Session());
      final profile = Get.put<ProfileRepository>(_Profile()) as _Profile;
      final membership = Get.put<EntitlementService>(_Membership());
      membership.value.value = Entitlement.fromJson({
        'status': 'active',
        'planName': 'Monthly membership',
        'plan': {'_id': 'plan', 'name': 'Renamed membership'},
        'endDate': DateTime.now()
            .add(const Duration(days: 30))
            .toIso8601String(),
      });
      Get.put(ProfileController());
      await tester.pumpWidget(_screen(const ProfileView(), scale: 1.5));
      await tester.pumpAndSettle();

      final account = find.text('Welcome, Member');
      expect(account, findsOneWidget);
      expect(find.text('Monthly membership'), findsNothing);
      expect(find.text('CURRENT PLAN'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Extend'), findsNothing);
      expect(find.text('Restore / refresh access'), findsNothing);
      expect(find.textContaining('Active until '), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Edit username'));
      await tester.pumpAndSettle();
      final field = find.byType(TextFormField);
      final save = find.text('Save');
      await tester.enterText(field, 'A');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Use 3–30 characters.'), findsOneWidget);
      expect(profile.writes, isEmpty);

      await tester.enterText(field, 'Taken');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('That username is taken.'), findsOneWidget);

      await tester.enterText(field, 'Updated member');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Welcome, Updated member'), findsOneWidget);

      await tester.tap(find.byTooltip('Edit phone number'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '+251 91 987 6543');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('+251919876543'), findsOneWidget);
      expect(profile.writes, [
        {'username': 'Updated member'},
        {'phone_number': '+251919876543'},
      ]);

      final about = find.text('About');
      await tester.scrollUntilVisible(about.hitTestable(), 200);
      await tester.pumpAndSettle();
      await tester.tap(about);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('የተልዕኮ ለትውልድ', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hearts add and remove teachings and retain saved favorites', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('m4n-favorites-test-'),
    ))!;
    // GetStorage keeps its backing file open until the process exits.
    if (!Platform.isWindows) {
      addTearDown(() => directory.delete(recursive: true));
    }
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      pathProvider,
      (_) async => directory.path,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(pathProvider, null));
    await tester.runAsync(() async {
      final storage = GetStorage('GetStorage', directory.path);
      await storage.initStorage;
      await storage.write('savedTeachings.test-member@example.org', [
        {'_id': 'previously-saved', 'title': 'Previously saved'},
      ]);
    });
    Get.put<AuthService>(_Session());
    final teaching = SermonModel.fromJson({
      '_id': 'teaching',
      'title': 'New teaching',
    });
    await tester.pumpWidget(_screen(Scaffold(body: FavoriteButton(teaching))));
    await tester.pumpAndSettle();

    expect(find.byIcon(QuietIcons.heart), findsOneWidget);
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(find.byIcon(QuietIcons.heartFill), findsOneWidget);
    expect(favoriteTeachings().map((item) => item.id), [
      'previously-saved',
      'teaching',
    ]);

    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(find.byIcon(QuietIcons.heart), findsOneWidget);
    expect(favoriteTeachings().map((item) => item.id), ['previously-saved']);
  });
}
