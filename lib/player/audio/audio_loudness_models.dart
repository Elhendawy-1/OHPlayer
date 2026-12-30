import 'package:flutter/foundation.dart';

@immutable
class AudioLoudnessInfo {
  const AudioLoudnessInfo({
    required this.contentUri,
    this.sizeBytes = 0,
    this.dateModifiedSec = 0,
    this.hasReplayGainTag = false,
    this.tagTrackGainDb,
    this.tagAlbumGainDb,
    this.measuredRmsDbfs,
    this.peakDbfs,
    this.recommendedGainDb = 0.0,
  });

  final String contentUri;
  final int sizeBytes;
  final int dateModifiedSec;
  final bool hasReplayGainTag;
  final double? tagTrackGainDb;
  final double? tagAlbumGainDb;
  final double? measuredRmsDbfs;
  final double? peakDbfs;
  final double recommendedGainDb;

  String get cacheKey => buildCacheKey(
        contentUri: contentUri,
        sizeBytes: sizeBytes,
        dateModifiedSec: dateModifiedSec,
      );

  static String buildCacheKey({
    required String contentUri,
    int sizeBytes = 0,
    int dateModifiedSec = 0,
  }) =>
      '$contentUri|$sizeBytes|$dateModifiedSec';

  AudioLoudnessInfo copyWith({
    String? contentUri,
    int? sizeBytes,
    int? dateModifiedSec,
    bool? hasReplayGainTag,
    double? tagTrackGainDb,
    double? tagAlbumGainDb,
    double? measuredRmsDbfs,
    double? peakDbfs,
    double? recommendedGainDb,
  }) {
    return AudioLoudnessInfo(
      contentUri: contentUri ?? this.contentUri,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      dateModifiedSec: dateModifiedSec ?? this.dateModifiedSec,
      hasReplayGainTag: hasReplayGainTag ?? this.hasReplayGainTag,
      tagTrackGainDb: tagTrackGainDb ?? this.tagTrackGainDb,
      tagAlbumGainDb: tagAlbumGainDb ?? this.tagAlbumGainDb,
      measuredRmsDbfs: measuredRmsDbfs ?? this.measuredRmsDbfs,
      peakDbfs: peakDbfs ?? this.peakDbfs,
      recommendedGainDb: recommendedGainDb ?? this.recommendedGainDb,
    );
  }

  Map<String, dynamic> toJson() => {
        'contentUri': contentUri,
        'sizeBytes': sizeBytes,
        'dateModifiedSec': dateModifiedSec,
        'hasReplayGainTag': hasReplayGainTag,
        if (tagTrackGainDb != null) 'tagTrackGainDb': tagTrackGainDb,
        if (tagAlbumGainDb != null) 'tagAlbumGainDb': tagAlbumGainDb,
        if (measuredRmsDbfs != null) 'measuredRmsDbfs': measuredRmsDbfs,
        if (peakDbfs != null) 'peakDbfs': peakDbfs,
        'recommendedGainDb': recommendedGainDb,
      };

  factory AudioLoudnessInfo.fromJson(Map<String, dynamic> json) {
    return AudioLoudnessInfo(
      contentUri: json['contentUri']?.toString() ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      dateModifiedSec: (json['dateModifiedSec'] as num?)?.toInt() ?? 0,
      hasReplayGainTag: json['hasReplayGainTag'] == true,
      tagTrackGainDb: (json['tagTrackGainDb'] as num?)?.toDouble(),
      tagAlbumGainDb: (json['tagAlbumGainDb'] as num?)?.toDouble(),
      measuredRmsDbfs: (json['measuredRmsDbfs'] as num?)?.toDouble(),
      peakDbfs: (json['peakDbfs'] as num?)?.toDouble(),
      recommendedGainDb:
          (json['recommendedGainDb'] as num?)?.toDouble() ?? 0.0,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AudioLoudnessInfo &&
            other.contentUri == contentUri &&
            other.sizeBytes == sizeBytes &&
            other.dateModifiedSec == dateModifiedSec &&
            other.hasReplayGainTag == hasReplayGainTag &&
            other.tagTrackGainDb == tagTrackGainDb &&
            other.tagAlbumGainDb == tagAlbumGainDb &&
            other.measuredRmsDbfs == measuredRmsDbfs &&
            other.peakDbfs == peakDbfs &&
            other.recommendedGainDb == recommendedGainDb);
  }

  @override
  int get hashCode => Object.hash(
        contentUri,
        sizeBytes,
        dateModifiedSec,
        hasReplayGainTag,
        tagTrackGainDb,
        tagAlbumGainDb,
        measuredRmsDbfs,
        peakDbfs,
        recommendedGainDb,
      );
}
