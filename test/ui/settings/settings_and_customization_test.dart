import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/settings/appearance_customization_screen.dart';
import 'package:oh_player/ui/settings/settings_screen.dart';
import 'package:oh_player/ui/settings/skip_silence_settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();
}

class _TestPrefsNotifier extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() async => const UserPreferences();

  @override
  Future<void> setThemeMode(AppThemeMode mode) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_mode', mode.key);
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(cur.copyWith(themeMode: mode));
  }

  @override
  Future<void> setSkipSilenceEnabled(bool enabled) async {
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(cur.copyWith(skipSilenceEnabled: enabled));
  }

  @override
  Future<void> setSkipSilenceSensitivity(
    SkipSilenceSensitivity sensitivity,
  ) async {
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(cur.copyWith(skipSilenceSensitivity: sensitivity));
  }

  @override
  Future<void> setSkipSilenceMinDurationMs(int ms) async {
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(cur.copyWith(skipSilenceMinDurationMs: ms));
  }

  @override
  Future<void> resetSkipSilenceDefaults() async {
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(
      cur.copyWith(
        skipSilenceEnabled: false,
        skipSilenceSensitivity: SkipSilenceSensitivity.balanced,
        skipSilenceMinDurationMs: 650,
        skipSilenceRetainedPauseMs: 200,
        skipSilenceSpeechPaddingMs: 150,
        skipSilenceMusicAware: true,
      ),
    );
  }

  @override
  Future<void> resetAppearanceDefaults() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('theme_mode', AppThemeMode.amoled.key);
    final cur = state.value ?? const UserPreferences();
    state = AsyncData(
      cur.copyWith(
        themeMode: AppThemeMode.amoled,
        accentPreset: AccentPreset.galaxyBlue,
        useDynamicColor: false,
        highContrastMode: false,
      ),
    );
  }
}

Widget _wrapApp(
  Widget child, {
  required InMemoryOHStore store,
  required OHPlatformBridge bridge,
  Locale locale = const Locale('en'),
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(store),
      platformBridgeProvider.overrideWithValue(bridge),
      userPreferencesProvider.overrideWith(_TestPrefsNotifier.new),
    ],
    child: MaterialApp(
      theme: theme ?? OHTheme.amoled(AccentPreset.galaxyBlue),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'has_seen_onboarding_tips': true});
  });

  group('Settings & Customization', () {
    testWidgets('Arabic appearance controls fit a narrow phone', (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = InMemoryOHStore();
      final bridge = _TestBridge();
      addTearDown(bridge.dispose);
      addTearDown(store.close);
      await tester.pumpWidget(
        _wrapApp(
          const AppearanceCustomizationScreen(),
          store: store,
          bridge: bridge,
          locale: const Locale('ar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('نمط المظهر'), findsOneWidget);
      expect(find.text('تباين عالٍ'), findsOneWidget);
      expect(find.text('Appearance & Layout'), findsNothing);
      await tester.tap(find.text('فاتح'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('reset_layout_defaults_btn')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AppearanceCustomizationScreen switches theme mode and persists it',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrapApp(
            const AppearanceCustomizationScreen(),
            store: store,
            bridge: bridge,
          ),
        );
        await tester.pumpAndSettle();

        // Tap Light theme chip
        await tester.tap(find.byKey(const ValueKey('theme_mode_light')));
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(AppearanceCustomizationScreen)),
        );
        expect(
          container.read(userPreferencesProvider).value?.themeMode,
          AppThemeMode.light,
        );

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('theme_mode'), AppThemeMode.light.key);

        // Tap Dark theme chip
        await tester.tap(find.byKey(const ValueKey('theme_mode_dark')));
        await tester.pumpAndSettle();
        expect(
          container.read(userPreferencesProvider).value?.themeMode,
          AppThemeMode.dark,
        );
        expect(prefs.getString('theme_mode'), AppThemeMode.dark.key);

        // Reset Appearance Defaults -> back to amoled
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('reset_appearance_defaults_btn')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(
          find.byKey(const ValueKey('reset_appearance_defaults_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(userPreferencesProvider).value?.themeMode,
          AppThemeMode.amoled,
        );
      },
    );

    testWidgets(
      'SkipSilenceSettingsSheet toggles, updates sliders, and restores defaults',
      (tester) async {
        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrapApp(
            const Scaffold(
              body: SingleChildScrollView(
                child: SkipSilenceSettingsSheet(),
              ),
            ),
            store: store,
            bridge: bridge,
          ),
        );
        await tester.pumpAndSettle();

        final container = ProviderScope.containerOf(
          tester.element(find.byType(SkipSilenceSettingsSheet)),
        );

        // Toggle Skip Silence on
        await tester.tap(
          find.byKey(const ValueKey('skip_silence_enable_switch')),
        );
        await tester.pumpAndSettle();
        expect(
          container.read(userPreferencesProvider).value?.skipSilenceEnabled,
          isTrue,
        );

        // Select High sensitivity
        await tester.tap(find.text('High'));
        await tester.pumpAndSettle();
        expect(
          container
              .read(userPreferencesProvider)
              .value
              ?.skipSilenceSensitivity,
          SkipSilenceSensitivity.high,
        );

        // Drag Min Silence Duration slider to right edge (2.0s = 2000ms)
        await tester.drag(
          find.byKey(const ValueKey('skip_silence_min_duration_slider')),
          const Offset(300, 0),
        );
        await tester.pumpAndSettle();
        expect(
          container
              .read(userPreferencesProvider)
              .value
              ?.skipSilenceMinDurationMs,
          greaterThan(650),
        );

        // Restore Defaults
        final restoreBtn =
            find.byKey(const ValueKey('skip_silence_restore_defaults_btn'));
        await tester.ensureVisible(restoreBtn);
        await tester.pumpAndSettle();
        await tester.tap(restoreBtn);
        await tester.pumpAndSettle();
        final restored = container.read(userPreferencesProvider).value!;
        expect(restored.skipSilenceEnabled, isFalse);
        expect(
          restored.skipSilenceSensitivity,
          SkipSilenceSensitivity.balanced,
        );
        expect(restored.skipSilenceMinDurationMs, 650);
        expect(restored.skipSilenceRetainedPauseMs, 200);
        expect(restored.skipSilenceSpeechPaddingMs, 150);
        expect(restored.skipSilenceMusicAware, isTrue);
      },
    );

    testWidgets(
      'SettingsScreen renders all 8 categories in EN LTR without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: SettingsScreen(
                onOpenActionBarCustomizer: () {},
                onShowQuickTips: () {},
              ),
            ),
            store: store,
            bridge: bridge,
            locale: const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in const [
          ValueKey('settings_cat_appearance'),
          ValueKey('settings_cat_playback'),
          ValueKey('settings_cat_audio'),
          ValueKey('settings_cat_library'),
          ValueKey('settings_cat_stats'),
          ValueKey('settings_cat_help'),
          ValueKey('settings_cat_about'),
          ValueKey('settings_cat_updates'),
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(key),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(key), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingsScreen renders all 8 categories in AR RTL without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        final bridge = _TestBridge();
        addTearDown(() async {
          bridge.dispose();
          await store.close();
        });

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: SettingsScreen(
                onOpenActionBarCustomizer: () {},
                onShowQuickTips: () {},
              ),
            ),
            store: store,
            bridge: bridge,
            locale: const Locale('ar'),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in const [
          ValueKey('settings_cat_appearance'),
          ValueKey('settings_cat_playback'),
          ValueKey('settings_cat_audio'),
          ValueKey('settings_cat_library'),
          ValueKey('settings_cat_stats'),
          ValueKey('settings_cat_help'),
          ValueKey('settings_cat_about'),
          ValueKey('settings_cat_updates'),
        ]) {
          await tester.scrollUntilVisible(
            find.byKey(key),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(key), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}
