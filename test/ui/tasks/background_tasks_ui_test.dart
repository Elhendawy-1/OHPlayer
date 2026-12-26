import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oh_player/data/tasks/background_task_manager.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/tasks/background_tasks_sheet.dart';

class _FakeBackgroundTaskManager extends BackgroundTaskManager {
  _FakeBackgroundTaskManager(this._initial);

  final BackgroundTasksState _initial;
  String? lastPausedId;
  String? lastResumedId;
  String? lastCancelledId;
  String? lastRetriedId;
  String? lastDismissedId;

  @override
  BackgroundTasksState build() => _initial;

  @override
  Future<void> pauseTask(String taskId) async {
    lastPausedId = taskId;
  }

  @override
  Future<void> resumeTask(String taskId) async {
    lastResumedId = taskId;
  }

  @override
  Future<void> cancelTask(String taskId) async {
    lastCancelledId = taskId;
  }

  @override
  Future<void> retryTask(String taskId) async {
    lastRetriedId = taskId;
  }

  @override
  Future<void> dismissTask(String taskId) async {
    lastDismissedId = taskId;
  }
}

void main() {
  testWidgets('BackgroundTasksSheet displays empty state when no tasks exist',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backgroundTaskManagerProvider.overrideWith(
            () => _FakeBackgroundTaskManager(const BackgroundTasksState()),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: BackgroundTasksSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Background Tasks'), findsOneWidget);
    expect(find.text('No background tasks yet.'), findsOneWidget);
  });

  testWidgets('BackgroundTasksSheet renders tasks and dispatches controls',
      (tester) async {
    late _FakeBackgroundTaskManager manager;
    final tasks = [
      const BackgroundTaskRecord(
        id: 't1',
        type: BackgroundTaskType.appUpdateDownload,
        title: 'OH Player Update',
        inputUri: 'https://example.com/app.apk',
        status: BackgroundTaskStatus.running,
        progress: 0.45,
        bytesProcessed: 45 * 1024 * 1024,
        totalBytes: 100 * 1024 * 1024,
        speedBytesPerSec: 2 * 1024 * 1024,
        etaMs: 25000,
        canPause: true,
        startedAt: 1,
        updatedAt: 2,
      ),
      const BackgroundTaskRecord(
        id: 't2',
        type: BackgroundTaskType.transcription,
        title: 'Lecture Audio',
        inputUri: 'content://media/2',
        status: BackgroundTaskStatus.failed,
        errorMessage: 'Engine error',
        canRetry: true,
        startedAt: 1,
        updatedAt: 1,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backgroundTaskManagerProvider.overrideWith(() {
            manager = _FakeBackgroundTaskManager(
              BackgroundTasksState(tasks: tasks),
            );
            return manager;
          }),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: BackgroundTasksSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OH Player Update'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.textContaining('45%'), findsOneWidget);
    expect(find.text('Lecture Audio'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Engine error'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(manager.lastPausedId, 't1');

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(manager.lastCancelledId, 't1');

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(manager.lastRetriedId, 't2');

    await tester.tap(find.text('Close'));
    await tester.pump();
    expect(manager.lastDismissedId, 't2');
  });
}
