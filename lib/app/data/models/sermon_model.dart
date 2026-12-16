import 'package:intl/intl.dart'; // Add 'intl' to your pubspec.yaml

class SermonModel {
  final String id;
  final String title;
  final String pastorName;
  final String rawDate; // Store the original string
  final String imageUrl;
  final String? audioUrl;
  final bool? audioAvailable;
  final String seriesId, series, duration, description;
  final String slug;
  final bool isPremium;
  final bool isFreePreview, comingSoon;

  SermonModel({
    required this.id,
    required this.title,
    required this.pastorName,
    required this.rawDate,
    required this.imageUrl,
    this.audioUrl,
    this.audioAvailable,
    required this.slug,
    this.isPremium = false,
    this.isFreePreview = false,
    this.comingSoon = false,
    this.seriesId = '',
    this.series = '',
    this.description = '',
    this.duration = '',
  });

  // 🔥 NEW: Beautiful Date Formatter
  String get formattedDate {
    try {
      DateTime dt = DateTime.parse(rawDate);
      return DateFormat('MMM d, yyyy').format(dt); // e.g., "May 1, 2024"
    } catch (e) {
      return rawDate;
    }
  }

  factory SermonModel.fromJson(Map<String, dynamic> json) => SermonModel(
    id: json['_id'] ?? '',
    title: json['title'] ?? 'Untitled',
    pastorName: json['pastor_name'] ?? 'Unknown Pastor',
    rawDate: json['date'] ?? '',
    imageUrl: json['cover_image'] ?? '',
    audioUrl: json['audio_file'],
    audioAvailable: json['audio_available'] as bool?,
    seriesId:
        (json['category'] is Map ? json['category']['_id'] : json['category'])
            ?.toString() ??
        '',
    series:
        (json['category'] is Map
                ? json['category']['name']
                : json['series_name'])
            ?.toString() ??
        '',
    description: json['description']?.toString() ?? '',
    duration: json['duration_label']?.toString() ?? '',
    slug: json['slug'] ?? '',
    isPremium: json['is_premium'] ?? false,
    isFreePreview: json['is_free_preview'] ?? json['isFreePreview'] ?? false,
    comingSoon: json['coming_soon'] ?? json['comingSoon'] ?? false,
  );
}
