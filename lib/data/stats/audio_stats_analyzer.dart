import 'package:flutter/foundation.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/util/formatters.dart';
import 'audio_stats_export_io.dart' as export_impl;
import 'audio_stats_models.dart';

@immutable
class AudioTopTrackStat {
  const AudioTopTrackStat({
    required this.contentUri,
    required this.title,
    required this.artist,
    required this.folderName,
    required this.listeningSec,
    required this.playCount,
    required this.timeSavedSec,
  });

  final String contentUri;
  final String title;
  final String artist;
  final String folderName;
  final int listeningSec;
  final int playCount;
  final int timeSavedSec;
}

@immutable
class AudioTopFolderStat {
  const AudioTopFolderStat({
    required this.folderId,
    required this.folderName,
    required this.listeningSec,
    required this.playCount,
    required this.timeSavedSec,
  });

  final String folderId;
  final String folderName;
  final int listeningSec;
  final int playCount;
  final int timeSavedSec;
}

@immutable
class AudioStatsSummary {
  const AudioStatsSummary({
    required this.filter,
    required this.totalListeningSec,
    required this.totalPlayCount,
    required this.totalTimeSavedSec,
    required this.uniqueTracksPlayed,
    required this.uniqueFoldersPlayed,
    required this.topTracks,
    required this.topFolders,
  });

  final AudioStatsTimeFilter filter;
  final int totalListeningSec;
  final int totalPlayCount;
  final int totalTimeSavedSec;
  final int uniqueTracksPlayed;
  final int uniqueFoldersPlayed;
  final List<AudioTopTrackStat> topTracks;
  final List<AudioTopFolderStat> topFolders;

  double get listeningHours => totalListeningSec / 3600.0;
}

class AudioStatsAnalyzer {
  const AudioStatsAnalyzer._();

  static AudioStatsSummary analyze(
    AudioListeningStatsState state, {
    required AudioStatsTimeFilter filter,
    DateTime? now,
    int? topLimit = 10,
  }) {
    if (filter == AudioStatsTimeFilter.all) {
      final allTracks = state.tracks.values
          .where(
            (t) =>
                t.listeningSec > 0 || t.playCount > 0 || t.timeSavedSec > 0,
          )
          .map(
            (t) => AudioTopTrackStat(
              contentUri: t.contentUri,
              title: t.title.isNotEmpty ? t.title : t.contentUri,
              artist: t.artist,
              folderName: t.folderName,
              listeningSec: t.listeningSec,
              playCount: t.playCount,
              timeSavedSec: t.timeSavedSec,
            ),
          )
          .toList()
        ..sort(_compareTracks);

      final allFolders = state.folders.values
          .where(
            (f) =>
                f.listeningSec > 0 || f.playCount > 0 || f.timeSavedSec > 0,
          )
          .map(
            (f) => AudioTopFolderStat(
              folderId: f.folderId,
              folderName:
                  f.folderName.isNotEmpty ? f.folderName : f.folderId,
              listeningSec: f.listeningSec,
              playCount: f.playCount,
              timeSavedSec: f.timeSavedSec,
            ),
          )
          .toList()
        ..sort(_compareFolders);

      return AudioStatsSummary(
        filter: filter,
        totalListeningSec: state.totalListeningSec,
        totalPlayCount: state.totalPlayCount,
        totalTimeSavedSec: state.totalTimeSavedSec,
        uniqueTracksPlayed: allTracks.length,
        uniqueFoldersPlayed: allFolders.length,
        topTracks:
            topLimit == null ? allTracks : allTracks.take(topLimit).toList(),
        topFolders: topLimit == null
            ? allFolders
            : allFolders.take(topLimit).toList(),
      );
    }

    final refNow = now ?? DateTime.now();
    final today = DateTime(refNow.year, refNow.month, refNow.day);
    final windowDays = switch (filter) {
      AudioStatsTimeFilter.week => 7,
      AudioStatsTimeFilter.month => 30,
      AudioStatsTimeFilter.year => 365,
      AudioStatsTimeFilter.all => 0,
    };
    final cutoffDate = today.subtract(Duration(days: windowDays - 1));
    final cutoffKey = formatDateKey(cutoffDate);
    final todayKey = formatDateKey(today);

    var totalListeningSec = 0;
    var totalPlayCount = 0;
    var totalTimeSavedSec = 0;

    final trackListening = <String, int>{};
    final trackPlays = <String, int>{};
    final trackSaved = <String, int>{};
    final trackUris = <String>{};

    final folderListening = <String, int>{};
    final folderPlays = <String, int>{};
    final folderSaved = <String, int>{};
    final folderIds = <String>{};

    for (final entry in state.daily.entries) {
      final key = entry.key;
      if (key.compareTo(cutoffKey) < 0 || key.compareTo(todayKey) > 0) {
        continue;
      }
      final b = entry.value;
      totalListeningSec += b.listeningSec;
      totalPlayCount += b.playCount;
      totalTimeSavedSec += b.timeSavedSec;

      b.trackListeningSec.forEach((uri, sec) {
        if (sec > 0) {
          trackUris.add(uri);
          trackListening[uri] = (trackListening[uri] ?? 0) + sec;
        }
      });
      b.trackPlayCount.forEach((uri, count) {
        if (count > 0) {
          trackUris.add(uri);
          trackPlays[uri] = (trackPlays[uri] ?? 0) + count;
        }
      });
      b.trackTimeSavedSec.forEach((uri, sec) {
        if (sec > 0) {
          trackUris.add(uri);
          trackSaved[uri] = (trackSaved[uri] ?? 0) + sec;
        }
      });

      b.folderListeningSec.forEach((id, sec) {
        if (sec > 0) {
          folderIds.add(id);
          folderListening[id] = (folderListening[id] ?? 0) + sec;
        }
      });
      b.folderPlayCount.forEach((id, count) {
        if (count > 0) {
          folderIds.add(id);
          folderPlays[id] = (folderPlays[id] ?? 0) + count;
        }
      });
      b.folderTimeSavedSec.forEach((id, sec) {
        if (sec > 0) {
          folderIds.add(id);
          folderSaved[id] = (folderSaved[id] ?? 0) + sec;
        }
      });
    }

    final allTracks = [
      for (final uri in trackUris)
        AudioTopTrackStat(
          contentUri: uri,
          title: (state.tracks[uri]?.title.isNotEmpty == true)
              ? state.tracks[uri]!.title
              : uri,
          artist: state.tracks[uri]?.artist ?? '',
          folderName: state.tracks[uri]?.folderName ?? '',
          listeningSec: trackListening[uri] ?? 0,
          playCount: trackPlays[uri] ?? 0,
          timeSavedSec: trackSaved[uri] ?? 0,
        ),
    ]..sort(_compareTracks);

    final allFolders = [
      for (final id in folderIds)
        AudioTopFolderStat(
          folderId: id,
          folderName: (state.folders[id]?.folderName.isNotEmpty == true)
              ? state.folders[id]!.folderName
              : id,
          listeningSec: folderListening[id] ?? 0,
          playCount: folderPlays[id] ?? 0,
          timeSavedSec: folderSaved[id] ?? 0,
        ),
    ]..sort(_compareFolders);

    return AudioStatsSummary(
      filter: filter,
      totalListeningSec: totalListeningSec,
      totalPlayCount: totalPlayCount,
      totalTimeSavedSec: totalTimeSavedSec,
      uniqueTracksPlayed: allTracks.length,
      uniqueFoldersPlayed: allFolders.length,
      topTracks:
          topLimit == null ? allTracks : allTracks.take(topLimit).toList(),
      topFolders:
          topLimit == null ? allFolders : allFolders.take(topLimit).toList(),
    );
  }

  static int _compareTracks(AudioTopTrackStat a, AudioTopTrackStat b) {
    final byListen = b.listeningSec.compareTo(a.listeningSec);
    if (byListen != 0) return byListen;
    final byPlays = b.playCount.compareTo(a.playCount);
    if (byPlays != 0) return byPlays;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  static int _compareFolders(AudioTopFolderStat a, AudioTopFolderStat b) {
    final byListen = b.listeningSec.compareTo(a.listeningSec);
    if (byListen != 0) return byListen;
    final byPlays = b.playCount.compareTo(a.playCount);
    if (byPlays != 0) return byPlays;
    return a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase());
  }
}

class AudioStatsCsvExporter {
  const AudioStatsCsvExporter._();

  static const List<String> csvHeaders = [
    'Section',
    'Rank',
    'Name',
    'Secondary',
    'Folder',
    'ListeningSeconds',
    'ListeningFormatted',
    'PlayCount',
    'TimeSavedSeconds',
  ];

  static bool _isFormulaPrefixChar(String ch) {
    return ch == '=' ||
        ch == '+' ||
        ch == '-' ||
        ch == '@' ||
        ch == '\t' ||
        ch == '\r';
  }

  /// Sanitizes spreadsheet formula-injection triggers (`=`, `+`, `-`, `@`,
  /// `\t`, `\r` at start or after leading whitespace) and escapes per RFC-4180.
  static String escapeCsvCell(String raw) {
    final trimmedLeft = raw.trimLeft();
    final needsFormulaPrefix =
        (raw.isNotEmpty && _isFormulaPrefixChar(raw[0])) ||
            (trimmedLeft.isNotEmpty && _isFormulaPrefixChar(trimmedLeft[0]));
    final safe = needsFormulaPrefix ? "'$raw" : raw;

    if (safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      return '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }

  static String _csvRow(List<String> cells) =>
      cells.map(escapeCsvCell).join(',');

  static String buildCsv(AudioStatsSummary summary, {DateTime? exportedAt}) {
    final lines = <String>[
      _csvRow(csvHeaders),
      _csvRow([
        'Summary',
        'Total',
        summary.filter.name,
        '',
        '',
        '${summary.totalListeningSec}',
        Formatters.formatDuration(
          Duration(seconds: summary.totalListeningSec),
        ),
        '${summary.totalPlayCount}',
        '${summary.totalTimeSavedSec}',
      ]),
    ];

    for (var i = 0; i < summary.topTracks.length; i++) {
      final t = summary.topTracks[i];
      lines.add(
        _csvRow([
          'Track',
          '${i + 1}',
          t.title,
          t.artist,
          t.folderName,
          '${t.listeningSec}',
          Formatters.formatDuration(Duration(seconds: t.listeningSec)),
          '${t.playCount}',
          '${t.timeSavedSec}',
        ]),
      );
    }

    for (var i = 0; i < summary.topFolders.length; i++) {
      final f = summary.topFolders[i];
      lines.add(
        _csvRow([
          'Folder',
          '${i + 1}',
          f.folderName,
          '',
          f.folderName,
          '${f.listeningSec}',
          Formatters.formatDuration(Duration(seconds: f.listeningSec)),
          '${f.playCount}',
          '${f.timeSavedSec}',
        ]),
      );
    }

    return lines.join('\n');
  }

  static Future<bool> exportCsv({
    required AudioStatsSummary summary,
    required OHPlatformBridge bridge,
    DateTime? now,
    Future<bool> Function(String csv, String fileName)? overrideExporter,
  }) async {
    final dt = now ?? DateTime.now();
    final yyyymmdd =
        '${dt.year.toString().padLeft(4, '0')}${dt.month.toString().padLeft(2, '0')}${dt.day.toString().padLeft(2, '0')}';
    final fileName = 'oh_audio_stats_${summary.filter.name}_$yyyymmdd.csv';
    final csv = buildCsv(summary, exportedAt: dt);

    if (overrideExporter != null) {
      return overrideExporter(csv, fileName);
    }
    return export_impl.exportAudioStatsCsv(
      csv: csv,
      fileName: fileName,
      bridge: bridge,
    );
  }
}
