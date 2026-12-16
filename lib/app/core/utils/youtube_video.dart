final _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

String? parseYouTubeVideoId(String? value) {
  final input = value?.trim() ?? '';
  if (input.isEmpty) return null;
  if (_videoIdPattern.hasMatch(input)) return input;

  final uri = Uri.tryParse(input.contains('://') ? input : 'https://$input');
  if (uri == null ||
      !const {'https', 'http'}.contains(uri.scheme) ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  try {
    final segments = uri.pathSegments;
    String? id;
    if (uri.host == 'youtu.be' && segments.length == 1) {
      id = segments.first;
    } else if (const {
      'www.youtube.com',
      'youtube.com',
      'm.youtube.com',
    }.contains(uri.host)) {
      if (uri.path == '/watch') {
        id = uri.queryParameters['v'];
      } else if (segments.length == 2 &&
          const {'live', 'embed', 'shorts'}.contains(segments.first)) {
        id = segments.last;
      }
    }
    return id != null && _videoIdPattern.hasMatch(id) ? id : null;
  } on FormatException {
    return null;
  }
}

Uri? youtubeWatchUrl(String? video) {
  final id = parseYouTubeVideoId(video);
  return id == null ? null : Uri.https('www.youtube.com', '/watch', {'v': id});
}
