import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/security/vault_pin_crypto.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/prefs/user_preferences.dart';
import '../../l10n/app_localizations.dart';

class PrivateVaultScreen extends ConsumerStatefulWidget {
  const PrivateVaultScreen({
    super.key,
    required this.entries,
    required this.onPlayEntry,
    required this.onRemoveEntry,
    required this.onBack,
  });

  final List<VaultEntry> entries;
  final ValueChanged<VaultEntry> onPlayEntry;
  final ValueChanged<String> onRemoveEntry;
  final VoidCallback onBack;

  @override
  ConsumerState<PrivateVaultScreen> createState() => _PrivateVaultScreenState();
}

class _PrivateVaultScreenState extends ConsumerState<PrivateVaultScreen>
    with WidgetsBindingObserver {
  final TextEditingController _pinCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  bool _isUnlocked = false;
  bool _biometricsAvailable = false;
  bool _hasFaceId = false;
  bool _isVerifyingPin = false;
  bool _showPinError = false;
  Timer? _lockoutTimer;
  late final OHPlatformBridge _bridge;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bridge = ref.read(platformBridgeProvider);
    _bridge.acquireSecureScreen('private_vault');
    _checkBiometrics();
  }

  void _syncLockoutTimer(bool lockedOut) {
    if (lockedOut && _lockoutTimer == null) {
      _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!lockedOut && _lockoutTimer != null) {
      _lockoutTimer?.cancel();
      _lockoutTimer = null;
    }
  }

  Future<void> _checkBiometrics() async {
    if (kIsWeb) return;
    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      final canCheck = await auth.canCheckBiometrics;
      var hasFace = false;
      if (supported && canCheck) {
        final types = await auth.getAvailableBiometrics();
        hasFace = types.contains(BiometricType.face);
      }
      if (mounted) {
        setState(() {
          _biometricsAvailable = supported && canCheck;
          _hasFaceId = hasFace;
        });
      }
    } catch (_) {}
  }

  Future<void> _promptBiometrics() async {
    if (kIsWeb || _isVerifyingPin) return;
    final prefs = ref.read(userPreferencesProvider).value;
    if (prefs != null && VaultPinCrypto.isLockedOut(prefs.vaultLockedUntilMs)) {
      return;
    }
    try {
      final l10n = AppLocalizations.of(context)!;
      final ok = await LocalAuthentication().authenticate(
        localizedReason: l10n.vaultTitle,
        biometricOnly: true,
      );
      if (ok && mounted) {
        setState(() {
          _isUnlocked = true;
          _showPinError = false;
        });
        await ref.read(userPreferencesProvider.notifier).resetVaultLockout();
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.hidden) &&
        _isUnlocked &&
        mounted) {
      setState(() => _isUnlocked = false);
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _lockoutTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    _bridge.releaseSecureScreen('private_vault');
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final prefsAsync = ref.watch(userPreferencesProvider);
    final prefs = prefsAsync.value ?? const UserPreferences();
    final notifier = ref.read(userPreferencesProvider.notifier);
    final savedHash = prefs.vaultPinHash;
    final lockedOut = VaultPinCrypto.isLockedOut(prefs.vaultLockedUntilMs);
    final remainingSec =
        VaultPinCrypto.remainingLockoutSeconds(prefs.vaultLockedUntilMs);
    final isFailClosedLocked = prefsAsync.hasError ||
        prefs.vaultStorageError ||
        (widget.entries.isNotEmpty && (savedHash == null || savedHash.isEmpty));
    _syncLockoutTimer(lockedOut);

    return ColoredBox(
      color: OHPalette.trueBlack,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: widget.onBack,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: OHPalette.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.vaultTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_isUnlocked) ...[
                    IconButton(
                      tooltip: l10n.vaultChangePin,
                      onPressed: () =>
                          _showChangePinDialog(context, l10n, accent, notifier),
                      icon: const Icon(
                        Icons.vpn_key_rounded,
                        color: OHPalette.textSecondary,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.vaultLockNow,
                      onPressed: () => setState(() => _isUnlocked = false),
                      icon: Icon(Icons.lock_rounded, color: accent),
                    ),
                  ],
                ],
              ),
            ),

            // Body
            Expanded(
              child: prefsAsync.isLoading && !prefsAsync.hasValue
                  ? const Center(child: CircularProgressIndicator())
                  : isFailClosedLocked
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_rounded,
                                  color: accent,
                                  size: 40,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  l10n.vaultTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      ref.invalidate(userPreferencesProvider),
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: Text(l10n.retryBtn),
                                ),
                              ],
                            ),
                          ),
                        )
                      : savedHash == null || savedHash.isEmpty
                          ? _buildPinSetup(l10n, accent, notifier)
                          : !_isUnlocked
                              ? _buildUnlock(
                                  l10n,
                                  accent,
                                  savedHash,
                                  prefs.vaultFailedAttempts,
                                  lockedOut,
                                  remainingSec,
                                  notifier,
                                )
                              : _buildVaultList(l10n, accent),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinSetup(
    AppLocalizations l10n,
    Color accent,
    UserPreferencesNotifier notifier,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 110),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.lock_rounded, color: accent, size: 34),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.vaultTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.vaultSubtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: OHPalette.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _pinCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: OHPalette.textPrimary),
                  decoration: InputDecoration(
                    labelText: l10n.vaultUnlockPin,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: OHPalette.textPrimary),
                  decoration: InputDecoration(
                    labelText: l10n.vaultConfirmPin,
                    counterText: '',
                    errorText: _showPinError ? l10n.vaultPinMismatch : null,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OHPalette.pureWhite,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isVerifyingPin
                        ? null
                        : () async {
                            final p1 = _pinCtrl.text.trim();
                            final p2 = _confirmCtrl.text.trim();
                            if (p1.length == 4 &&
                                RegExp(r'^\d{4}$').hasMatch(p1) &&
                                p1 == p2) {
                              setState(() => _isVerifyingPin = true);
                              try {
                                await notifier.setVaultPin(p1);
                                _pinCtrl.clear();
                                _confirmCtrl.clear();
                                if (mounted) {
                                  setState(() {
                                    _showPinError = false;
                                    _isUnlocked = true;
                                  });
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _isVerifyingPin = false);
                                }
                              }
                            } else {
                              setState(() => _showPinError = true);
                            }
                          },
                    child: Text(
                      l10n.vaultSetupBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnlock(
    AppLocalizations l10n,
    Color accent,
    String savedHash,
    int failedAttempts,
    bool lockedOut,
    int remainingSec,
    UserPreferencesNotifier notifier,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 110),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.lock_rounded, color: accent, size: 34),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.vaultTitle,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.vaultSubtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: OHPalette.textSecondary),
          ),
          const SizedBox(height: 18),
          if (_biometricsAvailable) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: OHPalette.pureWhite,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: (lockedOut || _isVerifyingPin) ? null : _promptBiometrics,
                icon: Icon(
                  defaultTargetPlatform == TargetPlatform.iOS && _hasFaceId
                      ? Icons.face_rounded
                      : Icons.fingerprint_rounded,
                ),
                label: Text(
                  defaultTargetPlatform == TargetPlatform.iOS
                      ? (_hasFaceId
                          ? l10n.vaultUnlockFaceId
                          : l10n.vaultUnlockTouchId)
                      : l10n.vaultUnlockBiometric,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: OHPalette.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _pinCtrl,
                  enabled: !lockedOut && !_isVerifyingPin,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: OHPalette.textPrimary),
                  decoration: InputDecoration(
                    labelText: l10n.vaultUnlockPin,
                    counterText: '',
                    errorText: lockedOut
                        ? l10n.vaultLockedOut(remainingSec)
                        : (_showPinError ? l10n.vaultWrongPin : null),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OHPalette.pureWhite,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: (lockedOut || _isVerifyingPin)
                        ? null
                        : () async {
                            setState(() => _isVerifyingPin = true);
                            try {
                              final ok = await VaultPinCrypto.verifyPin(
                                _pinCtrl.text.trim(),
                                savedHash,
                              );
                              if (ok) {
                                await notifier.resetVaultLockout();
                                _pinCtrl.clear();
                                if (mounted) {
                                  setState(() {
                                    _showPinError = false;
                                    _isUnlocked = true;
                                  });
                                }
                              } else {
                                final next = VaultPinCrypto.computeNextLockout(
                                  failedAttempts,
                                );
                                await notifier.recordVaultFailure(
                                  next.attempts,
                                  next.lockedUntilMs,
                                );
                                if (mounted) {
                                  setState(() => _showPinError = true);
                                }
                              }
                            } finally {
                              if (mounted) {
                                setState(() => _isVerifyingPin = false);
                              }
                            }
                          },
                    icon: const Icon(Icons.lock_open_rounded, size: 18),
                    label: Text(
                      l10n.applyBtn,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVaultList(AppLocalizations l10n, Color accent) {
    if (widget.entries.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: OHPalette.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: OHPalette.borderHairline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_open_rounded, color: accent, size: 32),
              const SizedBox(height: 10),
              Text(
                l10n.vaultEmpty,
                style: const TextStyle(color: OHPalette.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      itemCount: widget.entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final entry = widget.entries[idx];
        return Material(
          color: OHPalette.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: OHPalette.borderHairline),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => widget.onPlayEntry(entry),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.play_arrow_rounded, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          Formatters.ltrIsolate(
                            Formatters.formatDurationMs(entry.durationMs),
                          ),
                          style: const TextStyle(
                            color: OHPalette.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.vaultRestoreToLibrary,
                    onPressed: () => widget.onRemoveEntry(entry.contentUri),
                    icon: const Icon(
                      Icons.lock_open_rounded,
                      color: OHPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showChangePinDialog(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    UserPreferencesNotifier notifier,
  ) {
    final p1 = TextEditingController();
    final p2 = TextEditingController();
    String? errorText;
    var isSaving = false;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: OHPalette.surfaceCard,
          title: Text(
            l10n.vaultChangePin,
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: p1,
                enabled: !isSaving,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: OHPalette.textPrimary),
                decoration: InputDecoration(
                  labelText: l10n.vaultUnlockPin,
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: p2,
                enabled: !isSaving,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: OHPalette.textPrimary),
                decoration: InputDecoration(
                  labelText: l10n.vaultConfirmPin,
                  counterText: '',
                  errorText: errorText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: Text(
                l10n.cancelBtn,
                style: const TextStyle(color: OHPalette.textSecondary),
              ),
            ),
            TextButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final a = p1.text.trim();
                      final b = p2.text.trim();
                      if (a.length == 4 &&
                          RegExp(r'^\d{4}$').hasMatch(a) &&
                          a == b) {
                        setDialogState(() => isSaving = true);
                        try {
                          await notifier.setVaultPin(a);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                backgroundColor: OHPalette.surfaceElevated,
                                content: Text(
                                  l10n.vaultPinChanged,
                                  style: const TextStyle(
                                    color: OHPalette.textPrimary,
                                  ),
                                ),
                              ),
                            );
                          }
                        } finally {
                          if (ctx.mounted) {
                            setDialogState(() => isSaving = false);
                          }
                        }
                      } else {
                        setDialogState(() => errorText = l10n.vaultPinMismatch);
                      }
                    },
              child: Text(
                l10n.vaultChangePin,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      p1.dispose();
      p2.dispose();
    });
  }
}
