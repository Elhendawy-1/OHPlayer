import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/config/player_gesture_config.dart';
import '../../core/security/vault_pin_crypto.dart';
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
  static const _kLanguage = 'app_language';
  static const _kActionBarOrder = 'action_bar_order';
  static const _kSubFontSize = 'sub_font_size';
  static const _kSubColorHex = 'sub_color_hex';
  static const _kSubBgOpacity = 'sub_bg_opacity';
  static const _kAudioSoundMode = 'audio_sound_mode';
  static const _kSkipSilence = 'skip_silence';
  static const _kNightVisualFilter = 'night_visual_filter';
  static const _kAutoPlayNext = 'auto_play_next';
  static const _kVaultPinHash = 'oh_player_vault_pin_hash';
  static const _kVaultPinConfigured = 'oh_player_vault_pin_configured';
  static const _kVaultFailedAttempts = 'vault_failed_attempts';
  static const _kVaultLockedUntilMs = 'vault_locked_until_ms';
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
    String? pinHash;
    try {
      pinHash = await _secureStorage.read(key: _kVaultPinHash);
    } catch (_) {}
    if (pinHash == null || pinHash.isEmpty) {
      pinHash = _readString(p, _kVaultPinHash);
    }
    if (!configured && pinHash != null && pinHash.isNotEmpty) {
      await p.setBool(_kVaultPinConfigured, true);
    }
    final vaultStorageError =
        configured && (pinHash == null || pinHash.isEmpty);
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
      nightVisualFilter: _readBool(p, _kNightVisualFilter) ?? false,
      autoPlayNext: _readBool(p, _kAutoPlayNext) ?? true,
      vaultPinHash: pinHash,
      vaultFailedAttempts: _readInt(p, _kVaultFailedAttempts) ?? 0,
      vaultLockedUntilMs: _readInt(p, _kVaultLockedUntilMs) ?? 0,
      vaultStorageError: vaultStorageError,
      audioSectionEnabled: _readBool(p, _kAudioSectionEnabled) ?? false,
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

  Future<String> setVaultPin(String pin) async {
    final hashed = await VaultPinCrypto.hashPin(pin);
    final p = await _prefs;
    try {
      await _secureStorage.write(key: _kVaultPinHash, value: hashed);
      await p.remove(_kVaultPinHash);
    } catch (_) {
      await p.setString(_kVaultPinHash, hashed);
    }
    await p.setBool(_kVaultPinConfigured, true);
    await resetVaultLockout();
    return hashed;
  }

  Future<void> recordVaultFailure(int attempts, int lockedUntilMs) async {
    final p = await _prefs;
    await p.setInt(_kVaultFailedAttempts, attempts);
    await p.setInt(_kVaultLockedUntilMs, lockedUntilMs);
  }

  Future<void> resetVaultLockout() async {
    final p = await _prefs;
    await p.setInt(_kVaultFailedAttempts, 0);
    await p.setInt(_kVaultLockedUntilMs, 0);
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

  Future<void> setLanguage(AppLanguage language) =>
      _update((r) => r.setLanguage(language), (c) => c.copyWith(language: language));

  Future<void> setAccentPreset(AccentPreset preset) =>
      _update((r) => r.setAccentPreset(preset), (c) => c.copyWith(accentPreset: preset));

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

  Future<void> setForceSdr(bool enabled) =>
      _update((r) => r.setForceSdr(enabled), (c) => c.copyWith(forceSdr: enabled));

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
    late String hash;
    return _update(
      (r) async {
        hash = await r.setVaultPin(pin);
      },
      (c) => c.copyWith(
        vaultPinHash: hash,
        vaultFailedAttempts: 0,
        vaultLockedUntilMs: 0,
        vaultStorageError: false,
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
