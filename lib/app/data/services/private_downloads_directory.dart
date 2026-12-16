import 'dart:io';

import 'package:flutter/services.dart';

Future<Directory> privateDownloadsDirectory() async {
  const channel = MethodChannel('church_app/offline_teachings');
  final path = await channel.invokeMethod<String>('storageDirectory');
  if (path == null || path.isEmpty) {
    throw StateError('Private download storage is unavailable');
  }
  return Directory(path);
}

Future<void> removeAccountDownloadFolder(Directory folder) async {
  if (await FileSystemEntity.type(folder.path, followLinks: false) !=
      FileSystemEntityType.directory) {
    return;
  }
  // Each account has its own flat directory of encrypted files.
  await for (final file in folder.list(followLinks: false)) {
    if (file is File || file is Link) await file.delete();
  }
  await folder.delete();
}
