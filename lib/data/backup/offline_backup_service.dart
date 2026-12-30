import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../store/extended_metadata_models.dart';

/// Structured `.ohbackup` payload supporting schema v1 (legacy) and v2 (full
/// offline backup including audio queues, stats, customization, lyrics,
/// playlists, bookmarks, and audio folder configs).
@immutable
class BackupPayload {
  const BackupPayload({
    required this.extendedMetadata,
    required this.preferences,
    this.favoriteUris = const [],
    this.audioQueuesJson,
    this.audioStatsJson,
    this.audioCustomizationJson,
    this.audioLyricsJson,
    this.playlists = const [],
    this.bookmarks = const [],
    this.audioFolderConfigs = const [],
    this.schemaVersion = OfflineBackupService.currentSchemaVersion,
    this.exportedAtMs = 0,
  });

  final ExtendedMetadataState extendedMetadata;
  final Map<String, dynamic> preferences;
  final List<String> favoriteUris;
  final String? audioQueuesJson;
  final String? audioStatsJson;
  final String? audioCustomizationJson;
  final String? audioLyricsJson;
  final List<Map<String, dynamic>> playlists;
  final List<Map<String, dynamic>> bookmarks;
  final List<Map<String, dynamic>> audioFolderConfigs;
  final int schemaVersion;
  final int exportedAtMs;
}

/// Serializes and validates `.ohbackup` JSON archives for 100% offline
/// backup and restore of preferences, folder presets, aliases, study notes,
/// playlists, bookmarks, and Pro Audio stores.
abstract final class OfflineBackupService {
  OfflineBackupService._();

  static const int currentSchemaVersion = 2;
  static const int maxSupportedSchemaVersion = 2;
  static const String fileExtension = 'ohbackup';

  static String encodeBackup({
    required ExtendedMetadataState extendedMetadata,
    required Map<String, dynamic> preferences,
    List<String> favoriteUris = const [],
    String? audioQueuesJson,
    String? audioStatsJson,
    String? audioCustomizationJson,
    String? audioLyricsJson,
    List<Map<String, dynamic>> playlists = const [],
    List<Map<String, dynamic>> bookmarks = const [],
    List<Map<String, dynamic>> audioFolderConfigs = const [],
  }) {
    final payload = <String, dynamic>{
      'app': 'OHPlayer',
      'schemaVersion': currentSchemaVersion,
      'exportedAtMs': DateTime.now().millisecondsSinceEpoch,
      'extendedMetadata': extendedMetadata.toBackupJson(),
      'preferences': preferences,
      'favoriteUris': favoriteUris,
      'audioQueuesJson': ?audioQueuesJson,
      'audioStatsJson': ?audioStatsJson,
      'audioCustomizationJson': ?audioCustomizationJson,
      'audioLyricsJson': ?audioLyricsJson,
      if (playlists.isNotEmpty) 'playlists': playlists,
      if (bookmarks.isNotEmpty) 'bookmarks': bookmarks,
      if (audioFolderConfigs.isNotEmpty)
        'audioFolderConfigs': audioFolderConfigs,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static List<Map<String, dynamic>> _decodeMapList(dynamic raw) {
    if (raw is! List) return const [];
    final out = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) {
        out.add(item.map((k, v) => MapEntry(k.toString(), v)));
      }
    }
    return List<Map<String, dynamic>>.unmodifiable(out);
  }

  static String? _decodeOptionalString(dynamic raw) {
    if (raw == null) return null;
    if (raw is String) return raw;
    return raw.toString();
  }

  static ({
    bool ok,
    int schemaVersion,
    ExtendedMetadataState? extendedMetadata,
    Map<String, dynamic>? preferences,
    List<String> favoriteUris,
    String? audioQueuesJson,
    String? audioStatsJson,
    String? audioCustomizationJson,
    String? audioLyricsJson,
    List<Map<String, dynamic>> playlists,
    List<Map<String, dynamic>> bookmarks,
    List<Map<String, dynamic>> audioFolderConfigs,
    BackupPayload? payload,
    String? errorCode,
    String? error,
  }) decodeBackup(String rawJson) {
    ({
      bool ok,
      int schemaVersion,
      ExtendedMetadataState? extendedMetadata,
      Map<String, dynamic>? preferences,
      List<String> favoriteUris,
      String? audioQueuesJson,
      String? audioStatsJson,
      String? audioCustomizationJson,
      String? audioLyricsJson,
      List<Map<String, dynamic>> playlists,
      List<Map<String, dynamic>> bookmarks,
      List<Map<String, dynamic>> audioFolderConfigs,
      BackupPayload? payload,
      String? errorCode,
      String? error,
    }) fail(String code, String message, {int version = 0}) => (
          ok: false,
          schemaVersion: version,
          extendedMetadata: null,
          preferences: null,
          favoriteUris: const [],
          audioQueuesJson: null,
          audioStatsJson: null,
          audioCustomizationJson: null,
          audioLyricsJson: null,
          playlists: const [],
          bookmarks: const [],
          audioFolderConfigs: const [],
          payload: null,
          errorCode: code,
          error: message,
        );

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return fail('invalid_format', 'Invalid backup format');
      }
      if (decoded['app'] != 'OHPlayer') {
        return fail('invalid_format', 'Not an OH Player backup file');
      }
      final rawVersion = decoded['schemaVersion'];
      final schemaVersion = rawVersion is num ? rawVersion.toInt() : 1;
      if (schemaVersion < 1 || schemaVersion > maxSupportedSchemaVersion) {
        return fail(
          'unsupported_version',
          'Unsupported backup version: $schemaVersion',
          version: schemaVersion,
        );
      }

      final rawExt = decoded['extendedMetadata'];
      final ext = rawExt is Map<String, dynamic>
          ? ExtendedMetadataState.fromBackupJson(rawExt)
          : const ExtendedMetadataState();
      final rawPrefs = decoded['preferences'];
      final prefs =
          rawPrefs is Map<String, dynamic> ? rawPrefs : <String, dynamic>{};
      final rawFavs = decoded['favoriteUris'];
      final favs = rawFavs is List
          ? rawFavs.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const <String>[];

      final audioQueuesJson = _decodeOptionalString(decoded['audioQueuesJson']);
      final audioStatsJson = _decodeOptionalString(decoded['audioStatsJson']);
      final audioCustomizationJson =
          _decodeOptionalString(decoded['audioCustomizationJson']);
      final audioLyricsJson = _decodeOptionalString(decoded['audioLyricsJson']);
      final playlists = _decodeMapList(decoded['playlists']);
      final bookmarks = _decodeMapList(decoded['bookmarks']);
      final audioFolderConfigs = _decodeMapList(decoded['audioFolderConfigs']);
      final exportedAtMs = (decoded['exportedAtMs'] as num?)?.toInt() ?? 0;

      final payload = BackupPayload(
        extendedMetadata: ext,
        preferences: prefs,
        favoriteUris: favs,
        audioQueuesJson: audioQueuesJson,
        audioStatsJson: audioStatsJson,
        audioCustomizationJson: audioCustomizationJson,
        audioLyricsJson: audioLyricsJson,
        playlists: playlists,
        bookmarks: bookmarks,
        audioFolderConfigs: audioFolderConfigs,
        schemaVersion: schemaVersion,
        exportedAtMs: exportedAtMs,
      );

      return (
        ok: true,
        schemaVersion: schemaVersion,
        extendedMetadata: ext,
        preferences: prefs,
        favoriteUris: favs,
        audioQueuesJson: audioQueuesJson,
        audioStatsJson: audioStatsJson,
        audioCustomizationJson: audioCustomizationJson,
        audioLyricsJson: audioLyricsJson,
        playlists: playlists,
        bookmarks: bookmarks,
        audioFolderConfigs: audioFolderConfigs,
        payload: payload,
        errorCode: null,
        error: null,
      );
    } catch (e) {
      return fail('invalid_format', e.toString());
    }
  }
}
