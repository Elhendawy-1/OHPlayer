import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/config/player_gesture_config.dart';
import '../../core/security/vault_pin_crypto.dart';
import '../media/video_models.dart';
import 'user_preferences_model.dart';

export '../../core/config/player_gesture_config.dart';
export '../db/oh_data_store.dart' show dataStoreProvider;
export 'user_preferences_model.dart';

class UserPreferencesRepository {
  UserPreferencesRepository({
    SharedPreferences? prefs,
    FlutterSecureStorage? secureStorage,
  })  : _injectedPrefs = prefs,
        _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final SharedPreferences? _injectedPrefs;
  final FlutterSecureStorage _secureStorage;

  static const _kSkipBackward = 'skip_backward_sec';
  static const _kSkipForward = 'skip_forward_sec';
  static const _kHoldSpeed = 'hold_speed';
  static const _kSmartRewind = 'smart_rewind';
  static const _kHideShortClips = 'hide_short_clips';
  static const _kVolumeBoost = 'volume_boost';
  static const _kForceSdr = 'force_sdr';
  static const _kAccentPreset = 'accent_preset';
  static const _kThemeMode = 'theme_mode';
  static const _kCustomAccentHex = 'custom_accent_hex';
  static const _kUseDynamicColor = 'use_dynamic_color';
  static const _kHighContrastMode = 'high_contrast_mode';
  static const _kDefaultLibraryViewGrid = 'default_library_view_grid';
  static const _kGridColumns = 'grid_columns';
  static const _kLayoutDensity = 'layout_density';
  static const _kThumbnailSize = 'thumbnail_size';
  static const _kShowMetadataDuration = 'show_metadata_duration';
  static const _kShowMetadataSize = 'show_metadata_size';
  static const _kShowMetadataResolution = 'show_metadata_resolution';
  static const _kShowMetadataFolder = 'show_metadata_folder';
  static const _kDefaultLandingTab = 'default_landing_tab';
  static const _kNavBarStyle = 'nav_bar_style';
  static const _kLanguage = 'app_language';
  static const _kActionBarOrder = 'action_bar_order';
  static const _kSubFontSize = 'sub_font_size';
  static const _kSubColorHex = 'sub_color_hex';
  static const _kSubBgOpacity = 'sub_bg_opacity';
  static const _kAudioSoundMode = 'audio_sound_mode';
  static const _kSkipSilence = 'skip_silence';
  static const _kSkipSilenceSensitivity = 'skip_silence_sensitivity';
  static const _kSkipSilenceMinDurationMs = 'skip_silence_min_duration_ms';
  static const _kSkipSilenceRetainedPauseMs = 'skip_silence_retained_pause_ms';
  static const _kSkipSilenceSpeechPaddingMs = 'skip_silence_speech_padding_ms';
  static const _kSkipSilenceMusicAware = 'skip_silence_music_aware';
  static const _kNightVisualFilter = 'night_visual_filter';
  static const _kAutoPlayNext = 'auto_play_next';
  static const _kVaultPinHash = 'oh_player_vault_pin_hash';
  static const _kVaultPinConfigured = 'oh_player_vault_pin_configured';
  static const _kVaultFailedAttempts = 'vault_failed_attempts';
  static const _kVaultLockedUntilMs = 'vault_locked_until_ms';
  static const _kVaultSecureStorageDegraded = 'vault_secure_storage_degraded';
  static const _kAudioSectionEnabled = 'audio_section_enabled';
  static const _kHasSeenTips = 'has_seen_onboarding_tips';
  static const _kSleepTimerFadeOut = 'sleep_timer_fade_out';
  static const _kLastSeenAppVersion = 'last_seen_app_version';
  static const _kLeftVerticalSwipe = 'gesture_left_vertical';
  static const _kRightVerticalSwipe = 'gesture_right_vertical';
  static const _kHorizontalSwipe = 'gesture_horizontal';
  static const _kDoubleTapSeekEnabled = 'gesture_double_tap_seek';
  static const _kPinchZoomEnabled = 'gesture_pinch_zoom';
  static const _kLongPressSpeedEnabled = 'gesture_long_press_speed';
  static const _kSortField = 'library_sort_field';
  static const _kSortDirection = 'library_sort_direction';
  static const _kFolderSortField = 'folder_sort_field';
  static const _kFolderSortDirection = 'folder_sort_direction';
  static const _kWidgetMaxItems = 'widget_max_items';
  static const _kAudioMinDurationSec = 'audio_min_duration_sec';
  static const _kAutoCheckUpdatesOnStartup = 'auto_check_updates_on_startup';
  static const _kGaplessPlaybackEnabled = 'audio_gapless_playback';
  static const _kCrossfadeDurationSec = 'audio_crossfade_duration_sec';
  static const _kDefaultAudioSpeed = 'audio_default_speed';
  static const _kAudioPitch = 'audio_pitch';
  static const _kAudioNormalizationMode = 'audio_normalization_mode';
  static const _kReplayGainPreampDb = 'audio_replaygain_preamp_db';
  static const _kReplayGainFallbackDb = 'audio_replaygain_fallback_db';
  static const _kAutoAnalyzeTrackLoudness = 'audio_auto_analyze_loudness';
  static const _kReplayGainPreventClipping = 'audio_replaygain_prevent_clipping';

  Future<SharedPreferences> get _prefs async =>
      _injectedPrefs ?? await SharedPreferences.getInstance();

  static int? _readInt(SharedPreferences p, String key) {
    try {
      return p.getInt(key);
    } on TypeError {
      return null;
    }
  }

  static double? _readDouble(SharedPreferences p, String key) {
    try {
      return p.getDouble(key);
    } on TypeError {
      return null;
    }
  }

  static bool? _readBool(SharedPreferences p, String key) {
    try {
      return p.getBool(key);
    } on TypeError {
      return null;
    }
  }

  static String? _readString(SharedPreferences p, String key) {
    try {
      return p.getString(key);
    } on TypeError {
      return null;
    }
  }

  Future<UserPreferences> load() async {
    final p = await _prefs;
    final configured = _readBool(p, _kVaultPinConfigured) ?? false;
    final degradedFlag = _readBool(p, _kVaultSecureStorageDegraded) ?? false;

    String? secureHash;
    var secureReadFailed = false;
    try {
      secureHash = await _secureStorage.read(key: _kVaultPinHash);
    } catch (_) {
      secureReadFailed = true;
    }

    String? pinHash;
    var vaultStorageStatus = VaultStorageStatus.ok;
    var vaultStorageError = false;

    if (secureHash != null && secureHash.isNotEmpty) {
      if (VaultPinCrypto.isValidStoredHashFormat(secureHash)) {
        pinHash = secureHash;
        if (p.containsKey(_kVaultPinHash)) {
          await p.remove(_kVaultPinHash);
        }
        if (degradedFlag) {
          await p.setBool(_kVaultSecureStorageDegraded, false);
        }
      } else {
        vaultStorageError = true;
        vaultStorageStatus = VaultStorageStatus.corruptedOrUnavailable;
      }
    } else {
      final fallbackHash = _readString(p, _kVaultPinHash);
      if (fallbackHash != null && fallbackHash.isNotEmpty) {
        if (VaultPinCrypto.isValidStoredHashFormat(fallbackHash)) {
          pinHash = fallbackHash;
          if (!secureReadFailed) {
            try {
              await _secureStorage.write(
                key: _kVaultPinHash,
                value: fallbackHash,
              );
              await p.remove(_kVaultPinHash);
              await p.setBool(_kVaultSecureStorageDegraded, false);
              vaultStorageStatus = VaultStorageStatus.ok;
            } catch (_) {
              await p.setBool(_kVaultSecureStorageDegraded, true);
              vaultStorageStatus = VaultStorageStatus.degradedFallback;
            }
          } else {
            vaultStorageStatus = VaultStorageStatus.degradedFallback;
          }
        } else {
          vaultStorageError = true;
          vaultStorageStatus = VaultStorageStatus.corruptedOrUnavailable;
        }
      } else if (configured) {
        vaultStorageError = true;
        vaultStorageStatus = VaultStorageStatus.corruptedOrUnavailable;
      } else if (degradedFlag) {
        vaultStorageStatus = VaultStorageStatus.degradedFallback;
      }
    }

    if (!configured && pinHash != null && pinHash.isNotEmpty) {
      await p.setBool(_kVaultPinConfigured, true);
    }

    final lockedUntilMs = _readInt(p, _kVaultLockedUntilMs) ?? 0;
    if (lockedUntilMs > 0) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final remaining = lockedUntilMs - now;
      if (remaining > 0) {
        VaultPinCrypto.armMonotonicLockout(
          durationMs: remaining.clamp(0, VaultPinCrypto.lockoutDurationMs),
        );
      }
    }

    final subColorStr = _readString(p, _kSubColorHex);
    return UserPreferences(
      skipBackwardSeconds: (_readInt(p, _kSkipBackward) ??
              AppConstants.defaultSkipBackwardSeconds)
          .clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
      skipForwardSeconds: (_readInt(p, _kSkipForward) ??
              AppConstants.defaultSkipForwardSeconds)
          .clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
      holdSpeed: (_readDouble(p, _kHoldSpeed) ?? AppConstants.defaultHoldSpeed)
          .clamp(1.25, 4.0),
      smartRewindOnResume: _readBool(p, _kSmartRewind) ?? true,
      hideShortClips: _readBool(p, _kHideShortClips) ?? true,
      volumeBoostEnabled: _readBool(p, _kVolumeBoost) ?? true,
      forceSdr: _readBool(p, _kForceSdr) ?? false,
      accentPreset: AccentPreset.fromKey(_readString(p, _kAccentPreset)),
      themeMode: AppThemeMode.fromKey(_readString(p, _kThemeMode)),
      customAccentHex: _readInt(p, _kCustomAccentHex),
      useDynamicColor: _readBool(p, _kUseDynamicColor) ?? false,
      highContrastMode: _readBool(p, _kHighContrastMode) ?? false,
      defaultLibraryViewGrid: _readBool(p, _kDefaultLibraryViewGrid) ?? false,
      gridColumns: (_readInt(p, _kGridColumns) ?? 2).clamp(2, 4),
      layoutDensity: LayoutDensity.fromKey(_readString(p, _kLayoutDensity)),
      thumbnailSize: ThumbnailSize.fromKey(_readString(p, _kThumbnailSize)),
      showMetadataDuration: _readBool(p, _kShowMetadataDuration) ?? true,
      showMetadataSize: _readBool(p, _kShowMetadataSize) ?? true,
      showMetadataResolution: _readBool(p, _kShowMetadataResolution) ?? true,
      showMetadataFolder: _readBool(p, _kShowMetadataFolder) ?? true,
      defaultLandingTab: _readString(p, _kDefaultLandingTab) ?? 'home',
      navBarStyle: NavBarStyle.fromKey(_readString(p, _kNavBarStyle)),
      language: AppLanguage.fromTag(_readString(p, _kLanguage)),
      actionBarButtons:
          PlayerActionButton.deserialize(_readString(p, _kActionBarOrder)),
      subtitleFontSizeSp:
          (_readDouble(p, _kSubFontSize) ?? 20.0).clamp(14.0, 36.0),
      subtitleColorHex:
          (subColorStr != null ? int.tryParse(subColorStr, radix: 16) : null) ??
              0xFFFFFFFF,
      subtitleBgOpacity:
          (_readDouble(p, _kSubBgOpacity) ?? 0.55).clamp(0.0, 0.85),
      audioSoundMode: AudioSoundMode.fromKey(_readString(p, _kAudioSoundMode)),
      skipSilenceEnabled: _readBool(p, _kSkipSilence) ?? false,
      skipSilenceSensitivity: SkipSilenceSensitivity.fromKey(
        _readString(p, _kSkipSilenceSensitivity),
      ),
      skipSilenceMinDurationMs:
          (_readInt(p, _kSkipSilenceMinDurationMs) ?? 650).clamp(250, 3000),
      skipSilenceRetainedPauseMs:
          (_readInt(p, _kSkipSilenceRetainedPauseMs) ?? 200).clamp(0, 1000),
      skipSilenceSpeechPaddingMs:
          (_readInt(p, _kSkipSilenceSpeechPaddingMs) ?? 150).clamp(0, 500),
      skipSilenceMusicAware: _readBool(p, _kSkipSilenceMusicAware) ?? true,
      nightVisualFilter: _readBool(p, _kNightVisualFilter) ?? false,
      autoPlayNext: _readBool(p, _kAutoPlayNext) ?? true,
      vaultPinHash: pinHash,
      vaultFailedAttempts: _readInt(p, _kVaultFailedAttempts) ?? 0,
      vaultLockedUntilMs: lockedUntilMs,
      vaultStorageError: vaultStorageError,
      vaultStorageStatus: vaultStorageStatus,
      audioSectionEnabled: _readBool(p, _kAudioSectionEnabled) ?? true,
      hasSeenOnboardingTips: _readBool(p, _kHasSeenTips) ?? false,
      sleepTimerFadeOut: _readBool(p, _kSleepTimerFadeOut) ?? true,
      lastSeenAppVersion: _readString(p, _kLastSeenAppVersion) ?? '',
      leftVerticalSwipe: VerticalSwipeAction.fromKey(
        _readString(p, _kLeftVerticalSwipe),
        fallback: PlayerGestureDefaults.leftVertical,
      ),
      rightVerticalSwipe: VerticalSwipeAction.fromKey(
        _readString(p, _kRightVerticalSwipe),
        fallback: PlayerGestureDefaults.rightVertical,
      ),
      horizontalSwipe: HorizontalSwipeAction.fromKey(
        _readString(p, _kHorizontalSwipe),
        fallback: PlayerGestureDefaults.horizontal,
      ),
      doubleTapSeekEnabled: _readBool(p, _kDoubleTapSeekEnabled) ??
          PlayerGestureDefaults.doubleTapSeekEnabled,
      pinchZoomEnabled: _readBool(p, _kPinchZoomEnabled) ??
          PlayerGestureDefaults.pinchZoomEnabled,
      longPressSpeedEnabled: _readBool(p, _kLongPressSpeedEnabled) ??
          PlayerGestureDefaults.longPressSpeedEnabled,
      sortField: MediaSortField.fromKey(
        _readString(p, _kSortField),
        fallback: MediaSortField.dateAdded,
      ),
      sortDirection: SortDirection.fromKey(
        _readString(p, _kSortDirection),
        fallback: SortDirection.desc,
      ),
      folderSortField: MediaSortField.fromKey(
        _readString(p, _kFolderSortField),
        fallback: MediaSortField.name,
      ),
      folderSortDirection: SortDirection.fromKey(
        _readString(p, _kFolderSortDirection),
        fallback: SortDirection.asc,
      ),
      widgetMaxItems: (_readInt(p, _kWidgetMaxItems) ?? 5).clamp(1, 10),
      audioMinDurationSec:
          (_readInt(p, _kAudioMinDurationSec) ?? 0).clamp(0, 3600),
      autoCheckUpdatesOnStartup:
          _readBool(p, _kAutoCheckUpdatesOnStartup) ?? true,
      gaplessPlaybackEnabled:
          _readBool(p, _kGaplessPlaybackEnabled) ?? true,
      crossfadeDurationSec:
          (_readInt(p, _kCrossfadeDurationSec) ?? 0).clamp(0, 12),
      defaultAudioSpeed:
          (_readDouble(p, _kDefaultAudioSpeed) ?? 1.0).clamp(0.25, 3.0),
      audioPitch: (_readDouble(p, _kAudioPitch) ?? 1.0).clamp(0.5, 2.0),
      audioNormalizationMode: AudioNormalizationMode.fromKey(
        _readString(p, _kAudioNormalizationMode),
      ),
      replayGainPreampDb:
          (_readDouble(p, _kReplayGainPreampDb) ?? 0.0).clamp(-15.0, 15.0),
      replayGainFallbackDb:
          (_readDouble(p, _kReplayGainFallbackDb) ?? -4.0).clamp(-15.0, 6.0),
      autoAnalyzeTrackLoudness:
          _readBool(p, _kAutoAnalyzeTrackLoudness) ?? true,
      replayGainPreventClipping:
          _readBool(p, _kReplayGainPreventClipping) ?? true,
    );
  }

  Future<void> setSkipBackwardSeconds(int seconds) async {
    final p = await _prefs;
    await p.setInt(
      _kSkipBackward,
      seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
    );
  }

  Future<void> setSkipForwardSeconds(int seconds) async {
    final p = await _prefs;
    await p.setInt(
      _kSkipForward,
      seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
    );
  }

  Future<void> setHoldSpeed(double speed) async {
    final p = await _prefs;
    await p.setDouble(_kHoldSpeed, speed.clamp(1.25, 4.0));
  }

  Future<void> setAccentPreset(AccentPreset preset) async {
    final p = await _prefs;
    await p.setString(_kAccentPreset, preset.key);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    final p = await _prefs;
    await p.setString(_kThemeMode, mode.key);
  }

  Future<void> setCustomAccentHex(int? hex) async {
    final p = await _prefs;
    if (hex == null) {
      await p.remove(_kCustomAccentHex);
    } else {
      await p.setInt(_kCustomAccentHex, hex);
    }
  }

  Future<void> setUseDynamicColor(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kUseDynamicColor, enabled);
  }

  Future<void> setHighContrastMode(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kHighContrastMode, enabled);
  }

  Future<void> setDefaultLibraryViewGrid(bool isGrid) async {
    final p = await _prefs;
    await p.setBool(_kDefaultLibraryViewGrid, isGrid);
  }

  Future<void> setGridColumns(int columns) async {
    final p = await _prefs;
    await p.setInt(_kGridColumns, columns.clamp(2, 4));
  }

  Future<void> setLayoutDensity(LayoutDensity density) async {
    final p = await _prefs;
    await p.setString(_kLayoutDensity, density.key);
  }

  Future<void> setThumbnailSize(ThumbnailSize size) async {
    final p = await _prefs;
    await p.setString(_kThumbnailSize, size.key);
  }

  Future<void> setShowMetadataDuration(bool show) async {
    final p = await _prefs;
    await p.setBool(_kShowMetadataDuration, show);
  }

  Future<void> setShowMetadataSize(bool show) async {
    final p = await _prefs;
    await p.setBool(_kShowMetadataSize, show);
  }

  Future<void> setShowMetadataResolution(bool show) async {
    final p = await _prefs;
    await p.setBool(_kShowMetadataResolution, show);
  }

  Future<void> setShowMetadataFolder(bool show) async {
    final p = await _prefs;
    await p.setBool(_kShowMetadataFolder, show);
  }

  Future<void> setDefaultLandingTab(String tab) async {
    final p = await _prefs;
    await p.setString(_kDefaultLandingTab, tab);
  }

  Future<void> setNavBarStyle(NavBarStyle style) async {
    final p = await _prefs;
    await p.setString(_kNavBarStyle, style.key);
  }

  Future<void> setSkipSilenceSensitivity(
    SkipSilenceSensitivity sensitivity,
  ) async {
    final p = await _prefs;
    await p.setString(_kSkipSilenceSensitivity, sensitivity.key);
  }

  Future<void> setSkipSilenceMinDurationMs(int ms) async {
    final p = await _prefs;
    await p.setInt(_kSkipSilenceMinDurationMs, ms.clamp(250, 3000));
  }

  Future<void> setSkipSilenceRetainedPauseMs(int ms) async {
    final p = await _prefs;
    await p.setInt(_kSkipSilenceRetainedPauseMs, ms.clamp(0, 1000));
  }

  Future<void> setSkipSilenceSpeechPaddingMs(int ms) async {
    final p = await _prefs;
    await p.setInt(_kSkipSilenceSpeechPaddingMs, ms.clamp(0, 500));
  }

  Future<void> setSkipSilenceMusicAware(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kSkipSilenceMusicAware, enabled);
  }

  Future<void> resetSkipSilenceDefaults() async {
    final p = await _prefs;
    await p.setBool(_kSkipSilence, false);
    await p.setString(
      _kSkipSilenceSensitivity,
      SkipSilenceSensitivity.balanced.key,
    );
    await p.setInt(_kSkipSilenceMinDurationMs, 650);
    await p.setInt(_kSkipSilenceRetainedPauseMs, 200);
    await p.setInt(_kSkipSilenceSpeechPaddingMs, 150);
    await p.setBool(_kSkipSilenceMusicAware, true);
  }

  Future<void> resetAppearanceDefaults() async {
    final p = await _prefs;
    await p.setString(_kThemeMode, AppThemeMode.amoled.key);
    await p.setString(_kAccentPreset, AccentPreset.galaxyBlue.key);
    await p.remove(_kCustomAccentHex);
    await p.setBool(_kUseDynamicColor, false);
    await p.setBool(_kHighContrastMode, false);
  }

  Future<void> resetLayoutDefaults() async {
    final p = await _prefs;
    await p.setBool(_kDefaultLibraryViewGrid, false);
    await p.setInt(_kGridColumns, 2);
    await p.setString(_kLayoutDensity, LayoutDensity.comfortable.key);
    await p.setString(_kThumbnailSize, ThumbnailSize.medium.key);
    await p.setBool(_kShowMetadataDuration, true);
    await p.setBool(_kShowMetadataSize, true);
    await p.setBool(_kShowMetadataResolution, true);
    await p.setBool(_kShowMetadataFolder, true);
    await p.setString(_kDefaultLandingTab, 'home');
    await p.setString(_kNavBarStyle, NavBarStyle.floatingPill.key);
  }

  Future<void> setLanguage(AppLanguage language) async {
    final p = await _prefs;
    await p.setString(_kLanguage, language.tag);
  }

  Future<void> setHasSeenOnboardingTips(bool seen) async {
    final p = await _prefs;
    await p.setBool(_kHasSeenTips, seen);
  }

  Future<void> setForceSdr(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kForceSdr, enabled);
  }

  Future<void> setHideShortClips(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kHideShortClips, enabled);
  }

  Future<void> setVolumeBoostEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kVolumeBoost, enabled);
  }

  Future<void> setActionBarButtons(List<PlayerActionButton> buttons) async {
    final p = await _prefs;
    await p.setString(
      _kActionBarOrder,
      PlayerActionButton.serialize(buttons),
    );
  }

  Future<void> setSubtitleStyle({
    required double fontSizeSp,
    required int colorHex,
    required double bgOpacity,
  }) async {
    final p = await _prefs;
    await p.setDouble(_kSubFontSize, fontSizeSp.clamp(14.0, 36.0));
    await p.setString(_kSubColorHex, colorHex.toRadixString(16));
    await p.setDouble(_kSubBgOpacity, bgOpacity.clamp(0.0, 0.85));
  }

  Future<void> setAudioSoundMode(AudioSoundMode mode) async {
    final p = await _prefs;
    await p.setString(_kAudioSoundMode, mode.key);
  }

  Future<void> setSkipSilenceEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kSkipSilence, enabled);
  }

  Future<void> setNightVisualFilter(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kNightVisualFilter, enabled);
  }

  Future<void> setAutoPlayNext(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kAutoPlayNext, enabled);
  }

  Future<void> setSmartRewindOnResume(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kSmartRewind, enabled);
  }

  Future<void> setAudioSectionEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kAudioSectionEnabled, enabled);
  }

  Future<void> setSleepTimerFadeOut(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kSleepTimerFadeOut, enabled);
  }

  Future<void> setLastSeenAppVersion(String version) async {
    final p = await _prefs;
    await p.setString(_kLastSeenAppVersion, version);
  }

  Future<void> setLeftVerticalSwipe(VerticalSwipeAction action) async {
    final p = await _prefs;
    await p.setString(_kLeftVerticalSwipe, action.key);
  }

  Future<void> setRightVerticalSwipe(VerticalSwipeAction action) async {
    final p = await _prefs;
    await p.setString(_kRightVerticalSwipe, action.key);
  }

  Future<void> setHorizontalSwipe(HorizontalSwipeAction action) async {
    final p = await _prefs;
    await p.setString(_kHorizontalSwipe, action.key);
  }

  Future<void> setDoubleTapSeekEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kDoubleTapSeekEnabled, enabled);
  }

  Future<void> setPinchZoomEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kPinchZoomEnabled, enabled);
  }

  Future<void> setLongPressSpeedEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kLongPressSpeedEnabled, enabled);
  }

  Future<void> setSortField(MediaSortField field) async {
    final p = await _prefs;
    await p.setString(_kSortField, field.key);
  }

  Future<void> setSortDirection(SortDirection direction) async {
    final p = await _prefs;
    await p.setString(_kSortDirection, direction.key);
  }

  Future<void> setSortConfig(MediaSortConfig config) async {
    final p = await _prefs;
    await p.setString(_kSortField, config.field.key);
    await p.setString(_kSortDirection, config.direction.key);
  }

  Future<void> setFolderSortField(MediaSortField field) async {
    final p = await _prefs;
    await p.setString(_kFolderSortField, field.key);
  }

  Future<void> setFolderSortDirection(SortDirection direction) async {
    final p = await _prefs;
    await p.setString(_kFolderSortDirection, direction.key);
  }

  Future<void> setFolderSortConfig(MediaSortConfig config) async {
    final p = await _prefs;
    await p.setString(_kFolderSortField, config.field.key);
    await p.setString(_kFolderSortDirection, config.direction.key);
  }

  Future<void> setWidgetMaxItems(int maxItems) async {
    final p = await _prefs;
    await p.setInt(_kWidgetMaxItems, maxItems.clamp(1, 10));
  }

  Future<void> setAudioMinDurationSec(int seconds) async {
    final p = await _prefs;
    await p.setInt(_kAudioMinDurationSec, seconds.clamp(0, 3600));
  }

  Future<void> setAutoCheckUpdatesOnStartup(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kAutoCheckUpdatesOnStartup, enabled);
  }

  Future<void> setGaplessPlaybackEnabled(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kGaplessPlaybackEnabled, enabled);
  }

  Future<void> setCrossfadeDurationSec(int seconds) async {
    final p = await _prefs;
    await p.setInt(_kCrossfadeDurationSec, seconds.clamp(0, 12));
  }

  Future<void> setDefaultAudioSpeed(double speed) async {
    final p = await _prefs;
    await p.setDouble(_kDefaultAudioSpeed, speed.clamp(0.25, 3.0));
  }

  Future<void> setAudioPitch(double pitch) async {
    final p = await _prefs;
    await p.setDouble(_kAudioPitch, pitch.clamp(0.5, 2.0));
  }

  Future<void> setAudioNormalizationMode(AudioNormalizationMode mode) async {
    final p = await _prefs;
    await p.setString(_kAudioNormalizationMode, mode.key);
  }

  Future<void> setReplayGainPreampDb(double db) async {
    final p = await _prefs;
    await p.setDouble(_kReplayGainPreampDb, db.clamp(-15.0, 15.0));
  }

  Future<void> setReplayGainFallbackDb(double db) async {
    final p = await _prefs;
    await p.setDouble(_kReplayGainFallbackDb, db.clamp(-15.0, 6.0));
  }

  Future<void> setAutoAnalyzeTrackLoudness(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kAutoAnalyzeTrackLoudness, enabled);
  }

  Future<void> setReplayGainPreventClipping(bool enabled) async {
    final p = await _prefs;
    await p.setBool(_kReplayGainPreventClipping, enabled);
  }

  Future<void> resetGestureSettings() async {
    final p = await _prefs;
    await p.setString(
      _kLeftVerticalSwipe,
      PlayerGestureDefaults.leftVertical.key,
    );
    await p.setString(
      _kRightVerticalSwipe,
      PlayerGestureDefaults.rightVertical.key,
    );
    await p.setString(
      _kHorizontalSwipe,
      PlayerGestureDefaults.horizontal.key,
    );
    await p.setBool(
      _kDoubleTapSeekEnabled,
      PlayerGestureDefaults.doubleTapSeekEnabled,
    );
    await p.setBool(
      _kPinchZoomEnabled,
      PlayerGestureDefaults.pinchZoomEnabled,
    );
    await p.setBool(
      _kLongPressSpeedEnabled,
      PlayerGestureDefaults.longPressSpeedEnabled,
    );
  }

  Future<({String hash, VaultStorageStatus status})> setVaultPinWithStatus(
    String pin,
  ) async {
    final hashed = await VaultPinCrypto.hashPin(pin);
    final p = await _prefs;
    VaultStorageStatus status;
    try {
      await _secureStorage.write(key: _kVaultPinHash, value: hashed);
      await p.remove(_kVaultPinHash);
      await p.setBool(_kVaultSecureStorageDegraded, false);
      status = VaultStorageStatus.ok;
    } catch (_) {
      await p.setString(_kVaultPinHash, hashed);
      await p.setBool(_kVaultSecureStorageDegraded, true);
      status = VaultStorageStatus.degradedFallback;
    }
    await p.setBool(_kVaultPinConfigured, true);
    await resetVaultLockout();
    return (hash: hashed, status: status);
  }

  Future<String> setVaultPin(String pin) async {
    final result = await setVaultPinWithStatus(pin);
    return result.hash;
  }

  Future<void> recordVaultFailure(int attempts, int lockedUntilMs) async {
    final p = await _prefs;
    await p.setInt(_kVaultFailedAttempts, attempts);
    await p.setInt(_kVaultLockedUntilMs, lockedUntilMs);
    if (lockedUntilMs > 0) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final remaining = lockedUntilMs - now;
      if (remaining > 0) {
        VaultPinCrypto.armMonotonicLockout(
          durationMs: remaining.clamp(0, VaultPinCrypto.lockoutDurationMs),
        );
      }
    }
  }

  Future<void> resetVaultLockout() async {
    final p = await _prefs;
    await p.setInt(_kVaultFailedAttempts, 0);
    await p.setInt(_kVaultLockedUntilMs, 0);
    VaultPinCrypto.clearMonotonicLockout();
  }
}

final preferencesRepositoryProvider = Provider<UserPreferencesRepository>((ref) {
  return UserPreferencesRepository();
});

class UserPreferencesNotifier extends AsyncNotifier<UserPreferences> {
  Future<void> _writeQueue = Future<void>.value();

  @override
  Future<UserPreferences> build() async {
    return ref.read(preferencesRepositoryProvider).load();
  }

  UserPreferencesRepository get _repo =>
      ref.read(preferencesRepositoryProvider);

  /// Serializes persistence + state updates so concurrent calls never clobber
  /// each other on cold startup or rapid UI taps.
  Future<void> _update(
    Future<void> Function(UserPreferencesRepository repo) persist,
    UserPreferences Function(UserPreferences current) apply,
  ) {
    final next = _writeQueue.then((_) async {
      await persist(_repo);
      if (!ref.mounted) return;
      final current = state.value ?? await future;
      if (!ref.mounted) return;
      state = AsyncData(apply(current));
    });
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> setLanguage(AppLanguage language) => _update(
        (r) => r.setLanguage(language),
        (c) => c.copyWith(language: language),
      );

  Future<void> setAccentPreset(AccentPreset preset) => _update(
        (r) => r.setAccentPreset(preset),
        (c) => c.copyWith(accentPreset: preset),
      );

  Future<void> setThemeMode(AppThemeMode mode) => _update(
        (r) => r.setThemeMode(mode),
        (c) => c.copyWith(themeMode: mode),
      );

  Future<void> setCustomAccentHex(int? hex) => _update(
        (r) => r.setCustomAccentHex(hex),
        (c) => c.copyWith(customAccentHex: hex),
      );

  Future<void> setUseDynamicColor(bool enabled) => _update(
        (r) => r.setUseDynamicColor(enabled),
        (c) => c.copyWith(useDynamicColor: enabled),
      );

  Future<void> setHighContrastMode(bool enabled) => _update(
        (r) => r.setHighContrastMode(enabled),
        (c) => c.copyWith(highContrastMode: enabled),
      );

  Future<void> setDefaultLibraryViewGrid(bool isGrid) => _update(
        (r) => r.setDefaultLibraryViewGrid(isGrid),
        (c) => c.copyWith(defaultLibraryViewGrid: isGrid),
      );

  Future<void> setGridColumns(int columns) {
    final safe = columns.clamp(2, 4);
    return _update(
      (r) => r.setGridColumns(safe),
      (c) => c.copyWith(gridColumns: safe),
    );
  }

  Future<void> setLayoutDensity(LayoutDensity density) => _update(
        (r) => r.setLayoutDensity(density),
        (c) => c.copyWith(layoutDensity: density),
      );

  Future<void> setThumbnailSize(ThumbnailSize size) => _update(
        (r) => r.setThumbnailSize(size),
        (c) => c.copyWith(thumbnailSize: size),
      );

  Future<void> setShowMetadataDuration(bool show) => _update(
        (r) => r.setShowMetadataDuration(show),
        (c) => c.copyWith(showMetadataDuration: show),
      );

  Future<void> setShowMetadataSize(bool show) => _update(
        (r) => r.setShowMetadataSize(show),
        (c) => c.copyWith(showMetadataSize: show),
      );

  Future<void> setShowMetadataResolution(bool show) => _update(
        (r) => r.setShowMetadataResolution(show),
        (c) => c.copyWith(showMetadataResolution: show),
      );

  Future<void> setShowMetadataFolder(bool show) => _update(
        (r) => r.setShowMetadataFolder(show),
        (c) => c.copyWith(showMetadataFolder: show),
      );

  Future<void> setDefaultLandingTab(String tab) => _update(
        (r) => r.setDefaultLandingTab(tab),
        (c) => c.copyWith(defaultLandingTab: tab),
      );

  Future<void> setNavBarStyle(NavBarStyle style) => _update(
        (r) => r.setNavBarStyle(style),
        (c) => c.copyWith(navBarStyle: style),
      );

  Future<void> setSkipSilenceSensitivity(SkipSilenceSensitivity sensitivity) =>
      _update(
        (r) => r.setSkipSilenceSensitivity(sensitivity),
        (c) => c.copyWith(skipSilenceSensitivity: sensitivity),
      );

  Future<void> setSkipSilenceMinDurationMs(int ms) {
    final safe = ms.clamp(250, 3000);
    return _update(
      (r) => r.setSkipSilenceMinDurationMs(safe),
      (c) => c.copyWith(skipSilenceMinDurationMs: safe),
    );
  }

  Future<void> setSkipSilenceRetainedPauseMs(int ms) {
    final safe = ms.clamp(0, 1000);
    return _update(
      (r) => r.setSkipSilenceRetainedPauseMs(safe),
      (c) => c.copyWith(skipSilenceRetainedPauseMs: safe),
    );
  }

  Future<void> setSkipSilenceSpeechPaddingMs(int ms) {
    final safe = ms.clamp(0, 500);
    return _update(
      (r) => r.setSkipSilenceSpeechPaddingMs(safe),
      (c) => c.copyWith(skipSilenceSpeechPaddingMs: safe),
    );
  }

  Future<void> setSkipSilenceMusicAware(bool enabled) => _update(
        (r) => r.setSkipSilenceMusicAware(enabled),
        (c) => c.copyWith(skipSilenceMusicAware: enabled),
      );

  Future<void> resetSkipSilenceDefaults() => _update(
        (r) => r.resetSkipSilenceDefaults(),
        (c) => c.copyWith(
          skipSilenceEnabled: false,
          skipSilenceSensitivity: SkipSilenceSensitivity.balanced,
          skipSilenceMinDurationMs: 650,
          skipSilenceRetainedPauseMs: 200,
          skipSilenceSpeechPaddingMs: 150,
          skipSilenceMusicAware: true,
        ),
      );

  Future<void> resetAppearanceDefaults() => _update(
        (r) => r.resetAppearanceDefaults(),
        (c) => c.copyWith(
          themeMode: AppThemeMode.amoled,
          accentPreset: AccentPreset.galaxyBlue,
          customAccentHex: null,
          useDynamicColor: false,
          highContrastMode: false,
        ),
      );

  Future<void> resetLayoutDefaults() => _update(
        (r) => r.resetLayoutDefaults(),
        (c) => c.copyWith(
          defaultLibraryViewGrid: false,
          gridColumns: 2,
          layoutDensity: LayoutDensity.comfortable,
          thumbnailSize: ThumbnailSize.medium,
          showMetadataDuration: true,
          showMetadataSize: true,
          showMetadataResolution: true,
          showMetadataFolder: true,
          defaultLandingTab: 'home',
          navBarStyle: NavBarStyle.floatingPill,
        ),
      );

  Future<void> setSkipBackwardSeconds(int seconds) {
    final safe =
        seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds);
    return _update(
      (r) => r.setSkipBackwardSeconds(safe),
      (c) => c.copyWith(skipBackwardSeconds: safe),
    );
  }

  Future<void> setSkipForwardSeconds(int seconds) {
    final safe =
        seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds);
    return _update(
      (r) => r.setSkipForwardSeconds(safe),
      (c) => c.copyWith(skipForwardSeconds: safe),
    );
  }

  Future<void> setHoldSpeed(double speed) {
    final safe = speed.clamp(1.25, 4.0);
    return _update(
      (r) => r.setHoldSpeed(safe),
      (c) => c.copyWith(holdSpeed: safe),
    );
  }

  Future<void> setForceSdr(bool enabled) => _update(
        (r) => r.setForceSdr(enabled),
        (c) => c.copyWith(forceSdr: enabled),
      );

  Future<void> setHideShortClips(bool enabled) => _update(
        (r) => r.setHideShortClips(enabled),
        (c) => c.copyWith(hideShortClips: enabled),
      );

  Future<void> setVolumeBoostEnabled(bool enabled) => _update(
        (r) => r.setVolumeBoostEnabled(enabled),
        (c) => c.copyWith(volumeBoostEnabled: enabled),
      );

  Future<void> setActionBarButtons(List<PlayerActionButton> buttons) {
    final normalized =
        PlayerActionButton.deserialize(PlayerActionButton.serialize(buttons));
    return _update(
      (r) => r.setActionBarButtons(normalized),
      (c) => c.copyWith(actionBarButtons: normalized),
    );
  }

  Future<void> setSubtitleStyle({
    required double fontSizeSp,
    required int colorHex,
    required double bgOpacity,
  }) {
    final safeSize = fontSizeSp.clamp(14.0, 36.0);
    final safeOpacity = bgOpacity.clamp(0.0, 0.85);
    return _update(
      (r) => r.setSubtitleStyle(
        fontSizeSp: safeSize,
        colorHex: colorHex,
        bgOpacity: safeOpacity,
      ),
      (c) => c.copyWith(
        subtitleFontSizeSp: safeSize,
        subtitleColorHex: colorHex,
        subtitleBgOpacity: safeOpacity,
      ),
    );
  }

  Future<void> setAudioSoundMode(AudioSoundMode mode) => _update(
        (r) => r.setAudioSoundMode(mode),
        (c) => c.copyWith(audioSoundMode: mode),
      );

  Future<void> setSkipSilenceEnabled(bool enabled) => _update(
        (r) => r.setSkipSilenceEnabled(enabled),
        (c) => c.copyWith(skipSilenceEnabled: enabled),
      );

  Future<void> setNightVisualFilter(bool enabled) => _update(
        (r) => r.setNightVisualFilter(enabled),
        (c) => c.copyWith(nightVisualFilter: enabled),
      );

  Future<void> setAutoPlayNext(bool enabled) => _update(
        (r) => r.setAutoPlayNext(enabled),
        (c) => c.copyWith(autoPlayNext: enabled),
      );

  Future<void> setSmartRewindOnResume(bool enabled) => _update(
        (r) => r.setSmartRewindOnResume(enabled),
        (c) => c.copyWith(smartRewindOnResume: enabled),
      );

  Future<void> setHasSeenOnboardingTips(bool seen) => _update(
        (r) => r.setHasSeenOnboardingTips(seen),
        (c) => c.copyWith(hasSeenOnboardingTips: seen),
      );

  Future<void> setAudioSectionEnabled(bool enabled) => _update(
        (r) => r.setAudioSectionEnabled(enabled),
        (c) => c.copyWith(audioSectionEnabled: enabled),
      );

  Future<void> setSleepTimerFadeOut(bool enabled) => _update(
        (r) => r.setSleepTimerFadeOut(enabled),
        (c) => c.copyWith(sleepTimerFadeOut: enabled),
      );

  Future<void> setLastSeenAppVersion(String version) => _update(
        (r) => r.setLastSeenAppVersion(version),
        (c) => c.copyWith(lastSeenAppVersion: version),
      );

  Future<void> setLeftVerticalSwipe(VerticalSwipeAction action) => _update(
        (r) => r.setLeftVerticalSwipe(action),
        (c) => c.copyWith(leftVerticalSwipe: action),
      );

  Future<void> setRightVerticalSwipe(VerticalSwipeAction action) => _update(
        (r) => r.setRightVerticalSwipe(action),
        (c) => c.copyWith(rightVerticalSwipe: action),
      );

  Future<void> swapVerticalSwipeSides() {
    final next = _writeQueue.then((_) async {
      if (!ref.mounted) return;
      final current = state.value ?? await future;
      final newLeft = current.rightVerticalSwipe;
      final newRight = current.leftVerticalSwipe;
      await _repo.setLeftVerticalSwipe(newLeft);
      await _repo.setRightVerticalSwipe(newRight);
      if (!ref.mounted) return;
      state = AsyncData(
        current.copyWith(
          leftVerticalSwipe: newLeft,
          rightVerticalSwipe: newRight,
        ),
      );
    });
    _writeQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> setHorizontalSwipe(HorizontalSwipeAction action) => _update(
        (r) => r.setHorizontalSwipe(action),
        (c) => c.copyWith(horizontalSwipe: action),
      );

  Future<void> setDoubleTapSeekEnabled(bool enabled) => _update(
        (r) => r.setDoubleTapSeekEnabled(enabled),
        (c) => c.copyWith(doubleTapSeekEnabled: enabled),
      );

  Future<void> setPinchZoomEnabled(bool enabled) => _update(
        (r) => r.setPinchZoomEnabled(enabled),
        (c) => c.copyWith(pinchZoomEnabled: enabled),
      );

  Future<void> setLongPressSpeedEnabled(bool enabled) => _update(
        (r) => r.setLongPressSpeedEnabled(enabled),
        (c) => c.copyWith(longPressSpeedEnabled: enabled),
      );

  Future<void> setSortField(MediaSortField field) => _update(
        (r) => r.setSortField(field),
        (c) => c.copyWith(sortField: field),
      );

  Future<void> setSortDirection(SortDirection direction) => _update(
        (r) => r.setSortDirection(direction),
        (c) => c.copyWith(sortDirection: direction),
      );

  Future<void> setSortConfig(MediaSortConfig config) => _update(
        (r) => r.setSortConfig(config),
        (c) => c.copyWith(
          sortField: config.field,
          sortDirection: config.direction,
        ),
      );

  Future<void> setFolderSortField(MediaSortField field) => _update(
        (r) => r.setFolderSortField(field),
        (c) => c.copyWith(folderSortField: field),
      );

  Future<void> setFolderSortDirection(SortDirection direction) => _update(
        (r) => r.setFolderSortDirection(direction),
        (c) => c.copyWith(folderSortDirection: direction),
      );

  Future<void> setFolderSortConfig(MediaSortConfig config) => _update(
        (r) => r.setFolderSortConfig(config),
        (c) => c.copyWith(
          folderSortField: config.field,
          folderSortDirection: config.direction,
        ),
      );

  Future<void> setWidgetMaxItems(int maxItems) {
    final safe = maxItems.clamp(1, 10);
    return _update(
      (r) => r.setWidgetMaxItems(safe),
      (c) => c.copyWith(widgetMaxItems: safe),
    );
  }

  Future<void> setAudioMinDurationSec(int seconds) {
    final safe = seconds.clamp(0, 3600);
    return _update(
      (r) => r.setAudioMinDurationSec(safe),
      (c) => c.copyWith(audioMinDurationSec: safe),
    );
  }

  Future<void> setAutoCheckUpdatesOnStartup(bool enabled) => _update(
        (r) => r.setAutoCheckUpdatesOnStartup(enabled),
        (c) => c.copyWith(autoCheckUpdatesOnStartup: enabled),
      );

  Future<void> setGaplessPlaybackEnabled(bool enabled) => _update(
        (r) => r.setGaplessPlaybackEnabled(enabled),
        (c) => c.copyWith(gaplessPlaybackEnabled: enabled),
      );

  Future<void> setCrossfadeDurationSec(int seconds) {
    final safe = seconds.clamp(0, 12);
    return _update(
      (r) => r.setCrossfadeDurationSec(safe),
      (c) => c.copyWith(crossfadeDurationSec: safe),
    );
  }

  Future<void> setDefaultAudioSpeed(double speed) {
    final safe = speed.clamp(0.25, 3.0);
    return _update(
      (r) => r.setDefaultAudioSpeed(safe),
      (c) => c.copyWith(defaultAudioSpeed: safe),
    );
  }

  Future<void> setAudioPitch(double pitch) {
    final safe = pitch.clamp(0.5, 2.0);
    return _update(
      (r) => r.setAudioPitch(safe),
      (c) => c.copyWith(audioPitch: safe),
    );
  }

  Future<void> setAudioNormalizationMode(AudioNormalizationMode mode) =>
      _update(
        (r) => r.setAudioNormalizationMode(mode),
        (c) => c.copyWith(audioNormalizationMode: mode),
      );

  Future<void> setReplayGainPreampDb(double db) {
    final safe = db.clamp(-15.0, 15.0);
    return _update(
      (r) => r.setReplayGainPreampDb(safe),
      (c) => c.copyWith(replayGainPreampDb: safe),
    );
  }

  Future<void> setReplayGainFallbackDb(double db) {
    final safe = db.clamp(-15.0, 6.0);
    return _update(
      (r) => r.setReplayGainFallbackDb(safe),
      (c) => c.copyWith(replayGainFallbackDb: safe),
    );
  }

  Future<void> setAutoAnalyzeTrackLoudness(bool enabled) => _update(
        (r) => r.setAutoAnalyzeTrackLoudness(enabled),
        (c) => c.copyWith(autoAnalyzeTrackLoudness: enabled),
      );

  Future<void> setReplayGainPreventClipping(bool enabled) => _update(
        (r) => r.setReplayGainPreventClipping(enabled),
        (c) => c.copyWith(replayGainPreventClipping: enabled),
      );

  Future<void> resetGestureSettings() => _update(
        (r) => r.resetGestureSettings(),
        (c) => c.copyWith(
          leftVerticalSwipe: PlayerGestureDefaults.leftVertical,
          rightVerticalSwipe: PlayerGestureDefaults.rightVertical,
          horizontalSwipe: PlayerGestureDefaults.horizontal,
          doubleTapSeekEnabled: PlayerGestureDefaults.doubleTapSeekEnabled,
          pinchZoomEnabled: PlayerGestureDefaults.pinchZoomEnabled,
          longPressSpeedEnabled: PlayerGestureDefaults.longPressSpeedEnabled,
        ),
      );

  Future<void> setVaultPin(String pin) {
    late ({String hash, VaultStorageStatus status}) result;
    return _update(
      (r) async {
        result = await r.setVaultPinWithStatus(pin);
      },
      (c) => c.copyWith(
        vaultPinHash: result.hash,
        vaultFailedAttempts: 0,
        vaultLockedUntilMs: 0,
        vaultStorageError: false,
        vaultStorageStatus: result.status,
      ),
    );
  }

  Future<void> recordVaultFailure(int attempts, int lockedUntilMs) => _update(
        (r) => r.recordVaultFailure(attempts, lockedUntilMs),
        (c) => c.copyWith(
          vaultFailedAttempts: attempts,
          vaultLockedUntilMs: lockedUntilMs,
        ),
      );

  Future<void> resetVaultLockout() => _update(
        (r) => r.resetVaultLockout(),
        (c) => c.copyWith(
          vaultFailedAttempts: 0,
          vaultLockedUntilMs: 0,
        ),
      );
}

final userPreferencesProvider =
    AsyncNotifierProvider<UserPreferencesNotifier, UserPreferences>(
  UserPreferencesNotifier.new,
);
