import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/config/player_action_config.dart';
import '../../core/security/vault_pin_crypto.dart';
import '../db/in_memory_oh_store.dart';
import '../db/oh_data_store.dart';
import '../db/oh_database.dart';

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
    this.language = AppLanguage.english,
    this.actionBarButtons = PlayerActionButton.defaultOrder,
    this.subtitleFontSizeSp = 20.0,
    this.subtitleColorHex = 0xFFFFFFFF,
    this.subtitleBgOpacity = 0.55,
    this.audioSoundMode = AudioSoundMode.standard,
    this.skipSilenceEnabled = false,
    this.nightVisualFilter = false,
    this.autoPlayNext = true,
    this.vaultPinHash,
    this.vaultFailedAttempts = 0,
    this.vaultLockedUntilMs = 0,
    this.vaultStorageError = false,
    this.audioSectionEnabled = false,
    this.hasSeenOnboardingTips = false,
    this.sleepTimerFadeOut = true,
  });

  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final double holdSpeed;
  final bool smartRewindOnResume;
  final bool hideShortClips;
  final bool volumeBoostEnabled;
  final bool forceSdr;
  final AccentPreset accentPreset;
  final AppLanguage language;
  final List<PlayerActionButton> actionBarButtons;
  final double subtitleFontSizeSp;
  final int subtitleColorHex;
  final double subtitleBgOpacity;
  final AudioSoundMode audioSoundMode;
  final bool skipSilenceEnabled;
  final bool nightVisualFilter;
  final bool autoPlayNext;
  final String? vaultPinHash;
  final int vaultFailedAttempts;
  final int vaultLockedUntilMs;
  final bool vaultStorageError;
  final bool audioSectionEnabled;
  final bool hasSeenOnboardingTips;
  final bool sleepTimerFadeOut;

  UserPreferences copyWith({
    int? skipBackwardSeconds,
    int? skipForwardSeconds,
    double? holdSpeed,
    bool? smartRewindOnResume,
    bool? hideShortClips,
    bool? volumeBoostEnabled,
    bool? forceSdr,
    AccentPreset? accentPreset,
    AppLanguage? language,
    List<PlayerActionButton>? actionBarButtons,
    double? subtitleFontSizeSp,
    int? subtitleColorHex,
    double? subtitleBgOpacity,
    AudioSoundMode? audioSoundMode,
    bool? skipSilenceEnabled,
    bool? nightVisualFilter,
    bool? autoPlayNext,
    String? vaultPinHash,
    bool clearVaultPinHash = false,
    int? vaultFailedAttempts,
    int? vaultLockedUntilMs,
    bool? vaultStorageError,
    bool? audioSectionEnabled,
    bool? hasSeenOnboardingTips,
    bool? sleepTimerFadeOut,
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
      language: language ?? this.language,
      actionBarButtons: actionBarButtons ?? this.actionBarButtons,
      subtitleFontSizeSp: subtitleFontSizeSp ?? this.subtitleFontSizeSp,
      subtitleColorHex: subtitleColorHex ?? this.subtitleColorHex,
      subtitleBgOpacity: subtitleBgOpacity ?? this.subtitleBgOpacity,
      audioSoundMode: audioSoundMode ?? this.audioSoundMode,
      skipSilenceEnabled: skipSilenceEnabled ?? this.skipSilenceEnabled,
      nightVisualFilter: nightVisualFilter ?? this.nightVisualFilter,
      autoPlayNext: autoPlayNext ?? this.autoPlayNext,
      vaultPinHash:
          clearVaultPinHash ? null : (vaultPinHash ?? this.vaultPinHash),
      vaultFailedAttempts: vaultFailedAttempts ?? this.vaultFailedAttempts,
      vaultLockedUntilMs: vaultLockedUntilMs ?? this.vaultLockedUntilMs,
      vaultStorageError: vaultStorageError ?? this.vaultStorageError,
      audioSectionEnabled: audioSectionEnabled ?? this.audioSectionEnabled,
      hasSeenOnboardingTips:
          hasSeenOnboardingTips ?? this.hasSeenOnboardingTips,
      sleepTimerFadeOut: sleepTimerFadeOut ?? this.sleepTimerFadeOut,
    );
  }
}

class UserPreferencesRepository {
  UserPreferencesRepository({
    SharedPreferences? prefs,
    FlutterSecureStorage? secureStorage,
  })  : _injectedPrefs = prefs,
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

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

  Future<SharedPreferences> get _prefs async =>
      _injectedPrefs ?? await SharedPreferences.getInstance();

  Future<UserPreferences> load() async {
    final p = await _prefs;
    final configured = p.getBool(_kVaultPinConfigured) ?? false;
    final prefsEmptyBeforeLoad = p.getKeys().isEmpty;
    String? pinHash;
    try {
      pinHash = await _secureStorage.read(key: _kVaultPinHash);
    } catch (_) {}
    if (pinHash == null || pinHash.isEmpty) {
      pinHash = p.getString(_kVaultPinHash);
    }
    // Clear stale iOS Keychain carryover after clean uninstall/reinstall.
    if (!configured &&
        prefsEmptyBeforeLoad &&
        pinHash != null &&
        pinHash.isNotEmpty) {
      try {
        await _secureStorage.delete(key: _kVaultPinHash);
      } catch (_) {}
      pinHash = null;
    } else if (!configured && pinHash != null && pinHash.isNotEmpty) {
      await p.setBool(_kVaultPinConfigured, true);
    }
    final vaultStorageError =
        configured && (pinHash == null || pinHash.isEmpty);
    final subColorStr = p.getString(_kSubColorHex);
    return UserPreferences(
      skipBackwardSeconds: (p.getInt(_kSkipBackward) ??
              AppConstants.defaultSkipBackwardSeconds)
          .clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
      skipForwardSeconds:
          (p.getInt(_kSkipForward) ?? AppConstants.defaultSkipForwardSeconds)
              .clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds),
      holdSpeed: (p.getDouble(_kHoldSpeed) ?? AppConstants.defaultHoldSpeed)
          .clamp(1.25, 4.0),
      smartRewindOnResume: p.getBool(_kSmartRewind) ?? true,
      hideShortClips: p.getBool(_kHideShortClips) ?? true,
      volumeBoostEnabled: p.getBool(_kVolumeBoost) ?? true,
      forceSdr: p.getBool(_kForceSdr) ?? false,
      accentPreset: AccentPreset.fromKey(p.getString(_kAccentPreset)),
      language: AppLanguage.fromTag(p.getString(_kLanguage)),
      actionBarButtons:
          PlayerActionButton.deserialize(p.getString(_kActionBarOrder)),
      subtitleFontSizeSp:
          (p.getDouble(_kSubFontSize) ?? 20.0).clamp(14.0, 36.0),
      subtitleColorHex:
          (subColorStr != null ? int.tryParse(subColorStr, radix: 16) : null) ??
              0xFFFFFFFF,
      subtitleBgOpacity:
          (p.getDouble(_kSubBgOpacity) ?? 0.55).clamp(0.0, 0.85),
      audioSoundMode: AudioSoundMode.fromKey(p.getString(_kAudioSoundMode)),
      skipSilenceEnabled: p.getBool(_kSkipSilence) ?? false,
      nightVisualFilter: p.getBool(_kNightVisualFilter) ?? false,
      autoPlayNext: p.getBool(_kAutoPlayNext) ?? true,
      vaultPinHash: pinHash,
      vaultFailedAttempts: p.getInt(_kVaultFailedAttempts) ?? 0,
      vaultLockedUntilMs: p.getInt(_kVaultLockedUntilMs) ?? 0,
      vaultStorageError: vaultStorageError,
      audioSectionEnabled: p.getBool(_kAudioSectionEnabled) ?? false,
      hasSeenOnboardingTips: p.getBool(_kHasSeenTips) ?? false,
      sleepTimerFadeOut: p.getBool(_kSleepTimerFadeOut) ?? true,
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

final dataStoreProvider = Provider<OHDataStore>((ref) {
  final store = kIsWeb ? InMemoryOHStore() : OHDatabase();
  ref.onDispose(store.close);
  return store;
});

final preferencesRepositoryProvider = Provider<UserPreferencesRepository>((ref) {
  return UserPreferencesRepository();
});

class UserPreferencesNotifier extends AsyncNotifier<UserPreferences> {
  @override
  Future<UserPreferences> build() async {
    return ref.read(preferencesRepositoryProvider).load();
  }

  UserPreferencesRepository get _repo =>
      ref.read(preferencesRepositoryProvider);

  Future<UserPreferences> _currentPrefs() async =>
      state.value ?? await future;

  Future<void> setLanguage(AppLanguage language) async {
    await _repo.setLanguage(language);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(language: language));
  }

  Future<void> setAccentPreset(AccentPreset preset) async {
    await _repo.setAccentPreset(preset);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(accentPreset: preset));
  }

  Future<void> setSkipBackwardSeconds(int seconds) async {
    final safe =
        seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds);
    await _repo.setSkipBackwardSeconds(safe);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(skipBackwardSeconds: safe));
  }

  Future<void> setSkipForwardSeconds(int seconds) async {
    final safe =
        seconds.clamp(AppConstants.minSkipSeconds, AppConstants.maxSkipSeconds);
    await _repo.setSkipForwardSeconds(safe);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(skipForwardSeconds: safe));
  }

  Future<void> setHoldSpeed(double speed) async {
    final safe = speed.clamp(1.25, 4.0);
    await _repo.setHoldSpeed(safe);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(holdSpeed: safe));
  }

  Future<void> setForceSdr(bool enabled) async {
    await _repo.setForceSdr(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(forceSdr: enabled));
  }

  Future<void> setHideShortClips(bool enabled) async {
    await _repo.setHideShortClips(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(hideShortClips: enabled));
  }

  Future<void> setVolumeBoostEnabled(bool enabled) async {
    await _repo.setVolumeBoostEnabled(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(volumeBoostEnabled: enabled));
  }

  Future<void> setActionBarButtons(List<PlayerActionButton> buttons) async {
    await _repo.setActionBarButtons(buttons);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(actionBarButtons: buttons));
  }

  Future<void> setSubtitleStyle({
    required double fontSizeSp,
    required int colorHex,
    required double bgOpacity,
  }) async {
    final safeSize = fontSizeSp.clamp(14.0, 36.0);
    final safeOpacity = bgOpacity.clamp(0.0, 0.85);
    await _repo.setSubtitleStyle(
      fontSizeSp: safeSize,
      colorHex: colorHex,
      bgOpacity: safeOpacity,
    );
    final current = await _currentPrefs();
    state = AsyncData(
      current.copyWith(
        subtitleFontSizeSp: safeSize,
        subtitleColorHex: colorHex,
        subtitleBgOpacity: safeOpacity,
      ),
    );
  }

  Future<void> setAudioSoundMode(AudioSoundMode mode) async {
    await _repo.setAudioSoundMode(mode);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(audioSoundMode: mode));
  }

  Future<void> setSkipSilenceEnabled(bool enabled) async {
    await _repo.setSkipSilenceEnabled(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(skipSilenceEnabled: enabled));
  }

  Future<void> setNightVisualFilter(bool enabled) async {
    await _repo.setNightVisualFilter(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(nightVisualFilter: enabled));
  }

  Future<void> setAutoPlayNext(bool enabled) async {
    await _repo.setAutoPlayNext(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(autoPlayNext: enabled));
  }

  Future<void> setSmartRewindOnResume(bool enabled) async {
    await _repo.setSmartRewindOnResume(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(smartRewindOnResume: enabled));
  }

  Future<void> setHasSeenOnboardingTips(bool seen) async {
    await _repo.setHasSeenOnboardingTips(seen);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(hasSeenOnboardingTips: seen));
  }

  Future<void> setAudioSectionEnabled(bool enabled) async {
    await _repo.setAudioSectionEnabled(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(audioSectionEnabled: enabled));
  }

  Future<void> setSleepTimerFadeOut(bool enabled) async {
    await _repo.setSleepTimerFadeOut(enabled);
    final current = await _currentPrefs();
    state = AsyncData(current.copyWith(sleepTimerFadeOut: enabled));
  }

  Future<void> setVaultPin(String pin) async {
    final hash = await _repo.setVaultPin(pin);
    final current = await _currentPrefs();
    state = AsyncData(
      current.copyWith(
        vaultPinHash: hash,
        vaultFailedAttempts: 0,
        vaultLockedUntilMs: 0,
        vaultStorageError: false,
      ),
    );
  }

  Future<void> recordVaultFailure(int attempts, int lockedUntilMs) async {
    await _repo.recordVaultFailure(attempts, lockedUntilMs);
    final current = await _currentPrefs();
    state = AsyncData(
      current.copyWith(
        vaultFailedAttempts: attempts,
        vaultLockedUntilMs: lockedUntilMs,
      ),
    );
  }

  Future<void> resetVaultLockout() async {
    await _repo.resetVaultLockout();
    final current = await _currentPrefs();
    state = AsyncData(
      current.copyWith(
        vaultFailedAttempts: 0,
        vaultLockedUntilMs: 0,
      ),
    );
  }
}

final userPreferencesProvider =
    AsyncNotifierProvider<UserPreferencesNotifier, UserPreferences>(
  UserPreferencesNotifier.new,
);
