import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'core/theme/oh_theme.dart';
import 'data/prefs/user_preferences.dart';
import 'l10n/app_localizations.dart';
import 'ui/navigation/oh_main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  } else {
    MediaKit.ensureInitialized();
  }
  runApp(const ProviderScope(child: OHPlayerApp()));
}

class OHPlayerApp extends ConsumerWidget {
  const OHPlayerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs =
        ref.watch(userPreferencesProvider).value ?? const UserPreferences();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OH Player',
      theme: OHTheme.dark(prefs.accentPreset),
      locale: Locale(prefs.language.tag),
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
