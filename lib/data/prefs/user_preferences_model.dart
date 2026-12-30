import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/config/player_gesture_config.dart';
import '../media/video_models.dart';

enum VaultStorageStatus {
  ok,
  degradedFallback,
  corruptedOrUnavailable,
}

class UserPreferences {
  const UserPreferences({
    this.skipBackwardSeconds = AppConstants.defaultSkipBackwardSeconds,
    this.skipForwardSeconds = AppConstants.defaultSkipForwardSeconds,
    this.holdSpeed = AppConstants.defaultHoldSpeed,
    this.smartRewindOnResume = true,
    this.hideShortClips = true,
    this.volumeBoostEnabled = true,
    this.forceSdr = false,
    this.accentPreset = AccentPreset.galaxyBlue,
    this.themeMode = AppThemeMode.amoled,
    this.customAccentHex,
    this.useDynamicColor = false,
    this.highContrastMode = false,
    this.defaultLibraryViewGrid = false,
    this.gridColumns = 2,
    this.layoutDensity = LayoutDensity.comfortable,
    this.thumbnailSize = ThumbnailSize.medium,
    this.showMetadataDuration = true,
    this.showMetadataSize = true,
    this.showMetadataResolution = true,
    this.showMetadataFolder = true,
    this.defaultLandingTab = 'home',
    this.navBarStyle = NavBarStyle.floatingPill,
    this.language = AppLanguage.english,
    this.actionBarButtons = PlayerActionButton.defaultOrder,
    this.subtitleFontSizeSp = 20.0,
    this.subtitleColorHex = 0xFFFFFFFF,
    this.subtitleBgOpacity = 0.55,
    this.audioSoundMode = AudioSoundMode.standard,
    this.skipSilenceEnabled = false,
    this.skipSilenceSensitivity = SkipSilenceSensitivity.balanced,
    this.skipSilenceMinDurationMs = 650,
    this.skipSilenceRetainedPauseMs = 200,
    this.skipSilenceSpeechPaddingMs = 150,
    this.skipSilenceMusicAware = true,
    this.nightVisualFilter = false,
    this.autoPlayNext = true,
    this.vaultPinHash,
    this.vaultFailedAttempts = 0,
    this.vaultLockedUntilMs = 0,
    this.vaultStorageError = false,
    this.vaultStorageStatus = VaultStorageStatus.ok,
    this.audioSectionEnabled = true,
    this.hasSeenOnboardingTips = false,
    this.sleepTimerFadeOut = true,
    this.lastSeenAppVersion = '',
    this.leftVerticalSwipe = PlayerGestureDefaults.leftVertical,
    this.rightVerticalSwipe = PlayerGestureDefaults.rightVertical,
    this.horizontalSwipe = PlayerGestureDefaults.horizontal,
    this.doubleTapSeekEnabled = PlayerGestureDefaults.doubleTapSeekEnabled,
    this.pinchZoomEnabled = PlayerGestureDefaults.pinchZoomEnabled,
    this.longPressSpeedEnabled = PlayerGestureDefaults.longPressSpeedEnabled,
    this.sortField = MediaSortField.dateAdded,
    this.sortDirection = SortDirection.desc,
    this.folderSortField = MediaSortField.name,
    this.folderSortDirection = SortDirection.asc,
    this.widgetMaxItems = 5,
    this.audioMinDurationSec = 0,
    this.autoCheckUpdatesOnStartup = true,
    this.gaplessPlaybackEnabled = true,
    this.crossfadeDurationSec = 0,
    this.defaultAudioSpeed = 1.0,
    this.audioPitch = 1.0,
    this.audioNormalizationMode = AudioNormalizationMode.off,
    this.replayGainPreampDb = 0.0,
    this.replayGainFallbackDb = -4.0,
    this.autoAnalyzeTrackLoudness = true,
    this.replayGainPreventClipping = true,
  });

  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final double holdSpeed;
  final bool smartRewindOnResume;
  final bool hideShortClips;
  final bool volumeBoostEnabled;
  final bool forceSdr;
  final AccentPreset accentPreset;
  final AppThemeMode themeMode;
  final int? customAccentHex;
  final bool useDynamicColor;
  final bool highContrastMode;
  final bool defaultLibraryViewGrid;
  final int gridColumns;
  final LayoutDensity layoutDensity;
  final ThumbnailSize thumbnailSize;
  final bool showMetadataDuration;
  final bool showMetadataSize;
  final bool showMetadataResolution;
  final bool showMetadataFolder;
  final String defaultLandingTab;
  final NavBarStyle navBarStyle;
  final AppLanguage language;
  final List<PlayerActionButton> actionBarButtons;
  final double subtitleFontSizeSp;
  final int subtitleColorHex;
  final double subtitleBgOpacity;
  final AudioSoundMode audioSoundMode;
  final bool skipSilenceEnabled;
  final SkipSilenceSensitivity skipSilenceSensitivity;
  final int skipSilenceMinDurationMs;
  final int skipSilenceRetainedPauseMs;
  final int skipSilenceSpeechPaddingMs;
  final bool skipSilenceMusicAware;
  final bool nightVisualFilter;
  final bool autoPlayNext;
  final String? vaultPinHash;
  final int vaultFailedAttempts;
  final int vaultLockedUntilMs;
  final bool vaultStorageError;
  final VaultStorageStatus vaultStorageStatus;
  final bool audioSectionEnabled;
  final bool hasSeenOnboardingTips;
  final bool sleepTimerFadeOut;
  final String lastSeenAppVersion;
  final VerticalSwipeAction leftVerticalSwipe;
  final VerticalSwipeAction rightVerticalSwipe;
  final HorizontalSwipeAction horizontalSwipe;
  final bool doubleTapSeekEnabled;
  final bool pinchZoomEnabled;
  final bool longPressSpeedEnabled;
  final MediaSortField sortField;
  final SortDirection sortDirection;
  final MediaSortField folderSortField;
  final SortDirection folderSortDirection;
  final int widgetMaxItems;
  final int audioMinDurationSec;
  final bool autoCheckUpdatesOnStartup;
  final bool gaplessPlaybackEnabled;
  final int crossfadeDurationSec;
  final double defaultAudioSpeed;
  final double audioPitch;
  final AudioNormalizationMode audioNormalizationMode;
  final double replayGainPreampDb;
  final double replayGainFallbackDb;
  final bool autoAnalyzeTrackLoudness;
  final bool replayGainPreventClipping;

  static const _sentinel = Object();

  MediaSortConfig get videoSortConfig =>
      MediaSortConfig(field: sortField, direction: sortDirection);

  MediaSortConfig get folderSortConfig =>
      MediaSortConfig(field: folderSortField, direction: folderSortDirection);

  SkipSilenceConfig get skipSilenceConfig => SkipSilenceConfig(
        enabled: skipSilenceEnabled,
        sensitivity: skipSilenceSensitivity,
        minSilenceMs: skipSilenceMinDurationMs,
        retainedPauseMs: skipSilenceRetainedPauseMs,
        speechPaddingMs: skipSilenceSpeechPaddingMs,
        musicAware: skipSilenceMusicAware,
      );

  bool get hasCustomGestures =>
      leftVerticalSwipe != PlayerGestureDefaults.leftVertical ||
      rightVerticalSwipe != PlayerGestureDefaults.rightVertical ||
      horizontalSwipe != PlayerGestureDefaults.horizontal ||
      doubleTapSeekEnabled != PlayerGestureDefaults.doubleTapSeekEnabled ||
      pinchZoomEnabled != PlayerGestureDefaults.pinchZoomEnabled ||
      longPressSpeedEnabled != PlayerGestureDefaults.longPressSpeedEnabled;

  UserPreferences copyWith({
    int? skipBackwardSeconds,
    int? skipForwardSeconds,
    double? holdSpeed,
    bool? smartRewindOnResume,
    bool? hideShortClips,
    bool? volumeBoostEnabled,
    bool? forceSdr,
    AccentPreset? accentPreset,
    AppThemeMode? themeMode,
    Object? customAccentHex = _sentinel,
    bool? useDynamicColor,
    bool? highContrastMode,
    bool? defaultLibraryViewGrid,
    int? gridColumns,
    LayoutDensity? layoutDensity,
    ThumbnailSize? thumbnailSize,
    bool? showMetadataDuration,
    bool? showMetadataSize,
    bool? showMetadataResolution,
    bool? showMetadataFolder,
    String? defaultLandingTab,
    NavBarStyle? navBarStyle,
    AppLanguage? language,
    List<PlayerActionButton>? actionBarButtons,
    double? subtitleFontSizeSp,
    int? subtitleColorHex,
    double? subtitleBgOpacity,
    AudioSoundMode? audioSoundMode,
    bool? skipSilenceEnabled,
    SkipSilenceSensitivity? skipSilenceSensitivity,
    int? skipSilenceMinDurationMs,
    int? skipSilenceRetainedPauseMs,
    int? skipSilenceSpeechPaddingMs,
    bool? skipSilenceMusicAware,
    bool? nightVisualFilter,
    bool? autoPlayNext,
    String? vaultPinHash,
    int? vaultFailedAttempts,
    int? vaultLockedUntilMs,
    bool? vaultStorageError,
    VaultStorageStatus? vaultStorageStatus,
    bool? audioSectionEnabled,
    bool? hasSeenOnboardingTips,
    bool? sleepTimerFadeOut,
    String? lastSeenAppVersion,
    VerticalSwipeAction? leftVerticalSwipe,
    VerticalSwipeAction? rightVerticalSwipe,
    HorizontalSwipeAction? horizontalSwipe,
    bool? doubleTapSeekEnabled,
    bool? pinchZoomEnabled,
    bool? longPressSpeedEnabled,
    MediaSortField? sortField,
    SortDirection? sortDirection,
    MediaSortField? folderSortField,
    SortDirection? folderSortDirection,
    int? widgetMaxItems,
    int? audioMinDurationSec,
    bool? autoCheckUpdatesOnStartup,
    bool? gaplessPlaybackEnabled,
    int? crossfadeDurationSec,
    double? defaultAudioSpeed,
    double? audioPitch,
    AudioNormalizationMode? audioNormalizationMode,
    double? replayGainPreampDb,
    double? replayGainFallbackDb,
    bool? autoAnalyzeTrackLoudness,
    bool? replayGainPreventClipping,
  }) {
    return UserPreferences(
      skipBackwardSeconds: skipBackwardSeconds ?? this.skipBackwardSeconds,
      skipForwardSeconds: skipForwardSeconds ?? this.skipForwardSeconds,
      holdSpeed: holdSpeed ?? this.holdSpeed,
      smartRewindOnResume: smartRewindOnResume ?? this.smartRewindOnResume,
      hideShortClips: hideShortClips ?? this.hideShortClips,
      volumeBoostEnabled: volumeBoostEnabled ?? this.volumeBoostEnabled,
      forceSdr: forceSdr ?? this.forceSdr,
      accentPreset: accentPreset ?? this.accentPreset,
      themeMode: themeMode ?? this.themeMode,
      customAccentHex: identical(customAccentHex, _sentinel)
          ? this.customAccentHex
          : customAccentHex as int?,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      highContrastMode: highContrastMode ?? this.highContrastMode,
      defaultLibraryViewGrid:
          defaultLibraryViewGrid ?? this.defaultLibraryViewGrid,
      gridColumns: gridColumns ?? this.gridColumns,
      layoutDensity: layoutDensity ?? this.layoutDensity,
      thumbnailSize: thumbnailSize ?? this.thumbnailSize,
      showMetadataDuration: showMetadataDuration ?? this.showMetadataDuration,
      showMetadataSize: showMetadataSize ?? this.showMetadataSize,
      showMetadataResolution:
          showMetadataResolution ?? this.showMetadataResolution,
      showMetadataFolder: showMetadataFolder ?? this.showMetadataFolder,
      defaultLandingTab: defaultLandingTab ?? this.defaultLandingTab,
      navBarStyle: navBarStyle ?? this.navBarStyle,
      language: language ?? this.language,
      actionBarButtons: actionBarButtons ?? this.actionBarButtons,
      subtitleFontSizeSp: subtitleFontSizeSp ?? this.subtitleFontSizeSp,
      subtitleColorHex: subtitleColorHex ?? this.subtitleColorHex,
      subtitleBgOpacity: subtitleBgOpacity ?? this.subtitleBgOpacity,
      audioSoundMode: audioSoundMode ?? this.audioSoundMode,
      skipSilenceEnabled: skipSilenceEnabled ?? this.skipSilenceEnabled,
      skipSilenceSensitivity:
          skipSilenceSensitivity ?? this.skipSilenceSensitivity,
      skipSilenceMinDurationMs:
          skipSilenceMinDurationMs ?? this.skipSilenceMinDurationMs,
      skipSilenceRetainedPauseMs:
          skipSilenceRetainedPauseMs ?? this.skipSilenceRetainedPauseMs,
      skipSilenceSpeechPaddingMs:
          skipSilenceSpeechPaddingMs ?? this.skipSilenceSpeechPaddingMs,
      skipSilenceMusicAware:
          skipSilenceMusicAware ?? this.skipSilenceMusicAware,
      nightVisualFilter: nightVisualFilter ?? this.nightVisualFilter,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
      vaultPinHash: vaultPinHash ?? this.vaultPinHash,
      vaultFailedAttempts: vaultFailedAttempts ?? this.vaultFailedAttempts,
      vaultLockedUntilMs: vaultLockedUntilMs ?? this.vaultLockedUntilMs,
      vaultStorageError: vaultStorageError ?? this.vaultStorageError,
      vaultStorageStatus: vaultStorageStatus ?? this.vaultStorageStatus,
      audioSectionEnabled: audioSectionEnabled ?? this.audioSectionEnabled,
      hasSeenOnboardingTips:
          hasSeenOnboardingTips ?? this.hasSeenOnboardingTips,
      sleepTimerFadeOut: sleepTimerFadeOut ?? this.sleepTimerFadeOut,
      lastSeenAppVersion: lastSeenAppVersion ?? this.lastSeenAppVersion,
      leftVerticalSwipe: leftVerticalSwipe ?? this.leftVerticalSwipe,
      rightVerticalSwipe: rightVerticalSwipe ?? this.rightVerticalSwipe,
      horizontalSwipe: horizontalSwipe ?? this.horizontalSwipe,
      doubleTapSeekEnabled:
          doubleTapSeekEnabled ?? this.doubleTapSeekEnabled,
      pinchZoomEnabled: pinchZoomEnabled ?? this.pinchZoomEnabled,
      longPressSpeedEnabled:
          longPressSpeedEnabled ?? this.longPressSpeedEnabled,
      sortField: sortField ?? this.sortField,
      sortDirection: sortDirection ?? this.sortDirection,
      folderSortField: folderSortField ?? this.folderSortField,
      folderSortDirection: folderSortDirection ?? this.folderSortDirection,
      widgetMaxItems: widgetMaxItems ?? this.widgetMaxItems,
      audioMinDurationSec: audioMinDurationSec ?? this.audioMinDurationSec,
      autoCheckUpdatesOnStartup:
          autoCheckUpdatesOnStartup ?? this.autoCheckUpdatesOnStartup,
      gaplessPlaybackEnabled:
          gaplessPlaybackEnabled ?? this.gaplessPlaybackEnabled,
      crossfadeDurationSec: crossfadeDurationSec ?? this.crossfadeDurationSec,
      defaultAudioSpeed: defaultAudioSpeed ?? this.defaultAudioSpeed,
      audioPitch: audioPitch ?? this.audioPitch,
      audioNormalizationMode:
          audioNormalizationMode ?? this.audioNormalizationMode,
      replayGainPreampDb: replayGainPreampDb ?? this.replayGainPreampDb,
      replayGainFallbackDb: replayGainFallbackDb ?? this.replayGainFallbackDb,
      autoAnalyzeTrackLoudness:
          autoAnalyzeTrackLoudness ?? this.autoAnalyzeTrackLoudness,
      replayGainPreventClipping:
          replayGainPreventClipping ?? this.replayGainPreventClipping,
    );
  }
}
