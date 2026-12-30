import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../media/audio_lyrics_models.dart';
import '../media/video_models.dart';

export '../media/audio_lyrics_models.dart';

/// Result returned when saving lyrics to the local store (and optionally
/// exporting a sidecar `.lrc` file next to the audio track).
@immutable
class AudioLyricsSaveResult {
  const AudioLyricsSaveResult({
    required this.document,
    this.exportedSidecar = false,
    this.sidecarPath,
    this.exportError,
  });

  final AudioLyricsDocument document;
  final bool exportedSidecar;
  final String? sidecarPath;
  final String? exportError;
}

/// Immutable Riverpod state for resolved & user-edited audio lyrics.
@immutable
class AudioLyricsStoreState {
  const AudioLyricsStoreState({
    this.documentsByUri = const {},
    this.userRawByUri = const {},
    this.offsetOverridesByUri = const {},
    this.loadingUris = const {},
    this.isHydrated = false,
  });

  final Map<String, AudioLyricsDocument> documentsByUri;
  final Map<String, String> userRawByUri;
  final Map<String, int> offsetOverridesByUri;
  final Set<String> loadingUris;
  final bool isHydrated;

  AudioLyricsDocument? documentFor(String contentUri) =>
      documentsByUri[contentUri];

  bool isLoading(String contentUri) => loadingUris.contains(contentUri);

  bool hasUserLyrics(String contentUri) =>
      (userRawByUri[contentUri] ?? '').trim().isNotEmpty;

  int? offsetOverrideFor(String contentUri) => offsetOverridesByUri[contentUri];

  AudioLyricsStoreState copyWith({
    Map<String, AudioLyricsDocument>? documentsByUri,
    Map<String, String>? userRawByUri,
    Map<String, int>? offsetOverridesByUri,
    Set<String>? loadingUris,
    bool? isHydrated,
  }) {
    return AudioLyricsStoreState(
      documentsByUri: documentsByUri ?? this.documentsByUri,
      userRawByUri: userRawByUri ?? this.userRawByUri,
      offsetOverridesByUri: offsetOverridesByUri ?? this.offsetOverridesByUri,
      loadingUris: loadingUris ?? this.loadingUris,
      isHydrated: isHydrated ?? this.isHydrated,
    );
  }
}

/// Riverpod 3 notifier managing embedded/sidecar `.lrc` lyrics discovery,
/// user-saved lyrics persistence (`SharedPreferences`), timing offsets,
/// URI migration on rename/move, and backup export/import.
class AudioLyricsNotifier extends Notifier<AudioLyricsStoreState> {
  static const String storageKey = 'oh_audio_lyrics_v1';
  static const int minOffsetMs = -30000;
  static const int maxOffsetMs = 30000;

  late final Future<void> _hydrationFuture;
  Future<void> _persistQueue = Future<void>.value();
  int _loadTokenCounter = 0;
  final Map<String, int> _activeLoadTokens = <String, int>{};
  final Map<String, Timer> _pendingLoadTimers = <String, Timer>{};
  final Map<String, Completer<AudioLyricsReadResult?>> _pendingLoadCompleters =
      <String, Completer<AudioLyricsReadResult?>>{};

  @override
  AudioLyricsStoreState build() {
    ref.onDispose(_cancelAllPendingLoads);
    _hydrationFuture = _hydrate();
    return const AudioLyricsStoreState();
  }

  /// Cancels any active native read timeout timer for [contentUri] (e.g. when
  /// the hosting sheet unmounts before a slow storage read finishes) without
  /// caching a false empty document in [AudioLyricsStoreState.documentsByUri].
  void cancelPendingLoad(String? contentUri) {
    final uri = contentUri?.trim() ?? '';
    if (uri.isEmpty) return;
    _pendingLoadTimers.remove(uri)?.cancel();
    final completer = _pendingLoadCompleters.remove(uri);
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }
  }

  void _cancelAllPendingLoads() {
    for (final timer in _pendingLoadTimers.values) {
      timer.cancel();
    }
    _pendingLoadTimers.clear();
    for (final completer in _pendingLoadCompleters.values) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
    _pendingLoadCompleters.clear();
    _activeLoadTokens.clear();
  }

  Future<AudioLyricsReadResult?> _readNativeWithCancellableTimeout(
    OHPlatformBridge bridge,
    String uri,
    String filePath,
  ) {
    cancelPendingLoad(uri);
    final completer = Completer<AudioLyricsReadResult?>();
    _pendingLoadCompleters[uri] = completer;

    final timer = Timer(const Duration(seconds: 4), () {
      if (!identical(_pendingLoadCompleters[uri], completer)) return;
      _pendingLoadTimers.remove(uri);
      _pendingLoadCompleters.remove(uri);
      if (!completer.isCompleted) {
        completer.complete(const AudioLyricsReadResult());
      }
    });
    _pendingLoadTimers[uri] = timer;

    bridge
        .readAudioLyrics(uri, filePath: filePath)
        .then((res) {
          timer.cancel();
          if (identical(_pendingLoadTimers[uri], timer)) {
            _pendingLoadTimers.remove(uri);
          }
          if (identical(_pendingLoadCompleters[uri], completer)) {
            _pendingLoadCompleters.remove(uri);
          }
          if (!completer.isCompleted) {
            completer.complete(res);
          }
        })
        .catchError((Object _) {
          timer.cancel();
          if (identical(_pendingLoadTimers[uri], timer)) {
            _pendingLoadTimers.remove(uri);
          }
          if (identical(_pendingLoadCompleters[uri], completer)) {
            _pendingLoadCompleters.remove(uri);
          }
          if (!completer.isCompleted) {
            completer.complete(const AudioLyricsReadResult());
          }
        });

    return completer.future;
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = _parsePersistedPayload(raw);
        if (decoded != null && ref.mounted) {
          final docs = Map<String, AudioLyricsDocument>.of(state.documentsByUri);
          for (final entry in decoded.userRaw.entries) {
            var doc = LrcParser.parse(
              entry.value,
              source: AudioLyricsSource.userSaved,
            );
            final overrideOffset = decoded.offsets[entry.key];
            if (overrideOffset != null) {
              doc = doc.copyWith(offsetMs: overrideOffset);
            }
            docs[entry.key] = doc;
          }

          state = state.copyWith(
            documentsByUri: docs,
            userRawByUri: decoded.userRaw,
            offsetOverridesByUri: decoded.offsets,
            isHydrated: true,
          );
          return;
        }
      }
    } catch (_) {}

    if (ref.mounted) {
      state = state.copyWith(isHydrated: true);
    }
  }

  ({Map<String, String> userRaw, Map<String, int> offsets})?
      _parsePersistedPayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final userRaw = <String, String>{};
      final rawMap = decoded['userRaw'];
      if (rawMap is Map) {
        for (final entry in rawMap.entries) {
          final k = entry.key.toString().trim();
          final v = entry.value?.toString() ?? '';
          if (k.isNotEmpty && v.trim().isNotEmpty) {
            userRaw[k] = v;
          }
        }
      }

      final offsets = <String, int>{};
      final rawOffsets = decoded['offsets'];
      if (rawOffsets is Map) {
        for (final entry in rawOffsets.entries) {
          final k = entry.key.toString().trim();
          final v = (entry.value as num?)?.toInt();
          if (k.isNotEmpty && v != null) {
            offsets[k] = v.clamp(minOffsetMs, maxOffsetMs);
          }
        }
      }

      return (userRaw: userRaw, offsets: offsets);
    } catch (_) {
      return null;
    }
  }

  String _encodeSnapshot(AudioLyricsStoreState snapshot) {
    return jsonEncode({
      'v': 1,
      'userRaw': snapshot.userRawByUri,
      'offsets': snapshot.offsetOverridesByUri,
    });
  }

  Future<void> _persistSnapshot(AudioLyricsStoreState snapshot) {
    final payload = _encodeSnapshot(snapshot);
    _persistQueue = _persistQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(storageKey, payload);
      } catch (_) {}
    });
    return _persistQueue;
  }

  /// Resolves lyrics for [track] in priority order:
  /// 1. User-saved lyrics in app storage
  /// 2. Native sidecar `.lrc`/`.txt` or embedded tag via [OHPlatformBridge]
  Future<AudioLyricsDocument> loadLyricsForTrack(
    AudioItem track, {
    bool forceRefresh = false,
  }) async {
    await _hydrationFuture;
    if (!ref.mounted) return AudioLyricsDocument.empty;

    final uri = track.contentUri.trim();
    if (uri.isEmpty) return AudioLyricsDocument.empty;

    final userRaw = state.userRawByUri[uri];
    if (userRaw != null && userRaw.trim().isNotEmpty) {
      var doc = LrcParser.parse(
        userRaw,
        source: AudioLyricsSource.userSaved,
      );
      final overrideOffset = state.offsetOverridesByUri[uri];
      if (overrideOffset != null) {
        doc = doc.copyWith(offsetMs: overrideOffset);
      }
      final nextDocs = Map<String, AudioLyricsDocument>.of(state.documentsByUri)
        ..[uri] = doc;
      state = state.copyWith(documentsByUri: nextDocs);
      return doc;
    }

    if (!forceRefresh && state.documentsByUri.containsKey(uri)) {
      return state.documentsByUri[uri]!;
    }

    if (!forceRefresh && state.loadingUris.contains(uri)) {
      return state.documentsByUri[uri] ?? AudioLyricsDocument.empty;
    }

    final token = ++_loadTokenCounter;
    _activeLoadTokens[uri] = token;
    final loading = Set<String>.of(state.loadingUris)..add(uri);
    state = state.copyWith(loadingUris: loading);

    AudioLyricsDocument resolved = AudioLyricsDocument.empty;
    var cancelled = false;
    try {
      final bridge = ref.read(platformBridgeProvider);
      final res = await _readNativeWithCancellableTimeout(
        bridge,
        uri,
        track.filePath,
      );
      if (res == null) {
        cancelled = true;
      } else if (res.found && res.text.trim().isNotEmpty) {
        final parsedSource = AudioLyricsSource.fromKey(res.source);
        final effectiveSource = parsedSource == AudioLyricsSource.none
            ? AudioLyricsSource.embedded
            : parsedSource;
        final sidecar =
            res.sidecarPath.trim().isEmpty ? null : res.sidecarPath.trim();
        resolved = LrcParser.parse(
          res.text,
          source: effectiveSource,
          sidecarPath: sidecar,
        );
      }
    } catch (_) {
      resolved = AudioLyricsDocument.empty;
    } finally {
      if (ref.mounted && _activeLoadTokens[uri] == token) {
        _activeLoadTokens.remove(uri);
        final nextLoading = Set<String>.of(state.loadingUris)..remove(uri);
        if (cancelled) {
          state = state.copyWith(loadingUris: nextLoading);
        } else {
          final overrideOffset = state.offsetOverridesByUri[uri];
          if (overrideOffset != null && resolved.isNotEmpty) {
            resolved = resolved.copyWith(offsetMs: overrideOffset);
          }
          final nextDocs =
              Map<String, AudioLyricsDocument>.of(state.documentsByUri)
                ..[uri] = resolved;
          state = state.copyWith(
            documentsByUri: nextDocs,
            loadingUris: nextLoading,
          );
        }
      }
    }
    return resolved;
  }

  /// Saves edited `.lrc` or plain lyrics to persistent storage and optionally
  /// writes a sidecar `.lrc` file alongside [track] on Android.
  Future<AudioLyricsSaveResult> saveLyrics(
    AudioItem track,
    String rawText, {
    bool exportSidecar = false,
  }) async {
    await _hydrationFuture;
    if (!ref.mounted) {
      return const AudioLyricsSaveResult(document: AudioLyricsDocument.empty);
    }

    final uri = track.contentUri.trim();
    if (uri.isEmpty) {
      return const AudioLyricsSaveResult(document: AudioLyricsDocument.empty);
    }

    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      await clearUserLyrics(uri);
      return const AudioLyricsSaveResult(document: AudioLyricsDocument.empty);
    }

    var doc = LrcParser.parse(
      rawText,
      source: AudioLyricsSource.userSaved,
    );
    final normalizedRaw = doc.isSynced ? LrcParser.serialize(doc) : trimmed;

    final nextRaw = Map<String, String>.of(state.userRawByUri)
      ..[uri] = normalizedRaw;
    final nextOffsets = Map<String, int>.of(state.offsetOverridesByUri);
    if (doc.offsetMs == 0) {
      nextOffsets.remove(uri);
    } else {
      nextOffsets[uri] = doc.offsetMs.clamp(minOffsetMs, maxOffsetMs);
    }
    final nextDocs = Map<String, AudioLyricsDocument>.of(state.documentsByUri)
      ..[uri] = doc;

    final nextState = state.copyWith(
      documentsByUri: nextDocs,
      userRawByUri: nextRaw,
      offsetOverridesByUri: nextOffsets,
    );
    state = nextState;
    await _persistSnapshot(nextState);

    var exported = false;
    String? sidecarPath;
    String? exportError;

    if (exportSidecar && track.filePath.trim().isNotEmpty) {
      try {
        final bridge = ref.read(platformBridgeProvider);
        final res = await bridge.writeSidecarLyrics(
          filePath: track.filePath,
          content: normalizedRaw,
        );
        exported = res.success && res.writtenToFile;
        if (res.path.trim().isNotEmpty) {
          sidecarPath = res.path.trim();
        }
        exportError = res.error;
        if (exported && sidecarPath != null && ref.mounted) {
          doc = doc.copyWith(sidecarPath: sidecarPath);
          final updatedDocs =
              Map<String, AudioLyricsDocument>.of(state.documentsByUri)
                ..[uri] = doc;
          state = state.copyWith(documentsByUri: updatedDocs);
        }
      } catch (e) {
        exportError = e.toString();
      }
    }

    return AudioLyricsSaveResult(
      document: doc,
      exportedSidecar: exported,
      sidecarPath: sidecarPath,
      exportError: exportError,
    );
  }

  /// Updates the timing offset (in milliseconds) for [contentUri] and persists
  /// it cleanly across sessions.
  Future<void> setOffsetMs(String contentUri, int offsetMs) async {
    await _hydrationFuture;
    if (!ref.mounted || contentUri.trim().isEmpty) return;

    final uri = contentUri.trim();
    final clamped = offsetMs.clamp(minOffsetMs, maxOffsetMs);

    final nextOffsets = Map<String, int>.of(state.offsetOverridesByUri)
      ..[uri] = clamped;
    final nextDocs = Map<String, AudioLyricsDocument>.of(state.documentsByUri);
    final existing = nextDocs[uri];
    if (existing != null) {
      nextDocs[uri] = existing.copyWith(offsetMs: clamped);
    }

    final nextState = state.copyWith(
      documentsByUri: nextDocs,
      offsetOverridesByUri: nextOffsets,
    );
    state = nextState;
    await _persistSnapshot(nextState);
  }

  /// Removes any user-saved lyrics and timing offset override for [contentUri].
  Future<void> clearUserLyrics(String contentUri) async {
    await _hydrationFuture;
    if (!ref.mounted || contentUri.trim().isEmpty) return;

    final uri = contentUri.trim();
    final nextRaw = Map<String, String>.of(state.userRawByUri)..remove(uri);
    final nextOffsets = Map<String, int>.of(state.offsetOverridesByUri)
      ..remove(uri);
    final nextDocs = Map<String, AudioLyricsDocument>.of(state.documentsByUri)
      ..remove(uri);

    final nextState = state.copyWith(
      documentsByUri: nextDocs,
      userRawByUri: nextRaw,
      offsetOverridesByUri: nextOffsets,
    );
    state = nextState;
    await _persistSnapshot(nextState);
  }

  /// Migrates saved user lyrics, cached document, and offset override when a
  /// track is renamed or moved to a new URI.
  Future<void> migrateTrackUri(String oldUri, String newUri) async {
    await _hydrationFuture;
    if (!ref.mounted) return;
    final from = oldUri.trim();
    final to = newUri.trim();
    if (from.isEmpty || to.isEmpty || from == to) return;

    final hasRaw = state.userRawByUri.containsKey(from);
    final hasOffset = state.offsetOverridesByUri.containsKey(from);
    final hasDoc = state.documentsByUri.containsKey(from);
    if (!hasRaw && !hasOffset && !hasDoc) return;

    final nextRaw = Map<String, String>.of(state.userRawByUri);
    if (hasRaw) {
      final raw = nextRaw.remove(from)!;
      nextRaw.putIfAbsent(to, () => raw);
    }

    final nextOffsets = Map<String, int>.of(state.offsetOverridesByUri);
    if (hasOffset) {
      final offset = nextOffsets.remove(from)!;
      nextOffsets.putIfAbsent(to, () => offset);
    }

    final nextDocs = Map<String, AudioLyricsDocument>.of(state.documentsByUri);
    if (hasDoc) {
      final doc = nextDocs.remove(from)!;
      nextDocs.putIfAbsent(to, () => doc);
    }

    final nextState = state.copyWith(
      documentsByUri: nextDocs,
      userRawByUri: nextRaw,
      offsetOverridesByUri: nextOffsets,
    );
    state = nextState;
    await _persistSnapshot(nextState);
  }

  /// Exports user-saved lyrics and timing offsets as JSON for Offline Backup v2.
  String exportJson() => _encodeSnapshot(state);

  /// Restores user-saved lyrics and timing offsets from Offline Backup v2 JSON.
  Future<void> importJson(String rawJson) async {
    await _hydrationFuture;
    if (!ref.mounted || rawJson.trim().isEmpty) return;
    final parsed = _parsePersistedPayload(rawJson);
    if (parsed == null) return;

    final nextDocs = <String, AudioLyricsDocument>{};
    for (final entry in parsed.userRaw.entries) {
      var doc = LrcParser.parse(
        entry.value,
        source: AudioLyricsSource.userSaved,
      );
      final overrideOffset = parsed.offsets[entry.key];
      if (overrideOffset != null) {
        doc = doc.copyWith(offsetMs: overrideOffset);
      }
      nextDocs[entry.key] = doc;
    }

    final nextState = state.copyWith(
      documentsByUri: nextDocs,
      userRawByUri: parsed.userRaw,
      offsetOverridesByUri: parsed.offsets,
      isHydrated: true,
    );
    state = nextState;
    await _persistSnapshot(nextState);
  }
}

final audioLyricsProvider =
    NotifierProvider<AudioLyricsNotifier, AudioLyricsStoreState>(
  AudioLyricsNotifier.new,
);
