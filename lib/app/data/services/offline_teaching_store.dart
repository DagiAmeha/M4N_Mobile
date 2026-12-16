import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../models/offline_teaching.dart';
import 'private_downloads_directory.dart';

const maxTeachingAudioBytes = 100 * 1024 * 1024;
const teachingAudioExtensions = {'mp3', 'm4a', 'aac', 'wav', 'ogg', 'webm'};

/// The manifest and audio chunks are authenticated separately. The manifest
/// points to a complete payload, so an interrupted replace keeps the old copy.
class OfflineTeachingStore {
  OfflineTeachingStore({
    Future<Directory> Function()? storageDirectory,
    Future<Directory> Function()? playbackDirectory,
    Future<Directory> Function()? legacyDocumentsDirectory,
    FlutterSecureStorage secureStorage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accountName: 'MissionForNation.OfflineAudio',
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  }) : _storageDirectory = storageDirectory ?? privateDownloadsDirectory,
       _playbackDirectory = playbackDirectory ?? _privatePlaybackDirectory,
       _legacyDocuments =
           legacyDocumentsDirectory ?? getApplicationDocumentsDirectory,
       _secureStorage = secureStorage;

  static const _chunkSize = 256 * 1024;
  static const _maxManifestBytes = 1024 * 1024;
  static final _manifestName = RegExp(r'^([0-9a-f]{64})\.manifest$');
  static final _payloadName = RegExp(r'^[0-9a-f]{32}$');
  static final _legacyName = RegExp(r'^sermon_[a-zA-Z0-9_-]{1,128}\.mp3$');

  final Future<Directory> Function() _storageDirectory;
  final Future<Directory> Function() _playbackDirectory;
  final Future<Directory> Function() _legacyDocuments;
  final FlutterSecureStorage _secureStorage;
  final _cipher = AesGcm.with256bits();
  final _keyLoads = <String, Future<SecretKey>>{};
  Future<Directory>? _root;
  Future<Directory>? _playbackRoot;

  static Future<Directory> _privatePlaybackDirectory() async {
    final cache = await getTemporaryDirectory();
    return Directory.fromUri(cache.uri.resolve('teaching_playback/'));
  }

  Future<void> initialize() async {
    await Future.wait([_openRoot(), _openPlaybackRoot()]);
  }

  Future<void> forgetAccount(String uid) async {
    final tag = await _tag(uid);
    await _keyLoads[tag]?.then<void>((_) {}, onError: (Object _) {});
    await _secureStorage.delete(key: 'teaching-download-key-v1.$tag');
    final root = await _storageDirectory();
    await removeAccountDownloadFolder(
      Directory.fromUri(root.uri.resolve('$tag/')),
    );
  }

  Future<Directory> _openRoot() async {
    final pending = _root ??= _initializeRoot();
    try {
      return await pending;
    } catch (_) {
      if (identical(_root, pending)) _root = null;
      rethrow;
    }
  }

  Future<Directory> _initializeRoot() async {
    final root = await (await _storageDirectory()).create(recursive: true);
    // Legacy files had no owner or license. The user can download them again.
    try {
      final documents = await _legacyDocuments();
      final legacy = Directory.fromUri(documents.uri.resolve('offline_media/'));
      if (await legacy.exists()) {
        await for (final entry in legacy.list(followLinks: false)) {
          if (entry is File &&
              _legacyName.hasMatch(entry.uri.pathSegments.last)) {
            await _discard(entry);
          }
        }
      }
    } on FileSystemException {
      // The new store never reads legacy media.
    }
    return root;
  }

  Future<Directory> _openPlaybackRoot() =>
      _playbackRoot ??= _initializePlaybackRoot();

  Future<Directory> _initializePlaybackRoot() async {
    final root = await (await _playbackDirectory()).create(recursive: true);
    // A process killed during playback cannot run the normal cleanup.
    await for (final entry in root.list(followLinks: false)) {
      if (entry is File) await _discard(entry);
    }
    return root;
  }

  String _hex(List<int> bytes) =>
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

  Future<String> _tag(String value) async =>
      _hex((await Sha256().hash(utf8.encode(value))).bytes);

  String _randomName() {
    final random = Random.secure();
    return _hex(List<int>.generate(16, (_) => random.nextInt(256)));
  }

  Future<SecretKey> _loadKey(String account) async {
    final name = 'teaching-download-key-v1.$account';
    final encoded = await _secureStorage.read(key: name);
    if (encoded != null) {
      final bytes = base64Decode(encoded);
      if (bytes.length != 32) {
        throw const FormatException('Invalid offline teaching key');
      }
      return SecretKey(bytes);
    }
    final key = await _cipher.newSecretKey();
    await _secureStorage.write(
      key: name,
      value: base64Encode(await key.extractBytes()),
    );
    return key;
  }

  Future<({String tag, Directory folder, SecretKey key})> _account(
    String uid,
  ) async {
    final tag = await _tag(uid);
    final root = await _openRoot();
    final folder = await Directory.fromUri(root.uri.resolve('$tag/')).create();
    final keyFuture = _keyLoads.putIfAbsent(tag, () => _loadKey(tag));
    try {
      return (tag: tag, folder: folder, key: await keyFuture);
    } finally {
      if (identical(_keyLoads[tag], keyFuture)) _keyLoads.remove(tag);
    }
  }

  File _child(Directory folder, String name) =>
      File.fromUri(folder.uri.resolve(name));

  List<int> _manifestAad(String owner, String teaching) =>
      utf8.encode('teaching-manifest-v1:$owner:$teaching');

  List<int> _audioAad(
    String owner,
    String teaching,
    String payload,
    int frame,
  ) => utf8.encode('teaching-audio-v1:$owner:$teaching:$payload:$frame');

  Future<Uint8List> _encrypt(
    List<int> data,
    SecretKey key,
    List<int> aad,
  ) async =>
      (await _cipher.encrypt(data, secretKey: key, aad: aad)).concatenation();

  Future<List<int>> _decrypt(List<int> data, SecretKey key, List<int> aad) =>
      _cipher.decrypt(
        SecretBox.fromConcatenation(
          data,
          nonceLength: _cipher.nonceLength,
          macLength: _cipher.macAlgorithm.macLength,
        ),
        secretKey: key,
        aad: aad,
      );

  bool _valid(DownloadedTeaching entry) =>
      _payloadName.hasMatch(entry.payloadId) &&
      teachingAudioExtensions.contains(entry.extension) &&
      entry.byteCount > 0 &&
      entry.byteCount <= maxTeachingAudioBytes;

  int get _frameOverhead =>
      _cipher.nonceLength + _cipher.macAlgorithm.macLength;

  int _encryptedLength(int size) =>
      size + ((size + _chunkSize - 1) ~/ _chunkSize) * _frameOverhead;

  Future<DownloadedTeaching?> _readManifest(
    File file,
    String owner,
    String teachingTag,
    SecretKey key,
  ) async {
    try {
      if (await file.length() > _maxManifestBytes) return null;
      final bytes = await _decrypt(
        await file.readAsBytes(),
        key,
        _manifestAad(owner, teachingTag),
      );
      final entry = DownloadedTeaching.fromJson(
        Map<String, dynamic>.from(jsonDecode(utf8.decode(bytes)) as Map),
      );
      if (!_valid(entry) || await _tag(entry.teaching.id) != teachingTag) {
        return null;
      }
      final payload = _child(file.parent, '${entry.payloadId}.audio');
      return await payload.length() == _encryptedLength(entry.byteCount)
          ? entry
          : null;
    } on Exception {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<List<DownloadedTeaching>> load(String uid) async {
    final account = await _account(uid);
    final entries = <DownloadedTeaching>[];
    await for (final file in account.folder.list(followLinks: false)) {
      if (file is! File) continue;
      final match = _manifestName.firstMatch(file.uri.pathSegments.last);
      if (match == null) continue;
      final entry = await _readManifest(
        file,
        account.tag,
        match[1]!,
        account.key,
      );
      if (entry != null) entries.add(entry);
    }
    await _discardInterruptedFiles(account.folder, entries);
    return entries..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  Future<void> _discardInterruptedFiles(
    Directory folder,
    List<DownloadedTeaching> entries,
  ) async {
    final retained = {for (final entry in entries) '${entry.payloadId}.audio'};
    final stale = DateTime.now().subtract(const Duration(days: 1));
    await for (final file in folder.list(followLinks: false)) {
      if (file is! File) continue;
      final name = file.uri.pathSegments.last;
      if ((name.endsWith('.part') ||
              (name.endsWith('.audio') && !retained.contains(name))) &&
          (await file.stat()).modified.isBefore(stale)) {
        await _discard(file);
      }
    }
  }

  Future<void> _writeManifest(
    Directory folder,
    String owner,
    String tag,
    SecretKey key,
    DownloadedTeaching entry,
    void Function() checkAccess,
  ) async {
    final stage = _child(folder, '${_randomName()}.part');
    try {
      final bytes = await _encrypt(
        utf8.encode(jsonEncode(entry.toJson())),
        key,
        _manifestAad(owner, tag),
      );
      if (bytes.length > _maxManifestBytes) {
        throw const FormatException('Teaching metadata is too large');
      }
      await stage.writeAsBytes(bytes, flush: true);
      checkAccess();
      await stage.rename(_child(folder, '$tag.manifest').path);
    } finally {
      await _discard(stage);
    }
  }

  Future<DownloadedTeaching> save({
    required String uid,
    required TeachingOfflineLicense license,
    required String extension,
    required Stream<List<int>> audio,
    required void Function() checkAccess,
    DownloadedTeaching? previous,
    int? expectedBytes,
    Future<Uint8List?>? thumbnail,
    void Function(double?)? onProgress,
  }) async {
    if (!teachingAudioExtensions.contains(extension) ||
        (expectedBytes != null &&
            (expectedBytes <= 0 || expectedBytes > maxTeachingAudioBytes))) {
      throw const FormatException('Unsupported teaching audio');
    }
    final account = await _account(uid);
    final tag = await _tag(license.teaching.id);
    final payloadId = _randomName();
    final stage = _child(account.folder, '$payloadId.part');
    final payload = _child(account.folder, '$payloadId.audio');
    var published = false;
    var size = 0;
    try {
      checkAccess();
      final output = await stage.open(mode: FileMode.write);
      try {
        final buffer = Uint8List(_chunkSize);
        var filled = 0;
        var frame = 0;
        Future<void> writeChunk(List<int> data) async {
          checkAccess();
          await output.writeFrom(
            await _encrypt(
              data,
              account.key,
              _audioAad(account.tag, tag, payloadId, frame++),
            ),
          );
        }

        await for (final bytes in audio) {
          checkAccess();
          size += bytes.length;
          if (size > maxTeachingAudioBytes ||
              (expectedBytes != null && size > expectedBytes)) {
            throw const FormatException('Invalid teaching download size');
          }
          for (var offset = 0; offset < bytes.length;) {
            final count = min(_chunkSize - filled, bytes.length - offset);
            buffer.setRange(filled, filled + count, bytes, offset);
            filled += count;
            offset += count;
            if (filled == _chunkSize) {
              await writeChunk(buffer);
              filled = 0;
            }
          }
          if (expectedBytes != null) onProgress?.call(size / expectedBytes);
        }
        if (size == 0 || (expectedBytes != null && size != expectedBytes)) {
          throw const FormatException('Incomplete teaching download');
        }
        if (filled != 0) {
          await writeChunk(Uint8List.sublistView(buffer, 0, filled));
        }
        await output.flush();
      } finally {
        await output.close();
      }
      await stage.rename(payload.path);
      final entry = DownloadedTeaching(
        license: license,
        payloadId: payloadId,
        extension: extension,
        byteCount: size,
        savedAt: DateTime.now().toUtc(),
        thumbnail: await thumbnail,
      );
      await _writeManifest(
        account.folder,
        account.tag,
        tag,
        account.key,
        entry,
        checkAccess,
      );
      published = true;
      if (previous != null && _valid(previous)) {
        await _discard(_child(account.folder, '${previous.payloadId}.audio'));
      }
      return entry;
    } finally {
      await _discard(stage);
      if (!published) await _discard(payload);
    }
  }

  Future<void> updateLicense(
    String uid,
    DownloadedTeaching entry,
    void Function() checkAccess,
  ) async {
    final account = await _account(uid);
    final tag = await _tag(entry.teaching.id);
    await _writeManifest(
      account.folder,
      account.tag,
      tag,
      account.key,
      entry,
      checkAccess,
    );
  }

  Future<File> preparePlayback(
    String uid,
    DownloadedTeaching entry,
    void Function() checkAccess,
  ) async {
    if (!_valid(entry)) throw const FormatException('Invalid teaching audio');
    final account = await _account(uid);
    final tag = await _tag(entry.teaching.id);
    final source = _child(account.folder, '${entry.payloadId}.audio');
    final temporary = await _openPlaybackRoot();
    final clear = _child(temporary, '${_randomName()}.${entry.extension}');
    if (await source.length() != _encryptedLength(entry.byteCount)) {
      throw const FormatException('Incomplete teaching audio');
    }
    final input = await source.open();
    try {
      checkAccess();
      final output = await clear.open(mode: FileMode.write);
      try {
        var frame = 0;
        for (var remaining = entry.byteCount; remaining > 0;) {
          checkAccess();
          final bytes = min(remaining, _chunkSize);
          final encoded = await input.read(bytes + _frameOverhead);
          final decoded = await _decrypt(
            encoded,
            account.key,
            _audioAad(account.tag, tag, entry.payloadId, frame++),
          );
          await output.writeFrom(decoded);
          remaining -= bytes;
        }
        checkAccess();
        await output.flush();
      } finally {
        await output.close();
      }
      return clear;
    } catch (_) {
      await _discard(clear);
      rethrow;
    } finally {
      await input.close();
    }
  }

  Future<void> remove(String uid, DownloadedTeaching entry) async {
    final account = await _account(uid);
    final tag = await _tag(entry.teaching.id);
    final manifest = _child(account.folder, '$tag.manifest');
    if (await manifest.exists()) await manifest.delete();
    if (_valid(entry)) {
      await _discard(_child(account.folder, '${entry.payloadId}.audio'));
    }
  }

  Future<void> discardPlayback(File file) => _discard(file);

  Future<void> _discard(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      // Normal for an already removed file. Temp files are cleaned on launch.
    }
  }
}
