import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/book_model.dart';
import '../models/downloaded_book.dart';
import 'private_downloads_directory.dart';

const maxBookPdfBytes = 100 * 1024 * 1024;

typedef _BookFolder = ({Directory directory, String tag, SecretKey key});

class OfflineBookStore {
  final _cipher = AesGcm.with256bits();
  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accountName: 'MissionForNation.OfflineBooks',
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  final _opening = <String, Future<_BookFolder>>{};

  static const _chunkSize = 256 * 1024;
  static const _maxMetadataBytes = 256 * 1024;
  static final _fileName = RegExp(r'^([0-9a-f]{64})\.book$');

  Future<void> forgetAccount(String uid) async {
    final tag = await _tag(uid);
    await _opening[uid]?.then<void>((_) {}, onError: (Object _) {});
    await _storage.delete(key: 'book-key-v1.$tag');
    final root = await privateDownloadsDirectory();
    await removeAccountDownloadFolder(
      Directory.fromUri(root.uri.resolve('books-v1/$tag/')),
    );
  }

  Future<String> _tag(String value) async {
    final hash = await Sha256().hash(utf8.encode(value));
    return hash.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  Future<_BookFolder> _open(String uid) async {
    final pending = _opening.putIfAbsent(uid, () async {
      final tag = await _tag(uid);
      final root = await privateDownloadsDirectory();
      final directory = await Directory.fromUri(
        root.uri.resolve('books-v1/$tag/'),
      ).create(recursive: true);
      final name = 'book-key-v1.$tag';
      final encoded = await _storage.read(key: name);
      final SecretKey key;
      if (encoded == null) {
        key = await _cipher.newSecretKey();
        await _storage.write(
          key: name,
          value: base64Encode(await key.extractBytes()),
        );
      } else {
        final bytes = base64Decode(encoded);
        if (bytes.length != 32) throw const FormatException('Invalid book key');
        key = SecretKey(bytes);
      }
      return (directory: directory, tag: tag, key: key);
    });
    try {
      return await pending;
    } finally {
      if (identical(_opening[uid], pending)) _opening.remove(uid);
    }
  }

  File _file(_BookFolder folder, String name) =>
      File.fromUri(folder.directory.uri.resolve(name));

  List<int> _aad(_BookFolder folder, String tag, String section) =>
      utf8.encode('book-v1:$section:${folder.tag}:$tag');

  int get _boxOverhead => _cipher.nonceLength + _cipher.macAlgorithm.macLength;

  Future<List<int>> _decrypt(List<int> bytes, SecretKey key, List<int> aad) =>
      _cipher.decrypt(
        SecretBox.fromConcatenation(
          bytes,
          nonceLength: _cipher.nonceLength,
          macLength: _cipher.macAlgorithm.macLength,
        ),
        secretKey: key,
        aad: aad,
      );

  Future<List<DownloadedBook>> load(String uid) async {
    final folder = await _open(uid);
    final stale = DateTime.now().subtract(const Duration(days: 1));
    final list = <DownloadedBook>[];
    await for (final entity in folder.directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      try {
        if (name.endsWith('.part')) {
          if ((await entity.lastModified()).isBefore(stale)) {
            await _discard(entity);
          }
          continue;
        }
        final match = _fileName.firstMatch(name);
        if (match == null) continue;
        final input = await entity.open();
        try {
          final header = await _readHeader(input, folder, match[1]!);
          list.add(
            DownloadedBook(
              book: header.book,
              byteCount: header.bytes,
              savedAt: await entity.lastModified(),
            ),
          );
        } finally {
          await input.close();
        }
      } on Exception {
        // Ignore a removed, incomplete, or unreadable local file.
      } on TypeError {
        // Ignore malformed metadata from an unreadable local file.
      }
    }
    return list;
  }

  // Authenticated PDF chunks, followed by encrypted metadata and its length.
  Future<DownloadedBook> save({
    required String uid,
    required BookModel book,
    required Stream<Uint8List> pdf,
    required void Function() checkAccess,
  }) async {
    final folder = await _open(uid);
    final tag = await _tag(book.id);
    final version = base64UrlEncode(_cipher.newNonce());
    final part = _file(folder, '$tag-$version.part');
    try {
      checkAccess();
      final output = await part.open(mode: FileMode.write);
      var size = 0;
      try {
        final buffer = Uint8List(_chunkSize);
        var filled = 0;
        var frame = 0;
        Future<void> writeFrame(Uint8List bytes) async {
          checkAccess();
          final box = await _cipher.encrypt(
            bytes,
            secretKey: folder.key,
            aad: _aad(folder, tag, '$version:${frame++}'),
          );
          await output.writeFrom(box.concatenation());
        }

        await for (final chunk in pdf) {
          checkAccess();
          size += chunk.length;
          if (size > maxBookPdfBytes) {
            throw const FormatException('Book PDF is too large');
          }
          for (var offset = 0; offset < chunk.length;) {
            final count = min(_chunkSize - filled, chunk.length - offset);
            buffer.setRange(filled, filled + count, chunk, offset);
            filled += count;
            offset += count;
            if (filled == _chunkSize) {
              await writeFrame(buffer);
              filled = 0;
            }
          }
        }
        if (size == 0) throw const FormatException('Book PDF is empty');
        if (filled > 0) {
          await writeFrame(Uint8List.sublistView(buffer, 0, filled));
        }
        final metadata = (await _cipher.encrypt(
          utf8.encode(
            jsonEncode({
              '_id': book.id,
              'title': book.title,
              'author': book.author,
              'price': book.price,
              'coverImage': book.imageUrl,
              'category': book.category,
              'description': book.description,
              'byteCount': size,
              'version': version,
            }),
          ),
          secretKey: folder.key,
          aad: _aad(folder, tag, 'metadata'),
        )).concatenation();
        if (metadata.length > _maxMetadataBytes) {
          throw const FormatException('Book metadata is too large');
        }
        final length = ByteData(4)..setUint32(0, metadata.length);
        await output.writeFrom(metadata);
        await output.writeFrom(length.buffer.asUint8List());
        await output.flush();
      } finally {
        await output.close();
      }
      checkAccess();
      await part.rename(_file(folder, '$tag.book').path);
      return DownloadedBook(
        book: book,
        byteCount: size,
        savedAt: DateTime.now(),
      );
    } finally {
      await _discard(part);
    }
  }

  Future<({BookModel book, int bytes, String version})> _readHeader(
    RandomAccessFile input,
    _BookFolder folder,
    String tag,
  ) async {
    final end = await input.length() - 4;
    if (end <= 0) throw const FormatException('Missing book metadata');
    await input.setPosition(end);
    final metadataLength = ByteData.sublistView(
      await input.read(4),
    ).getUint32(0);
    final payloadLength = end - metadataLength;
    if (metadataLength <= _boxOverhead ||
        metadataLength > _maxMetadataBytes ||
        payloadLength <= _boxOverhead) {
      throw const FormatException('Invalid book file length');
    }
    await input.setPosition(payloadLength);
    final clear = await _decrypt(
      await input.read(metadataLength),
      folder.key,
      _aad(folder, tag, 'metadata'),
    );
    final json = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
    final book = BookModel.fromJson(json)..isPurchased = true;
    final bytes = json['byteCount'] as int;
    final version = json['version'] as String;
    final frames = (bytes + _chunkSize - 1) ~/ _chunkSize;
    if (book.id.isEmpty ||
        await _tag(book.id) != tag ||
        bytes <= 0 ||
        bytes > maxBookPdfBytes ||
        bytes + frames * _boxOverhead != payloadLength) {
      throw const FormatException('Invalid book metadata');
    }
    return (book: book, bytes: bytes, version: version);
  }

  Future<Uint8List> read(
    String uid,
    String id,
    void Function() checkAccess,
  ) async {
    final folder = await _open(uid);
    final tag = await _tag(id);
    checkAccess();
    final input = await _file(folder, '$tag.book').open();
    try {
      final header = await _readHeader(input, folder, tag);
      await input.setPosition(0);
      final pdf = Uint8List(header.bytes);
      var frame = 0;
      for (var offset = 0; offset < pdf.length;) {
        checkAccess();
        final size = min(pdf.length - offset, _chunkSize);
        final boxed = await input.read(size + _boxOverhead);
        if (boxed.length != size + _boxOverhead) {
          throw const FormatException('Incomplete book PDF');
        }
        final bytes = await _decrypt(
          boxed,
          folder.key,
          _aad(folder, tag, '${header.version}:${frame++}'),
        );
        pdf.setRange(offset, offset + size, bytes);
        offset += size;
      }
      checkAccess();
      return pdf;
    } finally {
      await input.close();
    }
  }

  Future<void> remove(String uid, String id) async {
    final folder = await _open(uid);
    final file = _file(folder, '${await _tag(id)}.book');
    if (await file.exists()) await file.delete();
  }

  Future<void> _discard(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      // Interrupted temporary files are cleaned on a later load.
    }
  }
}
