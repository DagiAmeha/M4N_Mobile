import 'dart:convert';
import 'dart:typed_data';

import 'sermon_model.dart';

class TeachingOfflineLicense {
  TeachingOfflineLicense({
    required this.teaching,
    required this.contentVersion,
    required this.issuedAt,
    required this.expiresAt,
  });

  final SermonModel teaching;
  final String contentVersion;
  final DateTime issuedAt;
  final DateTime? expiresAt;

  bool permitsPlaybackAt(DateTime now) {
    final expiry = expiresAt;
    if (expiry == null) return !teaching.isPremium;
    // A clock set well before the server issued the license must be checked.
    return now.isBefore(expiry) &&
        !now.add(const Duration(minutes: 5)).isBefore(issuedAt);
  }

  factory TeachingOfflineLicense.fromJson(Map<String, dynamic> json) {
    final teaching = SermonModel.fromJson(
      Map<String, dynamic>.from(json['teaching'] as Map),
    );
    final version = json['contentVersion'] as String;
    final issued = DateTime.parse(json['issuedAt'] as String).toUtc();
    final expires = json['expiresAt'] as String?;
    final expiry = expires == null ? null : DateTime.parse(expires).toUtc();
    if (teaching.id.isEmpty ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(version) ||
        (teaching.isPremium && expiry == null) ||
        (expiry != null && !expiry.isAfter(issued))) {
      throw const FormatException('Invalid offline teaching license');
    }
    return TeachingOfflineLicense(
      teaching: teaching,
      contentVersion: version,
      issuedAt: issued,
      expiresAt: expiry,
    );
  }

  Map<String, dynamic> toJson() => {
    'teaching': {
      '_id': teaching.id,
      'slug': teaching.slug,
      'title': teaching.title,
      'pastor_name': teaching.pastorName,
      'date': teaching.rawDate,
      'cover_image': teaching.imageUrl,
      'category': {'_id': teaching.seriesId, 'name': teaching.series},
      'description': teaching.description,
      'duration_label': teaching.duration,
      'is_premium': teaching.isPremium,
      'is_free_preview': teaching.isFreePreview,
    },
    'contentVersion': contentVersion,
    'issuedAt': issuedAt.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
  };
}

class DownloadedTeaching {
  const DownloadedTeaching({
    required this.license,
    required this.payloadId,
    required this.extension,
    required this.byteCount,
    required this.savedAt,
    this.thumbnail,
  });

  final TeachingOfflineLicense license;
  SermonModel get teaching => license.teaching;
  final String payloadId;
  final String extension;
  final int byteCount;
  final DateTime savedAt;
  final Uint8List? thumbnail;

  DownloadedTeaching withLicense(TeachingOfflineLicense license) =>
      DownloadedTeaching(
        license: license,
        payloadId: payloadId,
        extension: extension,
        byteCount: byteCount,
        savedAt: savedAt,
        thumbnail: thumbnail,
      );

  factory DownloadedTeaching.fromJson(Map<String, dynamic> json) =>
      DownloadedTeaching(
        license: TeachingOfflineLicense.fromJson(json),
        payloadId: json['payloadId'] as String,
        extension: json['extension'] as String,
        byteCount: json['byteCount'] as int,
        savedAt: DateTime.parse(json['savedAt'] as String).toUtc(),
        thumbnail: json['thumbnail'] is String
            ? base64Decode(json['thumbnail'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
    ...license.toJson(),
    'payloadId': payloadId,
    'extension': extension,
    'byteCount': byteCount,
    'savedAt': savedAt.toIso8601String(),
    if (thumbnail != null) 'thumbnail': base64Encode(thumbnail!),
  };
}
