import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/components/media_actions/media_action_system.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(
  Widget child, {
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('actionsForContext includes MediaAction.favorite in audio and externalAudio at expected positions', () {
    final audioActions = actionsForContext(MediaActionContext.audio);
    final playlistIdx = audioActions.indexOf(MediaAction.addToPlaylist);
    final audioFavIdx = audioActions.indexOf(MediaAction.favorite);
    expect(playlistIdx, greaterThanOrEqualTo(0));
    expect(audioFavIdx, playlistIdx + 1);

    final extAudioActions = actionsForContext(MediaActionContext.externalAudio);
    final queueIdx = extAudioActions.indexOf(MediaAction.addToQueue);
    final extFavIdx = extAudioActions.indexOf(MediaAction.favorite);
    expect(queueIdx, greaterThanOrEqualTo(0));
    expect(extFavIdx, queueIdx + 1);
  });

  testWidgets(
    'showMediaActionsSheet for audio and externalAudio displays audio favorite labels (EN & AR) and dispatches MediaAction.favorite',
    (tester) async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        final addExpected =
            locale.languageCode == 'ar' ? 'إضافة إلى المفضلة' : 'Add to Favorites';
        final removeExpected = locale.languageCode == 'ar'
            ? 'إزالة من المفضلة'
            : 'Remove from Favorites';

        for (final ctx in const [
          MediaActionContext.audio,
          MediaActionContext.externalAudio,
        ]) {
          // Non-favorite -> "Add to Favorites"
          MediaAction? pickedAdd;
          await tester.pumpWidget(
            _wrapApp(
              Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      showMediaActionsSheet(
                        context,
                        title: 'Sample Audio',
                        actionContext: ctx,
                        isFavorite: false,
                        onAction: (a) => pickedAdd = a,
                      );
                    },
                    child: const Text('Open Add'),
                  ),
                ),
              ),
              locale: locale,
            ),
          );
          await tester.tap(find.text('Open Add'));
          await tester.pumpAndSettle();
          expect(find.text(addExpected), findsOneWidget);
          await tester.tap(find.text(addExpected));
          await tester.pumpAndSettle();
          expect(pickedAdd, MediaAction.favorite);

          // Already favorite -> "Remove from Favorites"
          MediaAction? pickedRemove;
          await tester.pumpWidget(
            _wrapApp(
              Builder(
                builder: (context) => Center(
                  child: FilledButton(
                    onPressed: () {
                      showMediaActionsSheet(
                        context,
                        title: 'Sample Audio',
                        actionContext: ctx,
                        isFavorite: true,
                        onAction: (a) => pickedRemove = a,
                      );
                    },
                    child: const Text('Open Remove'),
                  ),
                ),
              ),
              locale: locale,
            ),
          );
          await tester.tap(find.text('Open Remove'));
          await tester.pumpAndSettle();
          expect(find.text(removeExpected), findsOneWidget);
          await tester.tap(find.text(removeExpected));
          await tester.pumpAndSettle();
          expect(pickedRemove, MediaAction.favorite);
        }
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showMediaActionsSheet preserves Favorite / Unfavorite labels on video and playlistVideo contexts',
    (tester) async {
      for (final ctx in const [
        MediaActionContext.video,
        MediaActionContext.playlistVideo,
      ]) {
        MediaAction? pickedAdd;
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () {
                    showMediaActionsSheet(
                      context,
                      title: 'Sample Video',
                      actionContext: ctx,
                      isFavorite: false,
                      onAction: (a) => pickedAdd = a,
                    );
                  },
                  child: const Text('Video Add'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Video Add'));
        await tester.pumpAndSettle();
        expect(find.text('Favorite'), findsOneWidget);
        expect(find.text('Add to Favorites'), findsNothing);
        await tester.tap(find.text('Favorite'));
        await tester.pumpAndSettle();
        expect(pickedAdd, MediaAction.favorite);

        MediaAction? pickedRemove;
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () {
                    showMediaActionsSheet(
                      context,
                      title: 'Sample Video',
                      actionContext: ctx,
                      isFavorite: true,
                      onAction: (a) => pickedRemove = a,
                    );
                  },
                  child: const Text('Video Remove'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Video Remove'));
        await tester.pumpAndSettle();
        expect(find.text('Unfavorite'), findsOneWidget);
        expect(find.text('Remove from Favorites'), findsNothing);
        await tester.tap(find.text('Unfavorite'));
        await tester.pumpAndSettle();
        expect(pickedRemove, MediaAction.favorite);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
