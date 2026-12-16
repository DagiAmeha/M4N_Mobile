import '../../core/utils/youtube_video.dart';

class LiveStreamModel {
  const LiveStreamModel({
    required this.isLiveNow,
    required this.youtubeVideoId,
  });

  static const offline = LiveStreamModel(isLiveNow: false, youtubeVideoId: '');

  final bool isLiveNow;
  final String youtubeVideoId;

  Uri? get watchUrl => isLiveNow ? youtubeWatchUrl(youtubeVideoId) : null;

  factory LiveStreamModel.fromJson(Map<String, dynamic> json) {
    final rawId =
        json['youtubeVideoId'] ??
        json['youtube_video_id'] ??
        json['videoId'] ??
        json['video_id'] ??
        json['youtubeUrl'] ??
        json['youtube_url'];
    final id = rawId is String ? parseYouTubeVideoId(rawId) : null;
    final live =
        json['youtubeLive'] ??
        json['isLiveNow'] ??
        json['is_live_now'] ??
        json['isLive'];
    return LiveStreamModel(
      isLiveNow: live == true && id != null,
      youtubeVideoId: id ?? '',
    );
  }
}
