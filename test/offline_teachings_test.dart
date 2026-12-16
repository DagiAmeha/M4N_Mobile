import 'dart:async';
import 'dart:io';

import 'package:church_app/app/core/i18n/premium_strings.dart';
import 'package:church_app/app/core/theme/sanctuary.dart';
import 'package:church_app/app/data/models/offline_teaching.dart';
import 'package:church_app/app/data/models/sermon_model.dart';
import 'package:church_app/app/data/services/auth_service.dart';
import 'package:church_app/app/data/services/entitlement_service.dart';
import 'package:church_app/app/data/services/offline_teaching_api.dart';
import 'package:church_app/app/data/services/offline_teaching_store.dart';
import 'package:church_app/app/data/services/offline_teachings_service.dart';
import 'package:church_app/app/modules/sermon/views/downloads_view.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

SermonModel teaching({bool premium = true}) => SermonModel(
  id: 'teaching-123',
  slug: 'community-prayer',
  title: 'Community Prayer',
  pastorName: 'Pastor Joseph',
  rawDate: '2026-10-01',
  imageUrl: '',
  isPremium: premium,
);

TeachingOfflineLicense license({bool expired = false, bool premium = true}) {
  final now = DateTime.now().toUtc();
  return TeachingOfflineLicense(
    teaching: teaching(premium: premium),
    contentVersion: 'a' * 64,
    issuedAt: now.subtract(const Duration(days: 2)),
    expiresAt: premium ? now.add(Duration(days: expired ? -1 : 1)) : null,
  );
}

class _Session extends AuthService {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  String? get signedInUserId =>
      isLoggedIn.value ? userProfile['firebaseUid'] as String? : null;

  void switchTo(String uid) {
    userProfile['firebaseUid'] = uid;
    isLoggedIn.value = true;
  }
}

class _Server extends Fake implements OfflineTeachingApi {
  bool online = true;
  int licenses = 0;
  int transfers = 0;

  @override
  Future<TeachingDownloadGrant> getGrant(
    String id,
    String uid,
    CancelToken cancel,
  ) async {
    licenses++;
    if (!online) {
      throw const TeachingDownloadException('offlineConnectionRequired');
    }
    return (license: license(), url: Uri.parse('https://example.test/audio'));
  }

  @override
  Future<TeachingAudio> getAudio(
    TeachingDownloadGrant grant,
    String uid,
    CancelToken cancel,
  ) async {
    transfers++;
    return (bytes: Stream.value([1, 2, 3, 4]), length: 4, extension: 'mp3');
  }

  @override
  Future<Uint8List?> thumbnail(String value, CancelToken cancel) async => null;
}

class _Entitlements extends EntitlementService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory fixture;
  late Directory persistent;
  late Directory temporary;
  late Directory documents;

  OfflineTeachingStore store() => OfflineTeachingStore(
    storageDirectory: () async => persistent,
    playbackDirectory: () async => temporary,
    legacyDocumentsDirectory: () async => documents,
  );

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    fixture = await Directory.systemTemp.createTemp('mfn-offline-test-');
    persistent = Directory.fromUri(fixture.uri.resolve('private/'));
    temporary = Directory.fromUri(fixture.uri.resolve('playback/'));
    documents = Directory.fromUri(fixture.uri.resolve('documents/'));
  });

  tearDown(() async {
    Get.reset();
    final path = await fixture.resolveSymbolicLinks();
    final temp = await Directory.systemTemp.resolveSymbolicLinks();
    if (!path.startsWith('$temp${Platform.pathSeparator}mfn-offline-test-')) {
      throw StateError('Unexpected offline test directory');
    }
    await Directory(path).delete(recursive: true);
  });

  test(
    'encrypted downloads survive restart, stay with their owner, and can be removed',
    () async {
      final original = Uint8List.fromList(
        List.generate(300000, (i) => i % 251),
      );
      final first = store();
      await first.save(
        uid: 'member-a',
        license: license(),
        extension: 'mp3',
        audio: Stream.fromIterable([
          original.sublist(0, 1307),
          original.sublist(1307),
        ]),
        expectedBytes: original.length,
        checkAccess: () {},
      );
      final files = await persistent
          .list(recursive: true)
          .where((entry) => entry is File)
          .cast<File>()
          .toList();
      expect(files, hasLength(2));
      expect(files.any((file) => file.path.endsWith('.mp3')), isFalse);
      final ciphertext = await files
          .singleWhere((file) => file.path.endsWith('.audio'))
          .readAsBytes();
      expect(ciphertext.length, greaterThan(original.length));
      expect(
        listEquals(ciphertext.sublist(0, 64), original.sublist(0, 64)),
        isFalse,
      );

      final restarted = store();
      expect(await restarted.load('member-b'), isEmpty);
      final saved = (await restarted.load('member-a')).single;
      expect(saved.teaching.title, 'Community Prayer');
      final playerFile = await restarted.preparePlayback(
        'member-a',
        saved,
        () {},
      );
      expect(listEquals(await playerFile.readAsBytes(), original), isTrue);
      await restarted.discardPlayback(playerFile);
      expect(await playerFile.exists(), isFalse);
      await restarted.remove('member-a', saved);
      expect(await restarted.load('member-a'), isEmpty);
    },
  );

  test(
    'incomplete downloads keep the old copy and tampered audio fails closed',
    () async {
      final library = store();
      final saved = await library.save(
        uid: 'member',
        license: license(),
        extension: 'mp3',
        audio: Stream.value([1, 2, 3]),
        checkAccess: () {},
      );
      await expectLater(
        library.save(
          uid: 'member',
          license: license(),
          extension: 'mp3',
          audio: Stream.value([4, 5]),
          expectedBytes: 3,
          previous: saved,
          checkAccess: () {},
        ),
        throwsFormatException,
      );
      expect((await library.load('member')).single.payloadId, saved.payloadId);
      final files = await persistent
          .list(recursive: true)
          .where((entry) => entry is File)
          .cast<File>()
          .toList();
      expect(files, hasLength(2));
      final payload = files.singleWhere((file) => file.path.endsWith('.audio'));
      final bytes = await payload.readAsBytes();
      bytes[bytes.length - 1] ^= 1;
      await payload.writeAsBytes(bytes, flush: true);
      await expectLater(
        library.preparePlayback('member', saved, () {}),
        throwsA(anything),
      );
      expect(await temporary.list().toList(), isEmpty);
    },
  );

  test(
    'startup clears interrupted playback and old teaching copies without touching books',
    () async {
      final old = await Directory.fromUri(
        documents.uri.resolve('offline_media/'),
      ).create(recursive: true);
      final oldAudio = File.fromUri(old.uri.resolve('sermon_123.mp3'))
        ..writeAsStringSync('old audio');
      final book = File.fromUri(old.uri.resolve('book_123.pdf'))
        ..writeAsStringSync('book');
      await temporary.create();
      final playback = File.fromUri(temporary.uri.resolve('interrupted.mp3'))
        ..writeAsStringSync('clear audio');
      await store().initialize();
      expect(await oldAudio.exists(), isFalse);
      expect(await playback.exists(), isFalse);
      expect(await book.readAsString(), 'book');
    },
  );

  test(
    'renewal updates the license without transferring audio again',
    () async {
      final disk = store();
      final expired = license(expired: true);
      await disk.save(
        uid: 'member-a',
        license: expired,
        extension: 'mp3',
        audio: Stream.value([1, 2, 3]),
        checkAccess: () {},
      );
      Get.testMode = true;
      final auth = Get.put<AuthService>(_Session()) as _Session;
      auth.switchTo('member-a');
      final server = _Server()..online = false;
      final service = Get.put(
        OfflineTeachingsService(auth, store: disk, api: server),
      );
      await expectLater(
        service.preparePlayback(expired.teaching.id),
        throwsA(isA<TeachingDownloadException>()),
      );
      server.online = true;
      final playback = (await service.preparePlayback(expired.teaching.id))!;
      expect(
        playback.entry.license.permitsPlaybackAt(DateTime.now().toUtc()),
        isTrue,
      );
      expect(server.transfers, 0);
      await service.discardPlayback(playback.file);
      auth.switchTo('member-b');
      expect(await service.preparePlayback(expired.teaching.id), isNull);
    },
  );

  testWidgets(
    'Downloads opens a saved lesson in the player without a network request and removes it',
    (tester) async {
      Get.testMode = true;
      final auth = Get.put<AuthService>(_Session()) as _Session;
      Get.put<EntitlementService>(_Entitlements());
      auth.switchTo('member-a');
      final server = _Server();
      final disk = store();
      late OfflineTeachingsService service;
      final messenger = tester.binding.defaultBinaryMessenger;
      const storage = MethodChannel('plugins.flutter.io/path_provider');
      // GetStorage holds its files open for the lifetime of this test process.
      final settings = (await tester.runAsync(
        () => Directory(
          '.dart_tool/offline-teachings-test-settings',
        ).create(recursive: true),
      ))!;
      messenger.setMockMethodCallHandler(storage, (call) async {
        return switch (call.method) {
          'getApplicationDocumentsDirectory' => settings.absolute.path,
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(storage, null));
      await tester.runAsync(() async {
        await GetStorage.init();
        service = Get.put(
          OfflineTeachingsService(auth, store: disk, api: server),
        );
        await service.download(teaching());
      });
      server.online = false;
      final started = Completer<void>();
      const player = MethodChannel('xyz.luan/audioplayers');
      const global = MethodChannel('xyz.luan/audioplayers.global');
      final channels = <MethodChannel>[
        player,
        global,
        const MethodChannel('xyz.luan/audioplayers.global/events'),
      ];
      for (final channel in channels.skip(1)) {
        messenger.setMockMethodCallHandler(channel, (_) async => null);
      }
      String? playedPath;
      messenger.setMockMethodCallHandler(player, (call) async {
        final id = (call.arguments as Map?)?['playerId'];
        if (call.method == 'create') {
          final events = MethodChannel('xyz.luan/audioplayers/events/$id');
          channels.add(events);
          messenger.setMockMethodCallHandler(events, (_) async => null);
        }
        if (call.method == 'setSourceUrl') {
          expect(call.arguments['isLocal'], true);
          playedPath = call.arguments['url'] as String;
          final path = playedPath!;
          final file = path.startsWith('file:')
              ? File.fromUri(Uri.parse(path))
              : File(path);
          expect(file.readAsBytesSync(), [1, 2, 3, 4]);
          await messenger.handlePlatformMessage(
            'xyz.luan/audioplayers/events/$id',
            const StandardMethodCodec().encodeSuccessEnvelope({
              'event': 'audio.onPrepared',
              'value': true,
            }),
            (_) {},
          );
        }
        if (call.method == 'resume' && !started.isCompleted) started.complete();
        if (call.method == 'getDuration' ||
            call.method == 'getCurrentPosition') {
          return 0;
        }
        return null;
      });
      addTearDown(() {
        for (final channel in channels) {
          messenger.setMockMethodCallHandler(channel, null);
        }
      });
      await tester.pumpWidget(
        GetMaterialApp(
          translations: PremiumStrings(),
          locale: const Locale('en', 'US'),
          theme: const Sanctuary(false).theme,
          home: const DownloadsView(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Community Prayer'), findsOneWidget);
      await tester.tap(find.text('Community Prayer'));
      await tester.pumpAndSettle();

      Future<void> pumpUntil(bool Function() complete) async {
        for (var step = 0; step < 100 && !complete(); step++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 15));
        }
        expect(complete(), isTrue);
      }

      await tester.tap(find.byTooltip('Play'));
      await pumpUntil(() => started.isCompleted);
      expect(playedPath, isNotNull);
      expect(server.licenses, 1);
      expect(server.transfers, 1);

      final path = playedPath!;
      final playedFile = path.startsWith('file:')
          ? File.fromUri(Uri.parse(path))
          : File(path);
      await tester.tap(find.byTooltip('Back'));
      await pumpUntil(() => !playedFile.existsSync());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Download options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove download'));
      await pumpUntil(() => service.entries.isEmpty);
      await tester.pumpAndSettle();
      expect(find.text('No downloads yet'), findsOneWidget);
      expect(service.entries, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
