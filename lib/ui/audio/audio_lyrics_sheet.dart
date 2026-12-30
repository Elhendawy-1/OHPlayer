import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../data/store/audio_lyrics_store.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_top_toast.dart';
import 'audio_browse_tag_views.dart';
import 'audio_playback_notifier.dart';

enum _LyricsFontSize {
  small(18.0, 'S'),
  medium(22.0, 'M'),
  large(27.0, 'L');

  const _LyricsFontSize(this.fontSize, this.label);
  final double fontSize;
  final String label;
}

enum _LyricsEditorSubMode { raw, tapToSync }

class _SyncDraftLine {
  _SyncDraftLine({
    required this.text,
    this.timestampMs,
  });

  final String text;
  int? timestampMs;
}

/// Interactive OLED bottom sheet for synced `.lrc` & plain lyrics viewing,
/// timing offset adjustment, Line-Based A-B Repeat, raw editing, and live
/// Tap-to-Sync (`Stamp Now`) authoring.
class AudioLyricsSheet extends ConsumerStatefulWidget {
  const AudioLyricsSheet({
    super.key,
    required this.track,
    required this.getPositionMs,
    required this.onSeekMs,
    required this.onSetAbRepeatRange,
    required this.onClearAbRepeat,
    this.activeAbStartMs,
    this.activeAbEndMs,
    this.followActiveTrack = false,
  });

  final AudioItem track;
  final int Function() getPositionMs;
  final ValueChanged<int> onSeekMs;
  final void Function(int startMs, int endMs) onSetAbRepeatRange;
  final VoidCallback onClearAbRepeat;
  final int? activeAbStartMs;
  final int? activeAbEndMs;
  final bool followActiveTrack;

  static Future<void> show(
    BuildContext context, {
    required AudioItem track,
    required int Function() getPositionMs,
    required ValueChanged<int> onSeekMs,
    required void Function(int startMs, int endMs) onSetAbRepeatRange,
    required VoidCallback onClearAbRepeat,
    int? activeAbStartMs,
    int? activeAbEndMs,
    bool followActiveTrack = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioLyricsSheet(
        track: track,
        getPositionMs: getPositionMs,
        onSeekMs: onSeekMs,
        onSetAbRepeatRange: onSetAbRepeatRange,
        onClearAbRepeat: onClearAbRepeat,
        activeAbStartMs: activeAbStartMs,
        activeAbEndMs: activeAbEndMs,
        followActiveTrack: followActiveTrack,
      ),
    );
  }

  @override
  ConsumerState<AudioLyricsSheet> createState() => _AudioLyricsSheetState();
}

class _AudioLyricsSheetState extends ConsumerState<AudioLyricsSheet> {
  static final RegExp _leadingTimestampRegex =
      RegExp(r'\[(\d{1,3}):([0-5]?\d)(?:[.:](\d{1,3}))?\]');
  static final RegExp _lrcHeaderRegex = RegExp(r'^\[[a-zA-Z]{2,10}\s*:.*\]$');
  static final RegExp _rtlCharRegex = RegExp(r'[\u0590-\u08FF]');

  final ScrollController _listScrollCtrl = ScrollController();
  final TextEditingController _rawEditorCtrl = TextEditingController();
  final GlobalKey _activeLineKey = GlobalKey();
  late final ValueNotifier<int> _livePosNotifier;
  ValueNotifier<int>? _boundPlaybackPosNotifier;

  Timer? _positionPollTimer;
  Timer? _manualScrollCooldownTimer;
  AudioLyricsNotifier? _lyricsNotifier;

  int _lastActiveLineIdx = -1;
  int _lastActiveWordIdx = -1;
  int _lastAutoScrolledIndex = -1;
  int _autoScrollRetryCount = 0;
  bool _pauseAutoScroll = false;

  int? _optimisticSeekPosMs;
  int? _preSeekPosMs;
  DateTime? _optimisticSeekUntil;

  String? _cachedPlainText;
  int _cachedPlainDurMs = -1;
  List<String> _cachedPlainLines = const [];
  List<int> _cachedPlainEstTs = const [];

  ({List<String> lines, List<int> estTs}) _plainTimelineFor(
    AudioLyricsDocument doc,
    int effectiveDurationMs,
  ) {
    if (doc.isSynced || doc.isEmpty) {
      return const (lines: <String>[], estTs: <int>[]);
    }
    if (_cachedPlainText != doc.plainText ||
        _cachedPlainDurMs != effectiveDurationMs) {
      _cachedPlainText = doc.plainText;
      _cachedPlainDurMs = effectiveDurationMs;
      _cachedPlainLines = doc.editableTextLines;
      _cachedPlainEstTs = LrcParser.estimatePlainLineTimestamps(
        _cachedPlainLines,
        effectiveDurationMs,
      );
    }
    return (lines: _cachedPlainLines, estTs: _cachedPlainEstTs);
  }

  void _recordOptimisticSeek(int seekMs) {
    _preSeekPosMs = _readEffectivePositionMs();
    _optimisticSeekPosMs = seekMs;
    _optimisticSeekUntil = DateTime.now().add(const Duration(milliseconds: 300));
  }

  _LyricsFontSize _fontSize = _LyricsFontSize.medium;
  bool _isEditMode = false;
  _LyricsEditorSubMode _editorSubMode = _LyricsEditorSubMode.raw;
  bool _exportSidecar = false;
  bool _isSaving = false;

  // Tap-to-Sync authoring state
  List<String> _preservedLrcHeaders = <String>[];
  List<_SyncDraftLine> _syncDraftLines = <_SyncDraftLine>[];
  int _stampCursor = 0;

  // Line-Based A-B Repeat state
  bool _isPickingAb = false;
  int? _abStartLineIndex;
  int? _abEndLineIndex;
  int? _activeAbStartMs;
  int? _activeAbEndMs;

  late AudioItem _currentTrack;

  @override
  void initState() {
    super.initState();
    AudioItem? initialActive;
    if (widget.followActiveTrack) {
      try {
        initialActive = ref.read(audioPlaybackProvider).activeTrack;
      } catch (_) {}
    }
    _currentTrack = initialActive ?? widget.track;
    _livePosNotifier = ValueNotifier<int>(widget.getPositionMs());
    _activeAbStartMs = widget.activeAbStartMs;
    _activeAbEndMs = widget.activeAbEndMs;
    _exportSidecar = _currentTrack.filePath.trim().isNotEmpty;

    Future.microtask(() {
      if (!mounted) return;
      final lyricsNotifier = ref.read(audioLyricsProvider.notifier);
      _lyricsNotifier = lyricsNotifier;
      lyricsNotifier.loadLyricsForTrack(_currentTrack);
      _bindLivePositionNotifier();
    });

    // Fallback poll for external/test getPositionMs callbacks when the track is
    // not currently driven by audioPlaybackProvider.notifier.positionNotifier.
    // Only triggers a sheet rebuild when the highlighted line or word index
    // actually changes; Tap-to-Sync clock reads _livePosNotifier directly.
    _positionPollTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      if (!mounted) return;
      final nextPos = _readEffectivePositionMs();
      _onPositionUpdated(nextPos);
    });
  }

  void _switchToTrack(AudioItem nextTrack) {
    if (_currentTrack.contentUri == nextTrack.contentUri) {
      if (_currentTrack != nextTrack) {
        setState(() => _currentTrack = nextTrack);
      }
      return;
    }
    _manualScrollCooldownTimer?.cancel();
    _lyricsNotifier?.cancelPendingLoad(_currentTrack.contentUri);
    _currentTrack = nextTrack;
    _lastActiveLineIdx = -1;
    _lastActiveWordIdx = -1;
    _lastAutoScrolledIndex = -1;
    _autoScrollRetryCount = 0;
    _pauseAutoScroll = false;
    _optimisticSeekPosMs = null;
    _preSeekPosMs = null;
    _optimisticSeekUntil = null;
    _cachedPlainText = null;
    _cachedPlainDurMs = -1;
    _isPickingAb = false;
    _abStartLineIndex = null;
    _abEndLineIndex = null;
    _activeAbStartMs = null;
    _activeAbEndMs = null;
    _exportSidecar = nextTrack.filePath.trim().isNotEmpty;
    _livePosNotifier.value = _readEffectivePositionMs();
    if (_listScrollCtrl.hasClients) {
      _listScrollCtrl.jumpTo(0.0);
    }
    setState(() {});
    final lyricsNotifier = ref.read(audioLyricsProvider.notifier);
    _lyricsNotifier = lyricsNotifier;
    unawaited(lyricsNotifier.loadLyricsForTrack(nextTrack));
  }

  void _bindLivePositionNotifier() {
    if (!mounted) return;
    try {
      final posNotifier = ref.read(audioPlaybackProvider.notifier).positionNotifier;
      if (!identical(_boundPlaybackPosNotifier, posNotifier)) {
        _boundPlaybackPosNotifier?.removeListener(_onPlaybackPositionTick);
        _boundPlaybackPosNotifier = posNotifier;
        posNotifier.addListener(_onPlaybackPositionTick);
      }
    } catch (_) {}
  }

  void _onPlaybackPositionTick() {
    if (!mounted) return;
    _onPositionUpdated(_readEffectivePositionMs());
  }

  int _readEffectivePositionMs() {
    try {
      final active = ref.read(audioPlaybackProvider).activeTrack;
      if (active?.contentUri == _currentTrack.contentUri) {
        final liveMs = _boundPlaybackPosNotifier?.value ??
            ref.read(audioPlaybackProvider).positionMs;
        if (liveMs >= 0) return liveMs;
      }
    } catch (_) {}
    return widget.getPositionMs();
  }

  void _onPositionUpdated(int nextPos) {
    if (_livePosNotifier.value != nextPos) {
      _livePosNotifier.value = nextPos;
    }
    if (_isEditMode) return;
    final doc = ref
            .read(audioLyricsProvider)
            .documentFor(_currentTrack.contentUri) ??
        AudioLyricsDocument.empty;
    if (doc.isEmpty) return;

    if (doc.isSynced) {
      final nextIdx = LrcParser.activeLineIndex(doc, nextPos);
      final nextWordIdx = (nextIdx >= 0 &&
              nextIdx < doc.lines.length &&
              doc.lines[nextIdx].hasWordTimings)
          ? LrcParser.activeWordIndex(
              doc.lines[nextIdx],
              nextPos,
              offsetMs: doc.offsetMs,
            )
          : -1;
      if (nextIdx != _lastActiveLineIdx || nextWordIdx != _lastActiveWordIdx) {
        _lastActiveLineIdx = nextIdx;
        _lastActiveWordIdx = nextWordIdx;
        setState(() {});
      }
      return;
    }

    int? liveDurMs;
    try {
      final playback = ref.read(audioPlaybackProvider);
      if (playback.activeTrack?.contentUri == _currentTrack.contentUri) {
        liveDurMs = playback.durationMs;
      }
    } catch (_) {}
    final effectiveDurMs = _resolveTrackDurationMs(liveDurMs);
    final plain = _plainTimelineFor(doc, effectiveDurMs);
    if (plain.estTs.isEmpty) return;
    final nextIdx = LrcParser.activePlainLineIndex(plain.estTs, nextPos);
    if (nextIdx != _lastActiveLineIdx) {
      _lastActiveLineIdx = nextIdx;
      _lastActiveWordIdx = -1;
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant AudioLyricsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.followActiveTrack &&
        oldWidget.track.contentUri != widget.track.contentUri) {
      _switchToTrack(widget.track);
    }
  }

  @override
  void dispose() {
    _lyricsNotifier?.cancelPendingLoad(_currentTrack.contentUri);
    _lyricsNotifier = null;
    _boundPlaybackPosNotifier?.removeListener(_onPlaybackPositionTick);
    _boundPlaybackPosNotifier = null;
    _positionPollTimer?.cancel();
    _manualScrollCooldownTimer?.cancel();
    _livePosNotifier.dispose();
    _listScrollCtrl.dispose();
    _rawEditorCtrl.dispose();
    super.dispose();
  }

  int _resolveCurrentPositionMs() {
    final live = _readEffectivePositionMs();
    final opt = _optimisticSeekPosMs;
    final until = _optimisticSeekUntil;
    if (opt != null && until != null) {
      if (DateTime.now().isBefore(until) && live == _preSeekPosMs) {
        return opt;
      }
      _optimisticSeekPosMs = null;
      _preSeekPosMs = null;
      _optimisticSeekUntil = null;
    }
    return live;
  }

  int _resolveTrackDurationMs(int? liveDurationMs) {
    if (liveDurationMs != null && liveDurationMs > 0) return liveDurationMs;
    return _currentTrack.durationMs;
  }

  void _enterEditMode(AudioLyricsDocument doc) {
    final serialized = doc.isEmpty ? '' : LrcParser.serialize(doc);
    _rawEditorCtrl.text = serialized;
    _rebuildSyncDraftFromRaw(serialized);
    setState(() {
      _isEditMode = true;
      _editorSubMode = _LyricsEditorSubMode.raw;
      _isPickingAb = false;
    });
  }

  void _exitEditMode() {
    setState(() => _isEditMode = false);
    if (widget.followActiveTrack) {
      try {
        final latest = ref.read(audioPlaybackProvider).activeTrack;
        if (latest != null && latest.contentUri != _currentTrack.contentUri) {
          _switchToTrack(latest);
        }
      } catch (_) {}
    }
  }

  void _rebuildSyncDraftFromRaw(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final headers = <String>[];
    final draft = <_SyncDraftLine>[];
    for (final line in normalized.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final firstMatch = _leadingTimestampRegex.firstMatch(trimmed);
      if (firstMatch != null) {
        final parsed = LrcParser.parse(trimmed);
        final ts = parsed.lines.isNotEmpty ? parsed.lines.first.timestampMs : null;
        final text = parsed.lines.isNotEmpty
            ? parsed.lines.first.text
            : trimmed.replaceAll(_leadingTimestampRegex, '').trim();
        if (text.isNotEmpty) {
          draft.add(_SyncDraftLine(text: text, timestampMs: ts));
        }
      } else if (_lrcHeaderRegex.hasMatch(trimmed)) {
        // Preserve LRC metadata headers ([ti:], [ar:], [al:], [offset:], etc.)
        // so switching into Tap-to-Sync never deletes them.
        headers.add(trimmed);
      } else {
        draft.add(_SyncDraftLine(text: trimmed));
      }
    }
    _preservedLrcHeaders = headers;
    _syncDraftLines = draft;
    _stampCursor = 0;
  }

  void _syncRawFromDraft() {
    final buffer = StringBuffer();
    for (var i = 0; i < _preservedLrcHeaders.length; i++) {
      buffer.write(_preservedLrcHeaders[i]);
      if (i < _preservedLrcHeaders.length - 1 || _syncDraftLines.isNotEmpty) {
        buffer.writeln();
      }
    }
    for (var i = 0; i < _syncDraftLines.length; i++) {
      final item = _syncDraftLines[i];
      if (item.timestampMs != null) {
        buffer.write(LrcParser.formatTimestamp(item.timestampMs!));
      }
      buffer.write(item.text);
      if (i < _syncDraftLines.length - 1) {
        buffer.writeln();
      }
    }
    _rawEditorCtrl.text = buffer.toString();
  }

  void _stampCurrentLine(int positionMs) {
    if (_syncDraftLines.isEmpty) return;
    final idx = _stampCursor.clamp(0, _syncDraftLines.length - 1);
    final safePos = positionMs < 0 ? 0 : positionMs;
    setState(() {
      _syncDraftLines[idx].timestampMs = safePos;
      _syncRawFromDraft();
      if (idx < _syncDraftLines.length - 1) {
        _stampCursor = idx + 1;
      }
    });
  }

  Future<void> _saveEditedLyrics() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isSaving = true);
    try {
      final result = await ref.read(audioLyricsProvider.notifier).saveLyrics(
            _currentTrack,
            _rawEditorCtrl.text,
            exportSidecar: _exportSidecar,
          );
      if (!mounted) return;
      final editedTrackPath = _currentTrack.filePath.trim();
      setState(() {
        _isSaving = false;
        _isEditMode = false;
        _lastAutoScrolledIndex = -1;
      });
      if (widget.followActiveTrack) {
        try {
          final latest = ref.read(audioPlaybackProvider).activeTrack;
          if (latest != null &&
              latest.contentUri != _currentTrack.contentUri) {
            _switchToTrack(latest);
          }
        } catch (_) {}
      }
      final attemptedSidecar = _exportSidecar && editedTrackPath.isNotEmpty;
      final sidecarFailed = attemptedSidecar && !result.exportedSidecar;
      final notice = sidecarFailed
          ? l10n.lyricsSidecarExportFailed
          : (result.exportedSidecar && result.sidecarPath != null
              ? '${l10n.audioLyricsSavedNotice} (.lrc)'
              : l10n.audioLyricsSavedNotice);
      showOhTopToast(
        context,
        notice,
        icon: sidecarFailed
            ? Icons.warning_amber_rounded
            : Icons.check_circle_rounded,
      );
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _toggleAbSelectionMode() {
    setState(() {
      if (_isPickingAb) {
        _isPickingAb = false;
        if (_activeAbStartMs == null) {
          _abStartLineIndex = null;
          _abEndLineIndex = null;
        }
      } else {
        _isPickingAb = true;
        _abStartLineIndex = null;
        _abEndLineIndex = null;
      }
    });
  }

  void _clearAbRepeat() {
    setState(() {
      _isPickingAb = false;
      _abStartLineIndex = null;
      _abEndLineIndex = null;
      _activeAbStartMs = null;
      _activeAbEndMs = null;
    });
    widget.onClearAbRepeat();
  }

  void _handleLineTap(
    AudioLyricsDocument doc,
    int index,
    int effectiveDurationMs,
  ) {
    if (!doc.isSynced || index < 0 || index >= doc.lines.length) return;

    if (_isPickingAb) {
      if (_abStartLineIndex == null) {
        setState(() {
          _abStartLineIndex = index;
          _abEndLineIndex = null;
        });
        return;
      }

      final startIdx = _abStartLineIndex!;
      final range = LrcParser.computeLineRangeMs(
        doc,
        startIdx,
        index,
        trackDurationMs: effectiveDurationMs,
      );
      if (range != null) {
        final lo = math.min(startIdx, index);
        final hi = math.max(startIdx, index);
        setState(() {
          _abStartLineIndex = lo;
          _abEndLineIndex = hi;
          _activeAbStartMs = range.startMs;
          _activeAbEndMs = range.endMs;
          _isPickingAb = false;
        });
        widget.onSetAbRepeatRange(range.startMs, range.endMs);
      }
      return;
    }

    final line = doc.lines[index];
    final maxSeek = effectiveDurationMs > 0
        ? effectiveDurationMs
        : math.max(line.timestampMs, 0);
    final seekMs = (line.timestampMs - doc.offsetMs).clamp(0, maxSeek);
    HapticFeedback.selectionClick();
    _manualScrollCooldownTimer?.cancel();
    _recordOptimisticSeek(seekMs);
    _livePosNotifier.value = seekMs;
    widget.onSeekMs(seekMs);
    setState(() {
      _pauseAutoScroll = false;
      _lastActiveLineIdx = index;
      _lastAutoScrolledIndex = -1;
      _autoScrollRetryCount = 0;
    });
    _scheduleAutoScroll(index, force: true);
  }

  void _handleWordTap(
    AudioLyricsDocument doc,
    int lineIndex,
    int wordIndex,
    int effectiveDurationMs,
  ) {
    if (_isPickingAb) {
      _handleLineTap(doc, lineIndex, effectiveDurationMs);
      return;
    }
    if (!doc.isSynced ||
        lineIndex < 0 ||
        lineIndex >= doc.lines.length ||
        wordIndex < 0 ||
        wordIndex >= doc.lines[lineIndex].words.length) {
      return;
    }
    final word = doc.lines[lineIndex].words[wordIndex];
    final maxSeek = effectiveDurationMs > 0
        ? effectiveDurationMs
        : math.max(word.timestampMs, 0);
    final seekMs = (word.timestampMs - doc.offsetMs).clamp(0, maxSeek);
    HapticFeedback.selectionClick();
    _manualScrollCooldownTimer?.cancel();
    _recordOptimisticSeek(seekMs);
    _livePosNotifier.value = seekMs;
    widget.onSeekMs(seekMs);
    setState(() {
      _pauseAutoScroll = false;
      _lastActiveLineIdx = lineIndex;
      _lastActiveWordIdx = wordIndex;
      _lastAutoScrolledIndex = -1;
      _autoScrollRetryCount = 0;
    });
    _scheduleAutoScroll(lineIndex, force: true);
  }

  void _handleDockSeekMs(int targetMs) {
    _manualScrollCooldownTimer?.cancel();
    _recordOptimisticSeek(targetMs);
    _livePosNotifier.value = targetMs;
    final doc = ref
            .read(audioLyricsProvider)
            .documentFor(_currentTrack.contentUri) ??
        AudioLyricsDocument.empty;
    int nextIdx = _lastActiveLineIdx;
    int nextWordIdx = -1;
    if (doc.isSynced) {
      nextIdx = LrcParser.activeLineIndex(doc, targetMs);
      if (nextIdx >= 0 &&
          nextIdx < doc.lines.length &&
          doc.lines[nextIdx].hasWordTimings) {
        nextWordIdx = LrcParser.activeWordIndex(
          doc.lines[nextIdx],
          targetMs,
          offsetMs: doc.offsetMs,
        );
      }
    } else if (doc.isNotEmpty) {
      int? liveDurMs;
      try {
        final playback = ref.read(audioPlaybackProvider);
        if (playback.activeTrack?.contentUri == _currentTrack.contentUri) {
          liveDurMs = playback.durationMs;
        }
      } catch (_) {}
      final plain = _plainTimelineFor(doc, _resolveTrackDurationMs(liveDurMs));
      nextIdx = LrcParser.activePlainLineIndex(plain.estTs, targetMs);
    }
    widget.onSeekMs(targetMs);
    setState(() {
      _pauseAutoScroll = false;
      _lastActiveLineIdx = nextIdx;
      _lastActiveWordIdx = nextWordIdx;
      _lastAutoScrolledIndex = -1;
      _autoScrollRetryCount = 0;
    });
    if (nextIdx >= 0) {
      _scheduleAutoScroll(nextIdx, force: true);
    }
  }

  void _handlePlainLineTap(
    List<String> lines,
    List<int> estTimestampsMs,
    int index,
    int effectiveDurationMs,
  ) {
    if (index < 0 || index >= estTimestampsMs.length) return;
    final seekMs = effectiveDurationMs > 0
        ? estTimestampsMs[index].clamp(0, effectiveDurationMs)
        : estTimestampsMs[index];
    HapticFeedback.selectionClick();
    _manualScrollCooldownTimer?.cancel();
    _recordOptimisticSeek(seekMs);
    _livePosNotifier.value = seekMs;
    widget.onSeekMs(seekMs);
    setState(() {
      _pauseAutoScroll = false;
      _lastActiveLineIdx = index;
      _lastActiveWordIdx = -1;
      _lastAutoScrolledIndex = -1;
      _autoScrollRetryCount = 0;
    });
    _scheduleAutoScroll(index, force: true);
  }

  void _pauseAutoScrollTemporarily() {
    if (!_pauseAutoScroll) {
      setState(() => _pauseAutoScroll = true);
    }
    _manualScrollCooldownTimer?.cancel();
    _manualScrollCooldownTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      setState(() {
        _pauseAutoScroll = false;
        _lastAutoScrolledIndex = -1;
      });
      if (_lastActiveLineIdx >= 0) {
        _scheduleAutoScroll(_lastActiveLineIdx, force: true);
      }
    });
  }

  void _resyncNow() {
    HapticFeedback.selectionClick();
    _manualScrollCooldownTimer?.cancel();
    setState(() {
      _pauseAutoScroll = false;
      _lastAutoScrolledIndex = -1;
    });
    if (_lastActiveLineIdx >= 0) {
      _scheduleAutoScroll(_lastActiveLineIdx, force: true);
    } else if (_listScrollCtrl.hasClients) {
      _listScrollCtrl.animateTo(
        0.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scheduleAutoScroll(int activeIndex, {bool force = false}) {
    if (_pauseAutoScroll || _isPickingAb || activeIndex < 0) return;
    if (!force && activeIndex == _lastAutoScrolledIndex) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pauseAutoScroll || _isPickingAb) return;
      final disableAnim = MediaQuery.disableAnimationsOf(context);
      final activeCtx = _activeLineKey.currentContext;
      if (activeCtx != null) {
        _lastAutoScrolledIndex = activeIndex;
        _autoScrollRetryCount = 0;
        Scrollable.ensureVisible(
          activeCtx,
          alignment: 0.34,
          duration:
              disableAnim ? Duration.zero : const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      if (_listScrollCtrl.hasClients &&
          _listScrollCtrl.position.maxScrollExtent > 0) {
        _lastAutoScrolledIndex = activeIndex;
        _autoScrollRetryCount = 0;
        final maxExtent = _listScrollCtrl.position.maxScrollExtent;
        final viewport = _listScrollCtrl.position.viewportDimension;
        final estimatedRowExtent = _fontSize.fontSize * 1.6 + 26.0;
        final target = (activeIndex * estimatedRowExtent - viewport * 0.34)
            .clamp(0.0, maxExtent);
        if (disableAnim) {
          _listScrollCtrl.jumpTo(target);
        } else {
          _listScrollCtrl.animateTo(
            target,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
          );
        }
        return;
      }
      if (_autoScrollRetryCount < 3) {
        _autoScrollRetryCount++;
        _scheduleAutoScroll(activeIndex, force: true);
      }
    });
  }

  String _formatOffsetLabel(int offsetMs) {
    if (offsetMs == 0) return '0ms';
    final sign = offsetMs > 0 ? '+' : '';
    return '$sign${offsetMs}ms';
  }

  ({int startLine, int endLine})? _resolvedAbLineBounds(
    AudioLyricsDocument doc,
  ) {
    if (!doc.isSynced || doc.lines.isEmpty) return null;
    if (_abStartLineIndex != null && _abEndLineIndex != null) {
      final maxIdx = doc.lines.length - 1;
      final lo = math.min(_abStartLineIndex!, _abEndLineIndex!).clamp(0, maxIdx);
      final hi = math.max(_abStartLineIndex!, _abEndLineIndex!).clamp(0, maxIdx);
      return (startLine: lo, endLine: hi);
    }
    final startMs = _activeAbStartMs;
    final endMs = _activeAbEndMs;
    if (startMs == null || endMs == null || endMs <= startMs) return null;

    int? first;
    int? last;
    for (var i = 0; i < doc.lines.length; i++) {
      final playMs = math.max(0, doc.lines[i].timestampMs - doc.offsetMs);
      if (playMs >= startMs && playMs < endMs) {
        first ??= i;
        last = i;
      }
    }
    if (first != null && last != null) {
      return (startLine: first, endLine: last);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);

    if (widget.followActiveTrack) {
      ref.listen<AudioItem?>(
        audioPlaybackProvider.select((s) => s.activeTrack),
        (_, next) {
          if (next != null &&
              !_isEditMode &&
              next.contentUri != _currentTrack.contentUri) {
            _switchToTrack(next);
          }
        },
      );
    }

    final lyricsState = ref.watch(audioLyricsProvider);
    final doc = lyricsState.documentFor(_currentTrack.contentUri) ??
        AudioLyricsDocument.empty;
    final isLoading = lyricsState.isLoading(_currentTrack.contentUri);

    // Select only coarse fields (never positionMs!) so playback ticks never
    // rebuild the entire lyrics sheet every second; live line highlight & sync
    // clock subscribe to _livePosNotifier directly.
    final playbackTuple = ref.watch(
      audioPlaybackProvider.select(
        (s) => s.activeTrack?.contentUri == _currentTrack.contentUri
            ? (durMs: s.durationMs, isPlaying: s.isPlaying)
            : null,
      ),
    );
    final currentPosMs = _resolveCurrentPositionMs();
    final effectiveDurationMs = _resolveTrackDurationMs(playbackTuple?.durMs);
    final isPlaying = playbackTuple?.isPlaying ?? false;

    final plainTimeline = _plainTimelineFor(doc, effectiveDurationMs);
    final activeLineIdx = doc.isSynced
        ? LrcParser.activeLineIndex(doc, currentPosMs)
        : (plainTimeline.estTs.isNotEmpty
            ? LrcParser.activePlainLineIndex(plainTimeline.estTs, currentPosMs)
            : -1);
    _lastActiveLineIdx = activeLineIdx;
    _lastActiveWordIdx = (doc.isSynced &&
            activeLineIdx >= 0 &&
            activeLineIdx < doc.lines.length &&
            doc.lines[activeLineIdx].hasWordTimings)
        ? LrcParser.activeWordIndex(
            doc.lines[activeLineIdx],
            currentPosMs,
            offsetMs: doc.offsetMs,
          )
        : -1;
    if (!_isEditMode && activeLineIdx >= 0) {
      _scheduleAutoScroll(activeLineIdx);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topBgColor = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.22 : 0.13),
      oh.surfaceCard,
    );
    final midBgColor = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.10 : 0.05),
      oh.background,
    );
    final bottomBgColor = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.04 : 0.02),
      oh.background,
    );
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight = math.max(0.0, screenHeight - bottomInset);
    final useFullScreen = availableHeight >= 340;
    final compactDock = availableHeight < 540;
    final subtitleParts = [
      _currentTrack.title,
      if (_currentTrack.artist.trim().isNotEmpty) _currentTrack.artist.trim(),
    ].join(' • ');

    final bodyContent = _isEditMode
        ? _buildEditorBody(
            context: context,
            l10n: l10n,
            oh: oh,
            accent: accent,
            onAccent: onAccent,
            currentPosMs: currentPosMs,
            isPlaying: isPlaying,
          )
        : _buildViewerBody(
            context: context,
            l10n: l10n,
            oh: oh,
            accent: accent,
            onAccent: onAccent,
            doc: doc,
            isLoading: isLoading,
            activeLineIdx: activeLineIdx,
            effectiveDurationMs: effectiveDurationMs,
            currentPosMs: currentPosMs,
            topFadeColor: topBgColor,
            bottomFadeColor: bottomBgColor,
          );

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const ValueKey('spotify_lyrics_sheet_root'),
        height: useFullScreen ? screenHeight * 0.96 : null,
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.96,
        ),
        decoration: BoxDecoration(
          color: _isEditMode ? oh.surfaceCard : midBgColor,
          gradient: _isEditMode
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [topBgColor, midBgColor, bottomBgColor],
                  stops: const [0.0, 0.45, 1.0],
                ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: oh.borderHairline)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: useFullScreen ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle + clean Spotify-style top bar with album thumbnail
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: oh.textPrimary.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                child: Row(
                  children: [
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: oh.textPrimary,
                        size: 26,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: AudioCachedArtwork(
                        track: _currentTrack,
                        size: 36,
                        borderRadius: 9,
                        accentColor: accent,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.audioLyricsTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            subtitleParts,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (doc.isNotEmpty && !_isEditMode)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 108),
                        child: Container(
                          margin: const EdgeInsetsDirectional.only(end: 2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: doc.isSynced
                                ? accent.withValues(alpha: 0.18)
                                : oh.surfaceElevated,
                            borderRadius: BorderRadius.circular(OHRadii.pill),
                            border: Border.all(
                              color: doc.isSynced
                                  ? accent.withValues(alpha: 0.35)
                                  : oh.borderHairline,
                            ),
                          ),
                          child: Text(
                            doc.isSynced
                                ? l10n.audioLyricsSyncedBadge
                                : l10n.audioLyricsPlainBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: doc.isSynced ? accent : oh.textSecondary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    IconButton(
                      key: const ValueKey('lyrics_toggle_edit_btn'),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      onPressed: () {
                        if (_isEditMode) {
                          _exitEditMode();
                        } else {
                          _enterEditMode(doc);
                        }
                      },
                      icon: Icon(
                        _isEditMode
                            ? Icons.visibility_rounded
                            : Icons.edit_note_rounded,
                        color: _isEditMode ? accent : oh.textSecondary,
                      ),
                      tooltip: _isEditMode
                          ? l10n.audioLyricsTitle
                          : l10n.audioLyricsEditAction,
                    ),
                  ],
                ),
              ),
              if (useFullScreen)
                Expanded(child: bodyContent)
              else
                Flexible(child: bodyContent),
              if (!_isEditMode &&
                  !_isPickingAb &&
                  (doc.isNotEmpty || widget.followActiveTrack) &&
                  availableHeight >= 340)
                RepaintBoundary(
                  child: _LyricsBottomTransportDock(
                    track: _currentTrack,
                    positionNotifier: _livePosNotifier,
                    effectiveDurationMs: effectiveDurationMs,
                    accent: accent,
                    oh: oh,
                    isDark: isDark,
                    compact: compactDock,
                    onSeekMs: _handleDockSeekMs,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewerBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
    required Color onAccent,
    required AudioLyricsDocument doc,
    required bool isLoading,
    required int activeLineIdx,
    required int effectiveDurationMs,
    required int currentPosMs,
    required Color topFadeColor,
    required Color bottomFadeColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isLoading && doc.isEmpty) {
      return SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator(color: accent)),
      );
    }

    if (doc.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          decoration: BoxDecoration(
            color: oh.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: oh.borderHairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lyrics_rounded, color: accent, size: 30),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.audioLyricsEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: oh.textSecondary,
                  fontSize: 14.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('lyrics_empty_edit_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _enterEditMode(doc),
                  icon: const Icon(Icons.edit_note_rounded, size: 20),
                  label: Text(
                    l10n.audioLyricsEditAction,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final abBounds = _resolvedAbLineBounds(doc);
    final hasActiveAb =
        _activeAbStartMs != null && _activeAbEndMs != null && _activeAbEndMs! > _activeAbStartMs!;
    final plain = _plainTimelineFor(doc, effectiveDurationMs);
    final plainLines = plain.lines;
    final plainEstTimestamps = plain.estTs;
    final effectiveActiveIdx = activeLineIdx;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Single-Row Compact Micro-Pill Toolbar (Font Size + Offset + Line A-B)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              // S / M / L Font Size Control
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: oh.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: oh.borderHairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final size in _LyricsFontSize.values)
                      Semantics(
                        button: true,
                        selected: _fontSize == size,
                        label: '${l10n.audioLyricsTitle} ${size.label}',
                        child: InkWell(
                          key:
                              ValueKey('lyrics_font_${size.label.toLowerCase()}'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setState(() => _fontSize = size),
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            decoration: BoxDecoration(
                              color: _fontSize == size
                                  ? accent.withValues(alpha: 0.22)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              size.label,
                              style: TextStyle(
                                color: _fontSize == size
                                    ? accent
                                    : oh.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (doc.isSynced)
                // Timing Offset Control (-500ms / 0ms / +500ms)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(
                      color: oh.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: oh.borderHairline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _OffsetNudgeButton(
                          key: const ValueKey('lyrics_offset_minus'),
                          label: Formatters.ltrIsolate('-500ms'),
                          onTap: () => ref
                              .read(audioLyricsProvider.notifier)
                              .setOffsetMs(
                                _currentTrack.contentUri,
                                doc.offsetMs - 500,
                              ),
                        ),
                        InkWell(
                          key: const ValueKey('lyrics_offset_value'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: doc.offsetMs == 0
                              ? null
                              : () => ref
                                  .read(audioLyricsProvider.notifier)
                                  .setOffsetMs(_currentTrack.contentUri, 0),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 40),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Text(
                              l10n.audioLyricsOffsetLabel(
                                Formatters.ltrIsolate(
                                  _formatOffsetLabel(doc.offsetMs),
                                ),
                              ),
                              style: TextStyle(
                                color: doc.offsetMs != 0
                                    ? accent
                                    : oh.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _OffsetNudgeButton(
                          key: const ValueKey('lyrics_offset_plus'),
                          label: Formatters.ltrIsolate('+500ms'),
                          onTap: () => ref
                              .read(audioLyricsProvider.notifier)
                              .setOffsetMs(
                                _currentTrack.contentUri,
                                doc.offsetMs + 500,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),

              if (doc.isSynced) ...[
                // Line-Based A-B Repeat Toggle + Clear (direct Wrap siblings)
                FilterChip(
                  key: const ValueKey('lyrics_ab_toggle_btn'),
                  visualDensity: VisualDensity.compact,
                  selected: _isPickingAb || hasActiveAb,
                  onSelected: (_) => _toggleAbSelectionMode(),
                  avatar: Icon(
                    Icons.repeat_rounded,
                    size: 15,
                    color: (_isPickingAb || hasActiveAb)
                        ? accent
                        : oh.textSecondary,
                  ),
                  label: Text(
                    l10n.audioLyricsAbSelectMode,
                    style: TextStyle(
                      color: (_isPickingAb || hasActiveAb)
                          ? accent
                          : oh.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  showCheckmark: false,
                ),
                if (hasActiveAb)
                  ActionChip(
                    key: const ValueKey('lyrics_ab_clear_btn'),
                    visualDensity: VisualDensity.compact,
                    onPressed: _clearAbRepeat,
                    avatar: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: oh.danger,
                    ),
                    label: Text(
                      l10n.audioLyricsAbClear,
                      style: TextStyle(
                        color: oh.danger,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),

        // Line-Based A-B status banner
        if (doc.isSynced && (_isPickingAb || hasActiveAb))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            child: Container(
              key: const ValueKey('lyrics_ab_status_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.loop_rounded, color: accent, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _isPickingAb
                          ? (_abStartLineIndex == null
                              ? l10n.audioLyricsAbPickStart
                              : l10n.audioLyricsAbPickEnd)
                          : abBounds != null
                              ? l10n.audioLyricsAbActiveLines(
                                  abBounds.startLine + 1,
                                  abBounds.endLine + 1,
                                )
                              : l10n.audioLyricsAbSelectMode,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Main Spotify-Style Live Lyrics Stage with focal auto-scroll
        Expanded(
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final viewportH = constraints.maxHeight;
                final topFocalPad = (viewportH * 0.20).clamp(20.0, 130.0);
                final bottomFocalPad = (viewportH * 0.42).clamp(48.0, 230.0);

                Widget buildSyncedLine(int index) {
                  final line = doc.lines[index];
                  final isActive = index == activeLineIdx;
                  final isPast = activeLineIdx >= 0 && index < activeLineIdx;
                  final isStartA =
                      (_isPickingAb && _abStartLineIndex == index) ||
                          (abBounds != null && abBounds.startLine == index);
                  final isEndB = abBounds != null && abBounds.endLine == index;
                  final isInAbBand = abBounds != null &&
                      index >= abBounds.startLine &&
                      index <= abBounds.endLine;
                  final lineColor = isActive
                      ? (isDark ? Colors.white : oh.textPrimary)
                      : isPast
                          ? oh.textPrimary.withValues(alpha: isDark ? 0.34 : 0.42)
                          : oh.textPrimary.withValues(alpha: isDark ? 0.70 : 0.74);
                  final isRtlLine = _rtlCharRegex.hasMatch(line.text);
                  final displayMs =
                      math.max(0, line.timestampMs - doc.offsetMs);

                  return Center(
                    key: isActive ? _activeLineKey : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Material(
                          color: isInAbBand
                              ? accent.withValues(alpha: 0.16)
                              : (isActive
                                  ? accent.withValues(
                                      alpha: isDark ? 0.13 : 0.09,
                                    )
                                  : Colors.transparent),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            key: ValueKey('lyric_line_$index'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _handleLineTap(
                              doc,
                              index,
                              effectiveDurationMs,
                            ),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 46),
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                10,
                                9,
                                10,
                                9,
                              ),
                              decoration: (isStartA || isEndB || isInAbBand)
                                  ? BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: (isStartA || isEndB)
                                            ? accent.withValues(alpha: 0.70)
                                            : accent.withValues(alpha: 0.25),
                                      ),
                                    )
                                  : null,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (isActive && !_isPickingAb)
                                    Container(
                                      width: 3,
                                      height: _fontSize.fontSize * 0.95,
                                      margin: const EdgeInsetsDirectional.only(
                                        end: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  if (_isPickingAb || isInAbBand) ...[
                                    Text(
                                      Formatters.ltrIsolate(
                                        Formatters.formatDurationMs(
                                          line.timestampMs,
                                        ),
                                      ),
                                      style: TextStyle(
                                        color: isActive ? accent : oh.textMuted,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: line.hasWordTimings && !_isPickingAb
                                        ? _buildWordSyncedLine(
                                            doc: doc,
                                            lineIndex: index,
                                            line: line,
                                            isActive: isActive,
                                            isPast: isPast,
                                            isRtlLine: isRtlLine,
                                            isDark: isDark,
                                            oh: oh,
                                            accent: accent,
                                            currentPosMs: currentPosMs,
                                            effectiveDurationMs:
                                                effectiveDurationMs,
                                            fallbackColor: lineColor,
                                          )
                                        : AnimatedDefaultTextStyle(
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            style: TextStyle(
                                              color: lineColor,
                                              fontSize: _fontSize.fontSize,
                                              height: 1.42,
                                              fontWeight: isActive
                                                  ? FontWeight.w800
                                                  : FontWeight.w700,
                                              letterSpacing:
                                                  isRtlLine ? 0 : -0.2,
                                            ),
                                            child: Text(
                                              line.text.isEmpty
                                                  ? '• • •'
                                                  : line.text,
                                              textDirection: isRtlLine
                                                  ? TextDirection.rtl
                                                  : TextDirection.ltr,
                                              textAlign: TextAlign.start,
                                            ),
                                          ),
                                  ),
                                  if (isActive && !_isPickingAb)
                                    Container(
                                      key: ValueKey(
                                        'lyric_active_ts_$index',
                                      ),
                                      margin: const EdgeInsetsDirectional.only(
                                        start: 8,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate(
                                          Formatters.formatDurationMs(
                                            displayMs,
                                          ),
                                        ),
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (isStartA)
                                    _AbLinePill(
                                      key: ValueKey('lyric_ab_pill_a_$index'),
                                      label: 'A',
                                      accent: accent,
                                      onAccent: onAccent,
                                    ),
                                  if (isEndB) ...[
                                    if (isStartA) const SizedBox(width: 4),
                                    _AbLinePill(
                                      key: ValueKey('lyric_ab_pill_b_$index'),
                                      label: 'B',
                                      accent: accent,
                                      onAccent: onAccent,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                Widget buildPlainLine(int index) {
                  final text = plainLines[index];
                  final hasEst = plainEstTimestamps.isNotEmpty;
                  final isActive = hasEst && index == effectiveActiveIdx;
                  final isPast = hasEst &&
                      effectiveActiveIdx >= 0 &&
                      index < effectiveActiveIdx;
                  final lineColor = !hasEst
                      ? (isDark ? Colors.white : oh.textPrimary)
                      : (isActive
                          ? (isDark ? Colors.white : oh.textPrimary)
                          : isPast
                              ? oh.textPrimary.withValues(
                                  alpha: isDark ? 0.36 : 0.44,
                                )
                              : oh.textPrimary.withValues(
                                  alpha: isDark ? 0.72 : 0.76,
                                ));
                  final isRtlLine = _rtlCharRegex.hasMatch(text);
                  return Center(
                    key: isActive ? _activeLineKey : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Material(
                          color: isActive
                              ? accent.withValues(alpha: isDark ? 0.13 : 0.09)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            key: ValueKey('lyric_plain_line_$index'),
                            borderRadius: BorderRadius.circular(14),
                            onTap: hasEst
                                ? () => _handlePlainLineTap(
                                      plainLines,
                                      plainEstTimestamps,
                                      index,
                                      effectiveDurationMs,
                                    )
                                : null,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                10,
                                8,
                                10,
                                8,
                              ),
                              child: Row(
                                children: [
                                  if (isActive)
                                    Container(
                                      width: 3,
                                      height: _fontSize.fontSize * 0.9,
                                      margin: const EdgeInsetsDirectional.only(
                                        end: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      text,
                                      textDirection: isRtlLine
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                      style: TextStyle(
                                        color: lineColor,
                                        fontSize: _fontSize.fontSize,
                                        height: 1.45,
                                        fontWeight: isActive
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (isActive && hasEst)
                                    Container(
                                      margin: const EdgeInsetsDirectional.only(
                                        start: 8,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(50),
                                      ),
                                      child: Text(
                                        Formatters.ltrIsolate(
                                          '~${Formatters.formatDurationMs(plainEstTimestamps[index])}',
                                        ),
                                        style: TextStyle(
                                          color: accent,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final showIntroDots = doc.isSynced &&
                    doc.lines.isNotEmpty &&
                    currentPosMs + doc.offsetMs < doc.lines.first.timestampMs;

                final Widget scrollStage;
                if (doc.isSynced) {
                  scrollStage = doc.lines.length <= 320
                      ? SingleChildScrollView(
                          controller: _listScrollCtrl,
                          padding: EdgeInsets.fromLTRB(
                            18,
                            topFocalPad,
                            18,
                            bottomFocalPad,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showIntroDots)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                    '• • •',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: activeLineIdx == -1
                                          ? accent
                                          : oh.textMuted,
                                      fontSize: _fontSize.fontSize,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                ),
                              for (var i = 0; i < doc.lines.length; i++)
                                buildSyncedLine(i),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _listScrollCtrl,
                          addAutomaticKeepAlives: false,
                          scrollCacheExtent:
                              const ScrollCacheExtent.pixels(600),
                          padding: EdgeInsets.fromLTRB(
                            18,
                            topFocalPad,
                            18,
                            bottomFocalPad,
                          ),
                          itemCount: doc.lines.length,
                          itemBuilder: (_, index) => buildSyncedLine(index),
                        );
                } else {
                  scrollStage = plainLines.length <= 320
                      ? SingleChildScrollView(
                          controller: _listScrollCtrl,
                          padding: EdgeInsets.fromLTRB(
                            18,
                            topFocalPad * 0.6,
                            18,
                            bottomFocalPad * 0.8,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < plainLines.length; i++)
                                buildPlainLine(i),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _listScrollCtrl,
                          addAutomaticKeepAlives: false,
                          scrollCacheExtent:
                              const ScrollCacheExtent.pixels(600),
                          padding: EdgeInsets.fromLTRB(
                            18,
                            topFocalPad * 0.6,
                            18,
                            bottomFocalPad * 0.8,
                          ),
                          itemCount: plainLines.length,
                          itemBuilder: (_, index) => buildPlainLine(index),
                        );
                }

                return Stack(
                  children: [
                    NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if ((n is ScrollStartNotification &&
                                n.dragDetails != null) ||
                            (n is ScrollUpdateNotification &&
                                n.dragDetails != null)) {
                          _pauseAutoScrollTemporarily();
                        }
                        return false;
                      },
                      child: scrollStage,
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 28,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                topFadeColor,
                                topFadeColor.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 36,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                bottomFadeColor,
                                bottomFadeColor.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_pauseAutoScroll && effectiveActiveIdx >= 0)
                      Positioned(
                        bottom: 14,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: accent,
                            elevation: 3,
                            borderRadius: BorderRadius.circular(50),
                            child: InkWell(
                              key: const ValueKey('lyrics_resync_btn'),
                              borderRadius: BorderRadius.circular(50),
                              onTap: _resyncNow,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.my_location_rounded,
                                      size: 16,
                                      color: onAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      l10n.audioLyricsSyncedBadge,
                                      style: TextStyle(
                                        color: onAccent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditorBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
    required Color onAccent,
    required int currentPosMs,
    required bool isPlaying,
  }) {
    final canExportSidecar = _currentTrack.filePath.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sub-mode toggle (Raw .lrc / Tap-to-Sync)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.35,
            child: SegmentedButton<_LyricsEditorSubMode>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              segments: [
                ButtonSegment<_LyricsEditorSubMode>(
                  value: _LyricsEditorSubMode.raw,
                  icon: const Icon(Icons.notes_rounded, size: 17),
                  label: Text(
                    l10n.audioLyricsEditAction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<_LyricsEditorSubMode>(
                  value: _LyricsEditorSubMode.tapToSync,
                  icon: const Icon(Icons.timer_rounded, size: 17),
                  label: Text(
                    l10n.audioLyricsStampNow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_editorSubMode},
              onSelectionChanged: (selection) {
                final next = selection.first;
                if (next == _LyricsEditorSubMode.tapToSync) {
                  _rebuildSyncDraftFromRaw(_rawEditorCtrl.text);
                }
                setState(() => _editorSubMode = next);
              },
            ),
          ),
        ),

        // Editor Content
        Flexible(
          child: _editorSubMode == _LyricsEditorSubMode.raw
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 110,
                      maxHeight: 300,
                    ),
                    child: TextField(
                      key: const ValueKey('lyrics_raw_textfield'),
                      controller: _rawEditorCtrl,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.audioLyricsEditorHint,
                        hintStyle: TextStyle(color: oh.textMuted),
                        filled: true,
                        fillColor: oh.surfaceLow,
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: oh.borderHairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: oh.borderHairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: accent, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                )
              : _buildTapToSyncEditor(
                  l10n: l10n,
                  oh: oh,
                  accent: accent,
                  onAccent: onAccent,
                  currentPosMs: currentPosMs,
                  isPlaying: isPlaying,
                ),
        ),

        // Footer: Export .lrc toggle + Save CTA
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          decoration: BoxDecoration(
            color: oh.surfaceLow,
            border: Border(top: BorderSide(color: oh.borderHairline)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: canExportSidecar
                          ? () => setState(() => _exportSidecar = !_exportSidecar)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.file_download_outlined,
                              size: 18,
                              color: canExportSidecar
                                  ? oh.textSecondary
                                  : oh.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.audioLyricsExportLrc,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: canExportSidecar
                                      ? oh.textPrimary
                                      : oh.textMuted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Switch(
                    key: const ValueKey('lyrics_export_lrc_toggle'),
                    value: canExportSidecar && _exportSidecar,
                    onChanged: canExportSidecar
                        ? (v) => setState(() => _exportSidecar = v)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (ctx, box) {
                  final stackFooter =
                      MediaQuery.textScalerOf(ctx).scale(14.0) > 22.0 ||
                          box.maxWidth < 300;
                  final cancelBtn = OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: oh.textSecondary,
                      side: BorderSide(color: oh.borderHairline),
                      minimumSize: const Size.fromHeight(46),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _isSaving ? null : _exitEditMode,
                    child: Text(
                      l10n.cancelBtn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                  final saveBtn = FilledButton.icon(
                    key: const ValueKey('lyrics_save_btn'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      minimumSize: const Size.fromHeight(46),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _isSaving ? null : _saveEditedLyrics,
                    icon: _isSaving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: onAccent,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 19),
                    label: Text(
                      l10n.audioLyricsSaveAction,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                  if (stackFooter) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        saveBtn,
                        const SizedBox(height: 8),
                        cancelBtn,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: cancelBtn),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: saveBtn),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTapToSyncEditor({
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
    required Color onAccent,
    required int currentPosMs,
    required bool isPlaying,
  }) {
    if (_syncDraftLines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.audioLyricsEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: oh.textSecondary, fontSize: 13.5),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () =>
                  setState(() => _editorSubMode = _LyricsEditorSubMode.raw),
              child: Text(l10n.audioLyricsEditAction),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Inline transport mini-bar (Rewind 5s + Play/Pause + live clock + Stamp Now)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: LayoutBuilder(
            builder: (ctx, box) {
              final stackBar = box.maxWidth < 380 ||
                  MediaQuery.textScalerOf(ctx).scale(14.0) > 16.5;
              final rewindBtn = IconButton.filledTonal(
                key: const ValueKey('lyrics_sync_rewind_btn'),
                style: IconButton.styleFrom(
                  backgroundColor: oh.surfaceElevated,
                  foregroundColor: oh.textPrimary,
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: oh.borderHairline),
                  ),
                ),
                onPressed: () => widget.onSeekMs(
                  math.max(0, _livePosNotifier.value - 5000),
                ),
                icon: const Icon(Icons.replay_5_rounded, size: 20),
                tooltip: '${l10n.skipBackwardLabel} 5s',
              );
              final playPauseBtn = IconButton.filledTonal(
                key: const ValueKey('lyrics_sync_play_pause_btn'),
                style: IconButton.styleFrom(
                  backgroundColor: oh.surfaceElevated,
                  foregroundColor: accent,
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: accent.withValues(alpha: 0.35)),
                  ),
                ),
                onPressed: () {
                  try {
                    final notifier = ref.read(audioPlaybackProvider.notifier);
                    final active = ref.read(audioPlaybackProvider).activeTrack;
                    if (active?.contentUri == _currentTrack.contentUri) {
                      notifier.togglePlayPause();
                    } else {
                      notifier.playTrack(_currentTrack, queue: [_currentTrack]);
                    }
                  } catch (_) {}
                },
                icon: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 22,
                ),
                tooltip: isPlaying ? l10n.a11yPause : l10n.a11yPlay,
              );
              final clockBadge = RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _livePosNotifier,
                  builder: (_, livePosMs, _) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      Formatters.ltrIsolate(
                        LrcParser.formatTimestamp(livePosMs),
                      ),
                      style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
              final stampBtn = FilledButton.icon(
                key: const ValueKey('lyrics_stamp_now_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  minimumSize: const Size.fromHeight(44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => _stampCurrentLine(_livePosNotifier.value),
                icon: const Icon(Icons.timer_rounded, size: 18),
                label: Text(
                  l10n.audioLyricsStampNow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              );
              if (stackBar) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        rewindBtn,
                        const SizedBox(width: 6),
                        playPauseBtn,
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: clockBadge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    stampBtn,
                  ],
                );
              }
              return Row(
                children: [
                  rewindBtn,
                  const SizedBox(width: 6),
                  playPauseBtn,
                  const SizedBox(width: 8),
                  clockBadge,
                  const SizedBox(width: 8),
                  Expanded(child: stampBtn),
                ],
              );
            },
          ),
        ),
        Flexible(
          child: ListView.separated(
            addAutomaticKeepAlives: false,
            scrollCacheExtent: const ScrollCacheExtent.pixels(400),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            itemCount: _syncDraftLines.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final line = _syncDraftLines[index];
              final isCursor = index == _stampCursor;
              return Material(
                color: isCursor
                    ? accent.withValues(alpha: 0.15)
                    : oh.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  key: ValueKey('lyrics_sync_line_$index'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _stampCursor = index),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isCursor
                            ? accent.withValues(alpha: 0.6)
                            : oh.borderHairline,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 82,
                            maxWidth: 112,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: line.timestampMs != null
                                ? accent.withValues(alpha: 0.16)
                                : oh.surfaceLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              Formatters.ltrIsolate(
                                line.timestampMs != null
                                    ? LrcParser.formatTimestamp(
                                        line.timestampMs!,
                                      )
                                    : '--:--.--',
                              ),
                              style: TextStyle(
                                color: line.timestampMs != null
                                    ? accent
                                    : oh.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            line.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCursor ? oh.textPrimary : oh.textSecondary,
                              fontSize: 13.5,
                              fontWeight:
                                  isCursor ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildWordSyncedLine({
    required AudioLyricsDocument doc,
    required int lineIndex,
    required LyricLine line,
    required bool isActive,
    required bool isPast,
    required bool isRtlLine,
    required bool isDark,
    required OHThemeColors oh,
    required Color accent,
    required int currentPosMs,
    required int effectiveDurationMs,
    required Color fallbackColor,
  }) {
    final activeWordIdx = isActive
        ? LrcParser.activeWordIndex(line, currentPosMs, offsetMs: doc.offsetMs)
        : -1;
    final brightColor = isDark ? Colors.white : oh.textPrimary;
    final pendingWordColor =
        oh.textPrimary.withValues(alpha: isDark ? 0.50 : 0.54);

    return Directionality(
      textDirection: isRtlLine ? TextDirection.rtl : TextDirection.ltr,
      child: Wrap(
        alignment: WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        runSpacing: 3,
        children: [
          for (var w = 0; w < line.words.length; w++)
            Builder(
              builder: (_) {
                final word = line.words[w];
                final isCurrentWord = isActive && w == activeWordIdx;
                final isSungWord = isActive && w <= activeWordIdx;
                final wordColor = !isActive
                    ? fallbackColor
                    : (isSungWord ? brightColor : pendingWordColor);
                return InkWell(
                  key: ValueKey('lyric_line_${lineIndex}_word_$w'),
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _handleWordTap(
                    doc,
                    lineIndex,
                    w,
                    effectiveDurationMs,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: isCurrentWord
                          ? accent.withValues(alpha: isDark ? 0.28 : 0.18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      word.text,
                      textDirection:
                          isRtlLine ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(
                        color: wordColor,
                        fontSize: _fontSize.fontSize,
                        height: 1.42,
                        fontWeight: (isActive && isSungWord)
                            ? FontWeight.w800
                            : FontWeight.w700,
                        letterSpacing: isRtlLine ? 0 : -0.2,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _OffsetNudgeButton extends StatelessWidget {
  const _OffsetNudgeButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: oh.textPrimary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _AbLinePill extends StatelessWidget {
  const _AbLinePill({
    super.key,
    required this.label,
    required this.accent,
    required this.onAccent,
  });

  final String label;
  final Color accent;
  final Color onAccent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: onAccent,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Spotify-style compact live seekbar & transport dock anchored at the bottom
/// of the Full-Screen Live Lyrics sheet so the user can control playback
/// without leaving lyrics.
class _LyricsBottomTransportDock extends ConsumerStatefulWidget {
  const _LyricsBottomTransportDock({
    required this.track,
    required this.positionNotifier,
    required this.effectiveDurationMs,
    required this.accent,
    required this.oh,
    required this.isDark,
    required this.onSeekMs,
    this.compact = false,
  });

  final AudioItem track;
  final ValueNotifier<int> positionNotifier;
  final int effectiveDurationMs;
  final Color accent;
  final OHThemeColors oh;
  final bool isDark;
  final ValueChanged<int> onSeekMs;
  final bool compact;

  @override
  ConsumerState<_LyricsBottomTransportDock> createState() =>
      _LyricsBottomTransportDockState();
}

class _LyricsBottomTransportDockState
    extends ConsumerState<_LyricsBottomTransportDock> {
  static const int _quantizeSteps = 400;
  double? _dragMs;
  int _quantizedPosMs = 0;
  int _lastSec = -1;
  int _lastStep = -1;

  @override
  void initState() {
    super.initState();
    _quantizedPosMs = widget.positionNotifier.value;
    _syncBuckets(_quantizedPosMs);
    widget.positionNotifier.addListener(_onPosTick);
  }

  @override
  void didUpdateWidget(covariant _LyricsBottomTransportDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.positionNotifier, widget.positionNotifier)) {
      oldWidget.positionNotifier.removeListener(_onPosTick);
      widget.positionNotifier.addListener(_onPosTick);
    }
    if (oldWidget.track.contentUri != widget.track.contentUri) {
      _dragMs = null;
    }
    _quantizedPosMs = widget.positionNotifier.value;
    _syncBuckets(_quantizedPosMs);
  }

  @override
  void dispose() {
    widget.positionNotifier.removeListener(_onPosTick);
    super.dispose();
  }

  void _syncBuckets(int ms) {
    final dur =
        widget.effectiveDurationMs > 0 ? widget.effectiveDurationMs : 1;
    _lastSec = ms ~/ 1000;
    _lastStep = ((ms * _quantizeSteps) ~/ dur).clamp(0, _quantizeSteps);
  }

  void _onPosTick() {
    if (_dragMs != null || !mounted) return;
    final ms = widget.positionNotifier.value;
    final dur =
        widget.effectiveDurationMs > 0 ? widget.effectiveDurationMs : 1;
    final sec = ms ~/ 1000;
    final step = ((ms * _quantizeSteps) ~/ dur).clamp(0, _quantizeSteps);
    if (sec != _lastSec || step != _lastStep) {
      _lastSec = sec;
      _lastStep = step;
      setState(() => _quantizedPosMs = ms);
    }
  }

  IconData _rewindIconForSeconds(int sec) => switch (sec) {
        5 => Icons.replay_5_rounded,
        30 => Icons.replay_30_rounded,
        _ => Icons.replay_10_rounded,
      };

  IconData _forwardIconForSeconds(int sec) => switch (sec) {
        5 => Icons.forward_5_rounded,
        30 => Icons.forward_30_rounded,
        _ => Icons.forward_10_rounded,
      };

  void _seekRelative(int deltaMs) {
    HapticFeedback.selectionClick();
    final base = _dragMs?.round() ?? widget.positionNotifier.value;
    final maxMs = widget.effectiveDurationMs > 0
        ? widget.effectiveDurationMs
        : (1 << 31);
    final target = (base + deltaMs).clamp(0, maxMs);
    setState(() {
      _dragMs = null;
      _quantizedPosMs = target;
      _syncBuckets(target);
    });
    widget.onSeekMs(target);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final audioSlice = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          isTargetActive: s.activeTrack?.contentUri == widget.track.contentUri,
          isPlaying: s.isPlaying,
          shuffleEnabled: s.shuffleEnabled,
          repeatMode: s.repeatMode,
          hasNext: s.hasNext,
          hasPrevious: s.hasPrevious,
          canRestart: s.positionMs > 4000,
          skipBackwardSeconds: s.skipBackwardSeconds,
          skipForwardSeconds: s.skipForwardSeconds,
        ),
      ),
    );
    final skipBackSec = audioSlice.skipBackwardSeconds;
    final skipFwdSec = audioSlice.skipForwardSeconds;
    final effectiveIsPlaying =
        audioSlice.isTargetActive && audioSlice.isPlaying;
    final canPrev = audioSlice.isTargetActive &&
        (audioSlice.hasPrevious || audioSlice.canRestart);
    final canNext = audioSlice.isTargetActive && audioSlice.hasNext;
    final notifier = ref.read(audioPlaybackProvider.notifier);
    final fg = widget.isDark ? Colors.white : widget.oh.textPrimary;
    final fgMuted = widget.isDark
        ? Colors.white.withValues(alpha: 0.62)
        : widget.oh.textMuted;
    final repeatActive = audioSlice.repeatMode != AudioRepeatMode.off;
    final repeatLabel = switch (audioSlice.repeatMode) {
      AudioRepeatMode.off => l10n.audioRepeatOff,
      AudioRepeatMode.all => l10n.audioRepeatAll,
      AudioRepeatMode.one => l10n.audioRepeatOne,
    };
    final dockBg = Color.alphaBlend(
      widget.accent.withValues(alpha: widget.isDark ? 0.06 : 0.04),
      widget.oh.surfaceCard,
    );
    final dur =
        widget.effectiveDurationMs > 0 ? widget.effectiveDurationMs : 1;
    final pos = (_dragMs?.round() ?? _quantizedPosMs).clamp(0, dur).toDouble();

    final btnMinHeight = widget.compact ? 38.0 : 44.0;
    final playSize = widget.compact ? 40.0 : 46.0;

    return Container(
      key: const ValueKey('lyrics_bottom_transport_dock'),
      padding: widget.compact
          ? const EdgeInsets.fromLTRB(12, 3, 12, 4)
          : const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: dockBg,
        border: Border(
          top: BorderSide(color: widget.oh.borderHairline),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                height: widget.compact ? 26 : 34,
                child: Row(
                  children: [
                    Text(
                      Formatters.formatDurationMs(pos.round()),
                      style: TextStyle(
                        color: fgMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3.2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: RoundSliderOverlayShape(
                            overlayRadius: widget.compact ? 11 : 14,
                          ),
                          activeTrackColor: widget.accent,
                          inactiveTrackColor: widget.oh.borderHairline,
                          thumbColor:
                              widget.isDark ? Colors.white : widget.accent,
                        ),
                        child: Slider(
                          value: pos,
                          min: 0,
                          max: dur.toDouble(),
                          onChanged: (v) => setState(() => _dragMs = v),
                          onChangeEnd: (v) {
                            setState(() {
                              _dragMs = null;
                              _quantizedPosMs = v.round();
                              _syncBuckets(_quantizedPosMs);
                            });
                            widget.onSeekMs(v.round());
                          },
                        ),
                      ),
                    ),
                    Text(
                      Formatters.formatDurationMs(widget.effectiveDurationMs),
                      style: TextStyle(
                        color: fgMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Directionality(
            textDirection: TextDirection.ltr,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      IconButton(
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        constraints: BoxConstraints(
                          minWidth: 40,
                          minHeight: btnMinHeight,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: audioSlice.shuffleEnabled
                            ? l10n.audioShuffleOn
                            : l10n.audioShuffleOff,
                        onPressed: notifier.toggleShuffle,
                        icon: Icon(
                          Icons.shuffle_rounded,
                          size: 20,
                          color: audioSlice.shuffleEnabled
                              ? widget.accent
                              : fgMuted,
                        ),
                      ),
                      if (audioSlice.shuffleEnabled)
                        Positioned(
                          bottom: 4,
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: widget.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: BoxConstraints(
                      minWidth: 40,
                      minHeight: btnMinHeight,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: l10n.audioPreviousTooltip,
                    onPressed:
                        canPrev ? () => notifier.skipToPrevious() : null,
                    icon: Icon(
                      Icons.skip_previous_rounded,
                      size: 25,
                      color: canPrev ? fg : fgMuted.withValues(alpha: 0.4),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('lyrics_dock_rew_btn'),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: BoxConstraints(
                      minWidth: 40,
                      minHeight: btnMinHeight,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: l10n.a11yRewindSeconds(skipBackSec),
                    onPressed: () => _seekRelative(-skipBackSec * 1000),
                    icon: Icon(
                      _rewindIconForSeconds(skipBackSec),
                      size: 24,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Material(
                    key: const ValueKey('lyrics_dock_play_pause_btn'),
                    color: widget.accent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        if (audioSlice.isTargetActive) {
                          unawaited(notifier.togglePlayPause());
                        } else {
                          unawaited(notifier.playTrack(widget.track));
                        }
                      },
                      child: SizedBox(
                        width: playSize,
                        height: playSize,
                        child: Icon(
                          effectiveIsPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: widget.compact ? 23 : 26,
                          color: OHTheme.contrastSafeOnColor(widget.accent),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    key: const ValueKey('lyrics_dock_fwd_btn'),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: BoxConstraints(
                      minWidth: 40,
                      minHeight: btnMinHeight,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: l10n.a11yForwardSeconds(skipFwdSec),
                    onPressed: () => _seekRelative(skipFwdSec * 1000),
                    icon: Icon(
                      _forwardIconForSeconds(skipFwdSec),
                      size: 24,
                      color: fg,
                    ),
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    constraints: BoxConstraints(
                      minWidth: 40,
                      minHeight: btnMinHeight,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: l10n.audioNextTooltip,
                    onPressed: canNext ? () => notifier.skipToNext() : null,
                    icon: Icon(
                      Icons.skip_next_rounded,
                      size: 25,
                      color: canNext ? fg : fgMuted.withValues(alpha: 0.4),
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      IconButton(
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        constraints: BoxConstraints(
                          minWidth: 40,
                          minHeight: btnMinHeight,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: repeatLabel,
                        onPressed: notifier.cycleRepeatMode,
                        icon: Icon(
                          audioSlice.repeatMode == AudioRepeatMode.one
                              ? Icons.repeat_one_rounded
                              : Icons.repeat_rounded,
                          size: 20,
                          color: repeatActive ? widget.accent : fgMuted,
                        ),
                      ),
                      if (repeatActive)
                        Positioned(
                          bottom: 4,
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: widget.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
