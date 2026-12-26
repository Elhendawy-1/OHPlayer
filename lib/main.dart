import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'core/theme/oh_theme.dart';
import 'data/media/video_thumbnail_provider.dart';
import 'data/prefs/user_preferences.dart';
import 'l10n/app_localizations.dart';
import 'ui/navigation/oh_main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Bound Flutter's global decoded image cache for smooth scrolling without
  // unbounded RAM growth on large local media libraries.
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSize = 150;
  imageCache.maximumSizeBytes = 48 << 20; // 48 MiB

  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  } else {
    MediaKit.ensureInitialized();
  }
  runApp(const ProviderScope(child: OHPlayerApp()));
}

class OHPlayerApp extends ConsumerStatefulWidget {
  const OHPlayerApp({super.key});

  @override
  ConsumerState<OHPlayerApp> createState() => _OHPlayerAppState();
}

class _OHPlayerAppState extends ConsumerState<OHPlayerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    final imageCache = PaintingBinding.instance.imageCache;
    imageCache.clear();
    imageCache.clearLiveImages();
    try {
      ref.read(videoThumbnailProvider).clear();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // Scope MaterialApp strictly to accentPreset & language so updating
    // playback/audio/sort settings never rebuilds the entire widget tree.
    final appearance = ref.watch(
      userPreferencesProvider.select((asyncVal) {
        final prefs = asyncVal.value ?? const UserPreferences();
        return (
          accentPreset: prefs.accentPreset,
          language: prefs.language,
        );
      }),
    );

    final theme = OHTheme.dark(appearance.accentPreset);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OH Player',
      themeMode: ThemeMode.dark,
      theme: theme,
      darkTheme: theme,
      locale: Locale(appearance.language.tag),
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const OHMainShell(),
    );
  }
}
