import 'dart:convert';

import '../store/extended_metadata_models.dart';

/// Serializes and validates `.ohbackup` JSON archives for 100% offline
/// backup and restore of preferences, folder presets, aliases, and study notes.
abstract final class OfflineBackupService {
  OfflineBackupService._();

  static const int currentSchemaVersion = 1;
  static const String fileExtension = 'ohbackup';

  static String encodeBackup({
    required ExtendedMetadataState extendedMetadata,
    required Map<String, dynamic> preferences,
    List<String> favoriteUris = const [],
  }) {
    final payload = {
      'app': 'OHPlayer',
      'schemaVersion': currentSchemaVersion,
      'exportedAtMs': DateTime.now().millisecondsSinceEpoch,
      'extendedMetadata': extendedMetadata.toBackupJson(),
      'preferences': preferences,
      'favoriteUris': favoriteUris,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static ({
    bool ok,
    ExtendedMetadataState? extendedMetadata,
    Map<String, dynamic>? preferences,
    List<String> favoriteUris,
    String? error,
  }) decodeBackup(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return (
          ok: false,
          extendedMetadata: null,
          preferences: null,
          favoriteUris: const [],
          error: 'Invalid backup format',
        );
      }
      if (decoded['app'] != 'OHPlayer') {
        return (
          ok: false,
          extendedMetadata: null,
          preferences: null,
          favoriteUris: const [],
          error: 'Not an OH Player backup file',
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
      return (
        ok: true,
        extendedMetadata: ext,
        preferences: prefs,
        favoriteUris: favs,
        error: null,
      );
    } catch (e) {
      return (
        ok: false,
        extendedMetadata: null,
        preferences: null,
        favoriteUris: const [],
        error: e.toString(),
      );
    }
  }
}
