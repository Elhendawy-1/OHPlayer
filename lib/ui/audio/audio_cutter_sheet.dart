import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/media/video_models.dart';
import '../../l10n/app_localizations.dart';
import '../components/oh_dialogs.dart';
import '../components/oh_top_toast.dart';
import 'audio_playback_notifier.dart';

/// Pro OLED Audio Cutter bottom sheet with interactive waveform trimming,
/// fine precision nudges, preview playback, fade-in/out sliders, and M4A/WAV
/// export.
class AudioCutterSheet extends ConsumerStatefulWidget {
  const AudioCutterSheet({
    super.key,
    required this.track,
    this.loadWaveform,
    this.onExport,
    this.onPreviewRange,
    this.onStopPreview,
  });

  static const int minSelectionMs = 500;
  static const int maxFadeMs = 5000;

  final AudioItem track;
  final Future<AudioWaveformResult> Function(String uri)? loadWaveform;
  final Future<AudioCutResult> Function({
    required int startMs,
    required int endMs,
    required String outputName,
    required String format,
    required int fadeInMs,
    required int fadeOutMs,
  })? onExport;
  final Future<void> Function(int startMs, int endMs)? onPreviewRange;
  final VoidCallback? onStopPreview;

  static Future<AudioCutResult?> show(
    BuildContext context, {
    required AudioItem track,
    Future<AudioWaveformResult> Function(String uri)? loadWaveform,
    Future<AudioCutResult> Function({
      required int startMs,
      required int endMs,
      required String outputName,
      required String format,
      required int fadeInMs,
      required int fadeOutMs,
    })? onExport,
    Future<void> Function(int startMs, int endMs)? onPreviewRange,
    VoidCallback? onStopPreview,
  }) {
    return showModalBottomSheet<AudioCutResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AudioCutterSheet(
        track: track,
        loadWaveform: loadWaveform,
        onExport: onExport,
        onPreviewRange: onPreviewRange,
        onStopPreview: onStopPreview,
      ),
    );
  }

  /// Formats a millisecond timestamp with tenth-of-second precision
  /// (e.g. `01:24.3`).
  static String formatPreciseMs(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final minutes = safe ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    final tenths = (safe % 1000) ~/ 100;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss.$tenths';
  }

  /// Deterministic fallback waveform bars when native waveform extraction
  /// returns empty peaks.
  static List<double> fallbackPeaks(String seed, {int count = 72}) {
    final hash = seed.hashCode.abs();
    return List<double>.generate(count, (i) {
      final t = i / count;
      final envelope = math.sin(t * math.pi).clamp(0.2, 1.0);
      final wave = 0.45 +
          0.35 * math.sin((i + (hash % 17)) * 0.52) +
          0.20 * math.cos((i + (hash % 11)) * 1.15);
      return (wave * envelope).clamp(0.12, 1.0);
    }, growable: false);
  }

  @override
  ConsumerState<AudioCutterSheet> createState() => _AudioCutterSheetState();
}

enum _DragHandle { start, end }

class _AudioCutterSheetState extends ConsumerState<AudioCutterSheet> {
  final ScrollController _scrollCtrl = ScrollController();
  late final TextEditingController _outputNameCtrl;

  List<double> _peaks = const [];
  bool _loadingWaveform = true;
  late int _durationMs;
  int _startMs = 0;
  late int _endMs;
  int _fadeInMs = 0;
  int _fadeOutMs = 0;
  String _format = 'm4a';
  bool _isPreviewing = false;
  bool _isExporting = false;
  AudioCutResult? _lastResult;
  _DragHandle? _activeDragHandle;
  ValueNotifier<bool>? _previewActiveNotifier;
  bool _sawPreviewRunning = false;

  int get _selectedDurationMs => math.max(0, _endMs - _startMs);
  bool get _isRangeValid => _selectedDurationMs >= AudioCutterSheet.minSelectionMs;

  @override
  void initState() {
    super.initState();
    _durationMs = widget.track.durationMs > 0 ? widget.track.durationMs : 60000;
    _startMs = 0;
    _endMs = _durationMs;
    _peaks = AudioCutterSheet.fallbackPeaks(widget.track.contentUri);

    final sanitized = widget.track.title
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    _outputNameCtrl = TextEditingController(
      text: sanitized.isEmpty ? 'OH_Audio_Cut' : '${sanitized}_cut',
    );

    Future.microtask(_loadWaveform);
    Future.microtask(_bindPreviewActiveNotifier);
  }

  void _bindPreviewActiveNotifier() {
    if (!mounted) return;
    try {
      final notifier =
          ref.read(audioPlaybackProvider.notifier).previewActiveNotifier;
      if (!identical(_previewActiveNotifier, notifier)) {
        _previewActiveNotifier?.removeListener(_onPreviewActiveChanged);
        _previewActiveNotifier = notifier;
        notifier.addListener(_onPreviewActiveChanged);
      }
    } catch (_) {}
  }

  void _onPreviewActiveChanged() {
    if (!mounted) return;
    final active = _previewActiveNotifier?.value ?? false;
    if (active) {
      _sawPreviewRunning = true;
    } else if (_sawPreviewRunning && _isPreviewing) {
      _sawPreviewRunning = false;
      setState(() => _isPreviewing = false);
    }
  }

  @override
  void dispose() {
    _previewActiveNotifier?.removeListener(_onPreviewActiveChanged);
    _previewActiveNotifier = null;
    if (_isPreviewing) {
      _stopPreviewInternal(notifySetState: false);
    }
    _scrollCtrl.dispose();
    _outputNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWaveform() async {
    try {
      final loader = widget.loadWaveform ??
          (String uri) => ref
              .read(platformBridgeProvider)
              .extractAudioWaveform(uri, sampleCount: 72);
      final res = await loader(widget.track.contentUri);
      if (!mounted) return;
      setState(() {
        if (res.peaks.isNotEmpty) {
          _peaks = res.peaks
              .map((p) => p.isFinite ? p.clamp(0.08, 1.0) : 0.2)
              .toList(growable: false);
        }
        if (res.durationMs > 0) {
          final wasFullRange = _startMs == 0 && _endMs == _durationMs;
          _durationMs = res.durationMs;
          if (wasFullRange) {
            _endMs = _durationMs;
          } else {
            _endMs = _endMs.clamp(0, _durationMs);
            _startMs = _startMs.clamp(0, _endMs);
          }
        }
        _loadingWaveform = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadingWaveform = false);
      }
    }
  }

  void _nudgeStart(int deltaMs) {
    setState(() {
      _startMs = (_startMs + deltaMs).clamp(0, _endMs);
      _lastResult = null;
    });
  }

  void _nudgeEnd(int deltaMs) {
    setState(() {
      _endMs = (_endMs + deltaMs).clamp(_startMs, _durationMs);
      _lastResult = null;
    });
  }

  void _handleWaveformDragStart(double localX, double width) {
    if (width <= 0 || _durationMs <= 0) return;
    final startX = (_startMs / _durationMs) * width;
    final endX = (_endMs / _durationMs) * width;
    final distStart = (localX - startX).abs();
    final distEnd = (localX - endX).abs();
    _activeDragHandle = distStart <= distEnd ? _DragHandle.start : _DragHandle.end;
    _applyWaveformDrag(localX, width);
  }

  void _applyWaveformDrag(double localX, double width) {
    if (width <= 0 || _durationMs <= 0 || _activeDragHandle == null) return;
    final frac = (localX / width).clamp(0.0, 1.0);
    final targetMs = (frac * _durationMs).round();
    setState(() {
      if (_activeDragHandle == _DragHandle.start) {
        final maxStart = math.max(0, _endMs - AudioCutterSheet.minSelectionMs);
        _startMs = targetMs.clamp(0, maxStart);
      } else {
        final minEnd = math.min(_durationMs, _startMs + AudioCutterSheet.minSelectionMs);
        _endMs = targetMs.clamp(minEnd, _durationMs);
      }
      _lastResult = null;
    });
  }

  Future<void> _togglePreview() async {
    if (!_isRangeValid) return;
    if (_isPreviewing) {
      _stopPreviewInternal();
      return;
    }

    setState(() => _isPreviewing = true);
    _sawPreviewRunning = false;
    try {
      if (widget.onPreviewRange != null) {
        await widget.onPreviewRange!(_startMs, _endMs);
      } else {
        await ref.read(audioPlaybackProvider.notifier).startPreviewSegment(
              widget.track,
              _startMs,
              _endMs,
              onPreviewEnded: () {
                if (mounted && _isPreviewing) {
                  setState(() => _isPreviewing = false);
                }
              },
            );
      }
    } catch (_) {
      if (mounted) setState(() => _isPreviewing = false);
    }
  }

  void _stopPreviewInternal({bool notifySetState = true}) {
    if (widget.onStopPreview != null) {
      widget.onStopPreview!();
    } else {
      try {
        ref.read(audioPlaybackProvider.notifier).stopPreviewSegment();
      } catch (_) {}
    }
    if (notifySetState && mounted) {
      setState(() => _isPreviewing = false);
    }
  }

  String _localizeCutError(AppLocalizations l10n, String? errorCode) {
    final code = (errorCode ?? '').trim().toLowerCase();
    return switch (code) {
      'invalid_range' => l10n.audioCutterErrorRange,
      'cut_processing_failed' || 'processing_failed' => l10n.audioCutterErrorProcess,
      'save_failed' || 'write_failed' => l10n.audioCutterErrorSave,
      '' => l10n.audioCutterExportFailed,
      _ => errorCode!.trim(),
    };
  }

  Future<void> _exportCut() async {
    if (_isExporting || !_isRangeValid) return;
    final outputName = _outputNameCtrl.text.trim();
    if (outputName.isEmpty) return;

    if (_isPreviewing) {
      _stopPreviewInternal();
    }

    setState(() {
      _isExporting = true;
      _lastResult = null;
    });

    AudioCutResult result;
    try {
      if (widget.onExport != null) {
        result = await widget.onExport!(
          startMs: _startMs,
          endMs: _endMs,
          outputName: outputName,
          format: _format,
          fadeInMs: _fadeInMs,
          fadeOutMs: _fadeOutMs,
        );
      } else {
        result = await ref.read(platformBridgeProvider).cutAudioFile(
              uri: widget.track.contentUri,
              startMs: _startMs,
              endMs: _endMs,
              outputName: outputName,
              format: _format,
              fadeInMs: _fadeInMs,
              fadeOutMs: _fadeOutMs,
            );
      }
    } catch (_) {
      result = const AudioCutResult(
        success: false,
        error: 'cut_processing_failed',
      );
    }

    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _isExporting = false;
      _lastResult = result;
    });

    if (result.success) {
      final savedPath = result.outputPath?.trim().isNotEmpty == true
          ? result.outputPath!.trim()
          : (result.outputUri?.trim().isNotEmpty == true
              ? result.outputUri!.trim()
              : '$outputName.$_format');
      showOhTopToast(
        context,
        l10n.audioCutterExportSuccess(Formatters.ltrIsolate(savedPath)),
        icon: Icons.check_circle_rounded,
      );
    } else {
      showOhTopToast(
        context,
        _localizeCutError(l10n, result.error),
        icon: Icons.error_outline_rounded,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      if (maxExtent <= 0) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scrollCtrl.jumpTo(maxExtent);
      } else {
        _scrollCtrl.animateTo(
          maxExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _shareExportedFile() async {
    final res = _lastResult;
    if (res == null || !res.success) return;
    final l10n = AppLocalizations.of(context)!;
    final outPath = res.outputPath?.trim() ?? '';
    final outUri = res.outputUri?.trim() ??
        (outPath.isNotEmpty ? Uri.file(outPath).toString() : '');
    if (outPath.isEmpty && outUri.isEmpty) return;

    final shareRes = await ref.read(platformBridgeProvider).shareMedia(
      items: [
        {
          'contentUri': outUri,
          'filePath': outPath,
          'mimeType': _format == 'wav' ? 'audio/wav' : 'audio/mp4',
        },
      ],
      chooserTitle: _outputNameCtrl.text.trim(),
    );
    if (!shareRes.success && mounted) {
      showOhTopToast(
        context,
        shareRes.errorMessage ?? l10n.shareFailedNotice,
        icon: Icons.error_outline_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final canExport = !_isExporting &&
        _isRangeValid &&
        _outputNameCtrl.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: OhBottomSheetContainer(
        title: l10n.audioCutterTitle,
        subtitle: widget.track.title,
        maxHeightFactor: 0.92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Interactive Waveform Scrubber (always LTR timeline)
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Container(
                        height: 122,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: oh.surfaceLow,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: oh.borderHairline),
                        ),
                        child: _loadingWaveform
                            ? Center(
                                child: CircularProgressIndicator(
                                  color: accent,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final w = constraints.maxWidth;
                                  final startFrac = _durationMs > 0
                                      ? (_startMs / _durationMs).clamp(0.0, 1.0)
                                      : 0.0;
                                  final endFrac = _durationMs > 0
                                      ? (_endMs / _durationMs).clamp(0.0, 1.0)
                                      : 1.0;
                                  return GestureDetector(
                                    key: const ValueKey('cutter_waveform_area'),
                                    behavior: HitTestBehavior.opaque,
                                    onHorizontalDragStart: (d) =>
                                        _handleWaveformDragStart(
                                      d.localPosition.dx,
                                      w,
                                    ),
                                    onHorizontalDragUpdate: (d) =>
                                        _applyWaveformDrag(
                                      d.localPosition.dx,
                                      w,
                                    ),
                                    onHorizontalDragEnd: (_) =>
                                        _activeDragHandle = null,
                                    child: CustomPaint(
                                      size: Size(w, constraints.maxHeight),
                                      painter: _AudioWaveformPainter(
                                        peaks: _peaks,
                                        startFraction: startFrac,
                                        endFraction: endFrac,
                                        accent: accent,
                                        onAccent: onAccent,
                                        dimmedColor: oh.textMuted
                                            .withValues(alpha: 0.35),
                                        gridColor: oh.borderHairline,
                                        invalidRange: !_isRangeValid,
                                        dangerColor: oh.danger,
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Start / Selected Duration / End Metric Pills
                    Row(
                      children: [
                        Expanded(
                          child: _TimeMetricPill(
                            key: const ValueKey('cutter_start_pill'),
                            label: l10n.audioCutterStartLabel,
                            value: Formatters.ltrIsolate(
                              AudioCutterSheet.formatPreciseMs(_startMs),
                            ),
                            oh: oh,
                            accent: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _TimeMetricPill(
                            key: const ValueKey('cutter_duration_pill'),
                            label: l10n.audioCutterSelectedDuration,
                            value: Formatters.ltrIsolate(
                              AudioCutterSheet.formatPreciseMs(
                                _selectedDurationMs,
                              ),
                            ),
                            highlighted: true,
                            isError: !_isRangeValid,
                            oh: oh,
                            accent: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _TimeMetricPill(
                            key: const ValueKey('cutter_end_pill'),
                            label: l10n.audioCutterEndLabel,
                            value: Formatters.ltrIsolate(
                              AudioCutterSheet.formatPreciseMs(_endMs),
                            ),
                            oh: oh,
                            accent: accent,
                          ),
                        ),
                      ],
                    ),

                    if (!_isRangeValid) ...[
                      const SizedBox(height: 10),
                      Container(
                        key: const ValueKey('cutter_invalid_range_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: oh.danger.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: oh.danger.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: oh.danger,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.audioCutterInvalidRange,
                                style: TextStyle(
                                  color: oh.danger,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Fine Precision Nudge Controls for Start (A) & End (B)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: oh.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: oh.borderHairline),
                      ),
                      child: Column(
                        children: [
                          _NudgeRow(
                            badge: 'A',
                            label: l10n.audioCutterStartLabel,
                            accent: accent,
                            onAccent: onAccent,
                            prefix: 'start',
                            onNudge: _nudgeStart,
                          ),
                          const SizedBox(height: 8),
                          Divider(height: 1, color: oh.borderHairline),
                          const SizedBox(height: 8),
                          _NudgeRow(
                            badge: 'B',
                            label: l10n.audioCutterEndLabel,
                            accent: accent,
                            onAccent: onAccent,
                            prefix: 'end',
                            onNudge: _nudgeEnd,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Preview Selection Toggle
                    OutlinedButton.icon(
                      key: const ValueKey('cutter_preview_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            _isPreviewing ? onAccent : oh.textPrimary,
                        backgroundColor:
                            _isPreviewing ? accent : oh.surfaceElevated,
                        side: BorderSide(
                          color: _isPreviewing
                              ? accent
                              : accent.withValues(alpha: 0.45),
                        ),
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isRangeValid ? _togglePreview : null,
                      icon: Icon(
                        _isPreviewing
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        size: 20,
                      ),
                      label: Text(
                        _isPreviewing
                            ? l10n.audioCutterStopPreview
                            : l10n.audioCutterPreviewSelection,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Fade In / Fade Out Card
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                      decoration: BoxDecoration(
                        color: oh.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: oh.borderHairline),
                      ),
                      child: Column(
                        children: [
                          _FadeSliderRow(
                            sliderKey: const ValueKey('cutter_fade_in_slider'),
                            label: l10n.audioCutterFadeIn,
                            valueMs: _fadeInMs,
                            accent: accent,
                            oh: oh,
                            onChanged: (ms) => setState(() => _fadeInMs = ms),
                          ),
                          _FadeSliderRow(
                            sliderKey: const ValueKey('cutter_fade_out_slider'),
                            label: l10n.audioCutterFadeOut,
                            valueMs: _fadeOutMs,
                            accent: accent,
                            oh: oh,
                            onChanged: (ms) => setState(() => _fadeOutMs = ms),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Output Format Toggle (M4A / WAV)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.audioCutterFormatLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          segments: const [
                            ButtonSegment<String>(
                              value: 'm4a',
                              label: Text('M4A'),
                            ),
                            ButtonSegment<String>(
                              value: 'wav',
                              label: Text('WAV'),
                            ),
                          ],
                          selected: {_format},
                          onSelectionChanged: (sel) =>
                              setState(() => _format = sel.first),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Output File Name Input
                    Text(
                      l10n.audioCutterOutputName,
                      style: TextStyle(
                        color: oh.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('cutter_output_name_field'),
                      controller: _outputNameCtrl,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: oh.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: oh.surfaceElevated,
                        suffix: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            Formatters.ltrIsolate('.$_format'),
                            key: const ValueKey('cutter_format_suffix'),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: oh.borderHairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: oh.borderHairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: accent, width: 1.5),
                        ),
                      ),
                    ),

                    // Export Result Banner
                    if (_lastResult != null) ...[
                      const SizedBox(height: 14),
                      _buildResultBanner(
                        result: _lastResult!,
                        l10n: l10n,
                        oh: oh,
                        accent: accent,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Sticky Export CTA Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: oh.surfaceLow,
                border: Border(top: BorderSide(color: oh.borderHairline)),
              ),
              child: FilledButton.icon(
                key: const ValueKey('cutter_export_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  disabledBackgroundColor: oh.surfaceElevated,
                  disabledForegroundColor: oh.textMuted,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: canExport ? _exportCut : null,
                icon: _isExporting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      )
                    : const Icon(Icons.content_cut_rounded, size: 19),
                label: Text(
                  _isExporting
                      ? l10n.audioCutterExporting
                      : l10n.audioCutterExportAction,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultBanner({
    required AudioCutResult result,
    required AppLocalizations l10n,
    required OHThemeColors oh,
    required Color accent,
  }) {
    final isSuccess = result.success;
    final tint = isSuccess ? oh.success : oh.danger;
    final savedPath = result.outputPath ?? result.outputUri ?? '';

    return Container(
      key: const ValueKey('cutter_result_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            color: tint,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSuccess
                      ? l10n.audioCutterExportSuccess(
                          Formatters.ltrIsolate(
                            savedPath.isNotEmpty
                                ? savedPath
                                : '${_outputNameCtrl.text.trim()}.$_format',
                          ),
                        )
                      : _localizeCutError(l10n, result.error),
                  style: TextStyle(
                    color: oh.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isSuccess && result.sizeBytes > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    Formatters.ltrIsolate(
                      Formatters.formatFileSize(result.sizeBytes),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: oh.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (isSuccess) ...[
            const SizedBox(width: 8),
            IconButton(
              key: const ValueKey('cutter_share_result_btn'),
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              onPressed: _shareExportedFile,
              icon: Icon(Icons.share_rounded, color: accent),
              tooltip: l10n.actionShare,
            ),
          ],
        ],
      ),
    );
  }
}

class _TimeMetricPill extends StatelessWidget {
  const _TimeMetricPill({
    super.key,
    required this.label,
    required this.value,
    required this.oh,
    required this.accent,
    this.highlighted = false,
    this.isError = false,
  });

  final String label;
  final String value;
  final OHThemeColors oh;
  final Color accent;
  final bool highlighted;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final borderColor = isError
        ? oh.danger.withValues(alpha: 0.6)
        : highlighted
            ? accent.withValues(alpha: 0.45)
            : oh.borderHairline;
    final bgColor = isError
        ? oh.danger.withValues(alpha: 0.12)
        : highlighted
            ? accent.withValues(alpha: 0.12)
            : oh.surfaceElevated;
    final valueColor = isError
        ? oh.danger
        : highlighted
            ? accent
            : oh.textPrimary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: oh.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: valueColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NudgeRow extends StatelessWidget {
  const _NudgeRow({
    required this.badge,
    required this.label,
    required this.accent,
    required this.onAccent,
    required this.prefix,
    required this.onNudge,
  });

  final String badge;
  final String label;
  final Color accent;
  final Color onAccent;
  final String prefix;
  final ValueChanged<int> onNudge;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    const steps = <({String keySuffix, String label, int deltaMs})>[
      (keySuffix: 'minus_1s', label: '-1s', deltaMs: -1000),
      (keySuffix: 'minus_100ms', label: '-100ms', deltaMs: -100),
      (keySuffix: 'plus_100ms', label: '+100ms', deltaMs: 100),
      (keySuffix: 'plus_1s', label: '+1s', deltaMs: 1000),
    ];

    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            badge,
            style: TextStyle(
              color: onAccent,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: oh.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          flex: 3,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < steps.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    InkWell(
                      key: ValueKey('cutter_${prefix}_${steps[i].keySuffix}'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => onNudge(steps[i].deltaMs),
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 40,
                        ),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: oh.surfaceCard,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: oh.borderHairline),
                        ),
                        child: Text(
                          Formatters.ltrIsolate(steps[i].label),
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FadeSliderRow extends StatelessWidget {
  const _FadeSliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueMs,
    required this.accent,
    required this.oh,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final int valueMs;
  final Color accent;
  final OHThemeColors oh;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final secondsLabel = '${(valueMs / 1000.0).toStringAsFixed(1)}s';
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: oh.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            key: sliderKey,
            value: valueMs.clamp(0, AudioCutterSheet.maxFadeMs).toDouble(),
            min: 0,
            max: AudioCutterSheet.maxFadeMs.toDouble(),
            divisions: 10,
            activeColor: accent,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            Formatters.ltrIsolate(secondsLabel),
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueMs > 0 ? accent : oh.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// Custom OLED waveform painter with shaded trim region and draggable A/B
/// handles.
class _AudioWaveformPainter extends CustomPainter {
  const _AudioWaveformPainter({
    required this.peaks,
    required this.startFraction,
    required this.endFraction,
    required this.accent,
    required this.onAccent,
    required this.dimmedColor,
    required this.gridColor,
    required this.invalidRange,
    required this.dangerColor,
  });

  final List<double> peaks;
  final double startFraction;
  final double endFraction;
  final Color accent;
  final Color onAccent;
  final Color dimmedColor;
  final Color gridColor;
  final bool invalidRange;
  final Color dangerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final activeColor = invalidRange ? dangerColor : accent;
    final startX = (startFraction * size.width).clamp(0.0, size.width);
    final endX = (endFraction * size.width).clamp(startX, size.width);
    final centerY = size.height / 2;

    // Subtle horizontal centerline
    final centerLinePaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(0, centerY),
      Offset(size.width, centerY),
      centerLinePaint,
    );

    // Highlighted trim region wash
    final trimRect = Rect.fromLTRB(startX, 8, endX, size.height - 8);
    final washPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(trimRect, const Radius.circular(8)),
      washPaint,
    );

    // Waveform amplitude bars
    final count = peaks.isEmpty ? 48 : peaks.length;
    final slotWidth = size.width / count;
    final barWidth = (slotWidth * 0.56).clamp(2.0, 5.0);
    final maxHalfHeight = (size.height - 28) / 2;

    final activeBarPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    final dimmedBarPaint = Paint()
      ..color = dimmedColor
      ..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final peak = peaks.isEmpty ? 0.35 : peaks[i].clamp(0.08, 1.0);
      final cx = (i + 0.5) * slotWidth;
      final halfH = (peak * maxHalfHeight).clamp(3.0, maxHalfHeight);
      final inRange = cx >= startX && cx <= endX;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cx - barWidth / 2,
          centerY - halfH,
          cx + barWidth / 2,
          centerY + halfH,
        ),
        Radius.circular(barWidth / 2),
      );
      canvas.drawRRect(rect, inRange ? activeBarPaint : dimmedBarPaint);
    }

    // Start (A) & End (B) handle rails + pill caps
    final railPaint = Paint()
      ..color = activeColor
      ..strokeWidth = 2.2;

    canvas.drawLine(
      Offset(startX, 4),
      Offset(startX, size.height - 4),
      railPaint,
    );
    canvas.drawLine(
      Offset(endX, 4),
      Offset(endX, size.height - 4),
      railPaint,
    );

    _drawHandlePill(canvas, startX, 11, 'A', activeColor, onAccent, size.width);
    _drawHandlePill(
      canvas,
      endX,
      size.height - 11,
      'B',
      activeColor,
      onAccent,
      size.width,
    );
  }

  void _drawHandlePill(
    Canvas canvas,
    double x,
    double y,
    String label,
    Color fillColor,
    Color textColor,
    double maxWidth,
  ) {
    const w = 20.0;
    const h = 18.0;
    final clampedX = x.clamp(w / 2, maxWidth - w / 2);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(clampedX, y), width: w, height: h),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, Paint()..color = fillColor);

    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(clampedX - painter.width / 2, y - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _AudioWaveformPainter oldDelegate) {
    return oldDelegate.startFraction != startFraction ||
        oldDelegate.endFraction != endFraction ||
        oldDelegate.accent != accent ||
        oldDelegate.invalidRange != invalidRange ||
        oldDelegate.peaks != peaks;
  }
}
