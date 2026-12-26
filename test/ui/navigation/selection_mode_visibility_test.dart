import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/selection/active_selection_host.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/library/file_operations_sheets.dart';
import 'package:oh_player/ui/navigation/oh_main_shell.dart';

Widget _wrapWithApp(
  Widget child, {
  double width = 440,
  double textScale = 1.0,
  ProviderContainer? container,
}) {
  final app = MaterialApp(
    theme: OHTheme.dark(AccentPreset.galaxyBlue),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 800),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(child: app);
}

void main() {
  testWidgets(
    'OHMainShell hides Navigation Dock when activeSelectionHostProvider is active',
    (tester) async {
      final container = ProviderContainer(
        overrides: [
          dataStoreProvider.overrideWithValue(InMemoryOHStore()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: OHTheme.dark(AccentPreset.galaxyBlue),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const OHMainShell(),
          ),
        ),
      );
      await tester.pump();

      // Main dock visible initially
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
      expect(find.byKey(const Key('mock_selection_bar')), findsNothing);

      // Activate an external selection host overlay
      container.read(activeSelectionHostProvider.notifier).setOverlay(
            ActiveSelectionOverlay(
              ownerId: 'test_owner',
              selectedCount: 2,
              onCancel: () {},
              barBuilder: (_) => const SizedBox(
                key: Key('mock_selection_bar'),
                height: 60,
                child: Text('Selection Overlay Active'),
              ),
            ),
          );
      await tester.pump();

      expect(find.byKey(const Key('mock_selection_bar')), findsOneWidget);
      expect(find.text('Selection Overlay Active'), findsOneWidget);
      // Navigation Dock must be hidden when selection overlay is active
      expect(find.byIcon(Icons.home_rounded), findsNothing);
      expect(find.byIcon(Icons.settings_rounded), findsNothing);

      // Clear overlay -> dock returns
      container
          .read(activeSelectionHostProvider.notifier)
          .clearOverlay('test_owner');
      await tester.pump();

      expect(find.byKey(const Key('mock_selection_bar')), findsNothing);
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'SelectionBottomActionBar renders all actions at normal width (440dp)',
    (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          SelectionBottomActionBar(
            selectedCount: 3,
            onShare: () {},
            onCopy: () {},
            onMove: () {},
            onAddToPlaylist: () {},
            onVault: () {},
            onDelete: () {},
          ),
          width: 440,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.share_rounded), findsOneWidget);
      expect(find.byIcon(Icons.file_copy_outlined), findsOneWidget);
      expect(find.byIcon(Icons.drive_file_move_rounded), findsOneWidget);
      expect(find.byIcon(Icons.playlist_add_rounded), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
    },
  );

  testWidgets(
    'SelectionBottomActionBar collapses secondary actions into More menu at 320dp',
    (tester) async {
      var playlistTapped = false;
      var vaultTapped = false;

      await tester.pumpWidget(
        _wrapWithApp(
          SelectionBottomActionBar(
            selectedCount: 3,
            onShare: () {},
            onCopy: () {},
            onMove: () {},
            onAddToPlaylist: () => playlistTapped = true,
            onVault: () => vaultTapped = true,
            onDelete: () {},
          ),
          width: 320,
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Primary actions stay visible
      expect(find.byIcon(Icons.share_rounded), findsOneWidget);
      expect(find.byIcon(Icons.file_copy_outlined), findsOneWidget);
      expect(find.byIcon(Icons.drive_file_move_rounded), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
      // Secondary actions moved into More menu
      expect(find.byIcon(Icons.playlist_add_rounded), findsNothing);
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);

      // Open More menu and trigger Playlist
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.playlist_add_rounded), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.playlist_add_rounded));
      await tester.pumpAndSettle();
      expect(playlistTapped, isTrue);
      expect(vaultTapped, isFalse);
    },
  );
}
