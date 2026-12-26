# Source navigation · Student playback and search

Snapshot including generated Dart. Excludes vendored whisper.cpp. Test links show direct package references only, not coverage. Native calls go through platform channels or JNI.

## android/app/src/main/cpp

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [whisper_jni.cpp](../android/app/src/main/cpp/whisper_jni.cpp) | 182 |  |  |

## android/app/src/main/kotlin/com/ohplayer/app

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [BackgroundPlaybackService.kt](../android/app/src/main/kotlin/com/ohplayer/app/BackgroundPlaybackService.kt) | 763 | BackgroundPlaybackService |  |
| [ClipExportForegroundService.kt](../android/app/src/main/kotlin/com/ohplayer/app/ClipExportForegroundService.kt) | 299 | ClipExportForegroundService |  |
| [ContinueWatchingWidgetProvider.kt](../android/app/src/main/kotlin/com/ohplayer/app/ContinueWatchingWidgetProvider.kt) | 932 | ContinueWatchingWidgetProvider | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) |
| [LocalMediaScanner.kt](../android/app/src/main/kotlin/com/ohplayer/app/LocalMediaScanner.kt) | 948 | LocalMediaScanner |  |
| [MainActivity.kt](../android/app/src/main/kotlin/com/ohplayer/app/MainActivity.kt) | 2338 | MainActivity | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [NativeClipExporter.kt](../android/app/src/main/kotlin/com/ohplayer/app/NativeClipExporter.kt) | 2712 | NativeClipExporter |  |
| [NativeSilenceAnalyzer.kt](../android/app/src/main/kotlin/com/ohplayer/app/NativeSilenceAnalyzer.kt) | 763 | SkipSilenceConfig, NativeSilenceAnalyzer |  |
| [NativeSpeechTranscriber.kt](../android/app/src/main/kotlin/com/ohplayer/app/NativeSpeechTranscriber.kt) | 596 | NativeSpeechTranscriber |  |
| [NativeThumbnailEngine.kt](../android/app/src/main/kotlin/com/ohplayer/app/NativeThumbnailEngine.kt) | 120 | NativeThumbnailEngine |  |
| [PlatformCallExecutor.kt](../android/app/src/main/kotlin/com/ohplayer/app/PlatformCallExecutor.kt) | 57 | PlatformCallExecutor |  |
| [RecycleBinNativeManager.kt](../android/app/src/main/kotlin/com/ohplayer/app/RecycleBinNativeManager.kt) | 1672 | RecycleMoveOutcome, RecycleRestoreOutcome, RecycleBinNativeManager |  |
| [ShareBridge.kt](../android/app/src/main/kotlin/com/ohplayer/app/ShareBridge.kt) | 576 | ShareBridge |  |
| [StorageVolumeRegistry.kt](../android/app/src/main/kotlin/com/ohplayer/app/StorageVolumeRegistry.kt) | 924 | StorageVolumeRegistry |  |
| [TranscriptionForegroundService.kt](../android/app/src/main/kotlin/com/ohplayer/app/TranscriptionForegroundService.kt) | 226 | TranscriptionForegroundService |  |
| [UnifiedFileOpsManager.kt](../android/app/src/main/kotlin/com/ohplayer/app/UnifiedFileOpsManager.kt) | 1879 | FileBatchOutcome, UnifiedFileOpsManager |  |
| [UpdateDownloadService.kt](../android/app/src/main/kotlin/com/ohplayer/app/UpdateDownloadService.kt) | 641 | UpdateDownloadService |  |
| [UriSafetyGuard.kt](../android/app/src/main/kotlin/com/ohplayer/app/UriSafetyGuard.kt) | 212 | UriSafetyGuard |  |
| [VideoFileManager.kt](../android/app/src/main/kotlin/com/ohplayer/app/VideoFileManager.kt) | 544 | NativeMoveOutcome, NativeDeleteOutcome, NativeFolderMoveOutcome, VideoFileManager |  |
| [WhisperLib.kt](../android/app/src/main/kotlin/com/ohplayer/app/WhisperLib.kt) | 59 | WhisperLib |  |

## lib/core/capability

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [device_capabilities.dart](../lib/core/capability/device_capabilities.dart) | 147 | OemVendor, DeviceCapabilities | [app_config_test.dart](../test/core/config/app_config_test.dart) |

## lib/core/config

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [app_config.dart](../lib/core/config/app_config.dart) | 343 | AppThemeMode, LayoutDensity, ThumbnailSize, NavBarStyle, SkipSilenceMode | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [app_config_test.dart](../test/core/config/app_config_test.dart) +14 |
| [player_action_config.dart](../lib/core/config/player_action_config.dart) | 55 | PlayerActionButton | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [formatters_test.dart](../test/core/util/formatters_test.dart), [user_preferences_test.dart](../test/data/prefs/user_preferences_test.dart) +2 |
| [player_gesture_config.dart](../lib/core/config/player_gesture_config.dart) | 57 | VerticalSwipeAction, HorizontalSwipeAction, PlayerGestureDefaults |  |

## lib/core/platform

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [oh_platform_bridge.dart](../lib/core/platform/oh_platform_bridge.dart) | 3574 | IncomingMediaItem, IncomingMediaPayload, ContinueWatchingWidgetItem, StorageVolumeInfo, SafTreeGrantInfo | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) +35 |

## lib/core/security

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [app_update_security.dart](../lib/core/security/app_update_security.dart) | 169 | AppUpdateSecurity | [sorting_and_conflicts_test.dart](../test/data/media/sorting_and_conflicts_test.dart), [universal_search_audio_test.dart](../test/data/search/universal_search_audio_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [media_uri_guard.dart](../lib/core/security/media_uri_guard.dart) | 149 | MediaUriGuard | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [sorting_and_conflicts_test.dart](../test/data/media/sorting_and_conflicts_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [subtitle_path_guard.dart](../lib/core/security/subtitle_path_guard.dart) | 85 | SubtitlePathGuard | [subtitle_path_guard_test.dart](../test/core/security/subtitle_path_guard_test.dart) |
| [vault_pin_crypto.dart](../lib/core/security/vault_pin_crypto.dart) | 186 | VaultPinCrypto | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [vault_pin_crypto_test.dart](../test/core/security/vault_pin_crypto_test.dart), [sorting_and_conflicts_test.dart](../test/data/media/sorting_and_conflicts_test.dart) +1 |

## lib/core/selection

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [active_selection_host.dart](../lib/core/selection/active_selection_host.dart) | 40 | ActiveSelectionOverlay, ActiveSelectionHostNotifier | [selection_mode_visibility_test.dart](../test/ui/navigation/selection_mode_visibility_test.dart) |
| [selection_controller.dart](../lib/core/selection/selection_controller.dart) | 160 | SelectionState, SelectionController | [selection_controller_test.dart](../test/core/selection/selection_controller_test.dart), [recycle_bin_and_file_ops_ui_test.dart](../test/ui/library/recycle_bin_and_file_ops_ui_test.dart) |

## lib/core/theme

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [oh_design_tokens.dart](../lib/core/theme/oh_design_tokens.dart) | 236 | OHSpacing, OHRadii, OHMotion, OHThemeColors, OHThemeContextX |  |
| [oh_theme.dart](../lib/core/theme/oh_theme.dart) | 294 | OHPalette, AccentPresetColor, OHTheme | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [app_config_test.dart](../test/core/config/app_config_test.dart), [audio_redesign_and_reorder_test.dart](../test/ui/audio/audio_redesign_and_reorder_test.dart) +3 |

## lib/core/util

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [formatters.dart](../lib/core/util/formatters.dart) | 101 | Formatters | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [formatters_test.dart](../test/core/util/formatters_test.dart), [phase3_medium_fixes_test.dart](../test/regression/phase3_medium_fixes_test.dart) +2 |

## lib/data/backup

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [offline_backup_service.dart](../lib/data/backup/offline_backup_service.dart) | 84 | OfflineBackupService | [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |

## lib/data/db

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [in_memory_oh_store.dart](../lib/data/db/in_memory_oh_store.dart) | 1258 | InMemoryOHStore | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart) +45 |
| [oh_data_store.dart](../lib/data/db/oh_data_store.dart) | 163 | OHDataStore | [oh_database_migration_v3_test.dart](../test/data/db/oh_database_migration_v3_test.dart), [oh_database_test.dart](../test/data/db/oh_database_test.dart), [transcription_service_test.dart](../test/data/transcription/transcription_service_test.dart) +2 |
| [oh_database.dart](../lib/data/db/oh_database.dart) | 336 | VideoHistories, FolderConfigs, BluetoothDelays, VideoBookmarks, VaultEntries | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [oh_database_migration_v3_test.dart](../test/data/db/oh_database_migration_v3_test.dart), [oh_database_test.dart](../test/data/db/oh_database_test.dart) +19 |
| [oh_database.g.dart](../lib/data/db/oh_database.g.dart) | 9972 | VideoHistory, VideoHistoriesCompanion, FolderConfig, FolderConfigsCompanion, BluetoothDelay |  |
| [oh_database_history.dart](../lib/data/db/oh_database_history.dart) | 87 |  |  |
| [oh_database_library.dart](../lib/data/db/oh_database_library.dart) | 789 |  |  |
| [oh_database_vault.dart](../lib/data/db/oh_database_vault.dart) | 80 |  |  |

## lib/data/media

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [audio_artwork_cache.dart](../lib/data/media/audio_artwork_cache.dart) | 89 | AudioArtworkCache |  |
| [audio_extractor_service.dart](../lib/data/media/audio_extractor_service.dart) | 49 | AudioExtractorService | [phase7_and_8_features_test.dart](../test/regression/phase7_and_8_features_test.dart) |
| [episode_grouper.dart](../lib/data/media/episode_grouper.dart) | 203 | ParsedEpisode, EpisodeGrouper | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [episode_grouper_test.dart](../test/data/media/episode_grouper_test.dart), [r2_phase2_high_fixes_test.dart](../test/regression/r2_phase2_high_fixes_test.dart) |
| [file_reference_migrator.dart](../lib/data/media/file_reference_migrator.dart) | 540 | MediaUriMigration, MediaMetadataSnapshot, FileReferenceMigrator | [oh_database_migration_v3_test.dart](../test/data/db/oh_database_migration_v3_test.dart) |
| [folder_tree_builder.dart](../lib/data/media/folder_tree_builder.dart) | 371 | FolderTreeNode, FolderTreeBuilder | [folder_tree_and_smart_playlists_test.dart](../test/data/media/folder_tree_and_smart_playlists_test.dart), [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart) |
| [library_categorizer.dart](../lib/data/media/library_categorizer.dart) | 113 | LibraryCategorizer | [library_categorizer_test.dart](../test/data/media/library_categorizer_test.dart) |
| [library_query_processor.dart](../lib/data/media/library_query_processor.dart) | 335 | LibraryQueryProcessor | [continue_watching_regression_test.dart](../test/data/media/continue_watching_regression_test.dart), [library_query_processor_test.dart](../test/data/media/library_query_processor_test.dart), [sorting_and_conflicts_test.dart](../test/data/media/sorting_and_conflicts_test.dart) |
| [media_source_service.dart](../lib/data/media/media_source_service.dart) | 404 | MediaSourceService | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) +17 |
| [smart_library_hints.dart](../lib/data/media/smart_library_hints.dart) | 82 | SmartLibraryHintType, SmartLibraryHint, SmartLibraryHintsEngine | [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart) |
| [storage_cleaner_analyzer.dart](../lib/data/media/storage_cleaner_analyzer.dart) | 144 | DuplicateVideoGroup, StorageCleanerReport, StorageCleanerAnalyzer | [folder_tree_and_smart_playlists_test.dart](../test/data/media/folder_tree_and_smart_playlists_test.dart), [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart) |
| [video_file_operation_math.dart](../lib/data/media/video_file_operation_math.dart) | 358 | FileConflictPolicy, FileConflictCheckResult, VideoFileOperationMath, TargetFolderOption, FileOperationResult | [oh_database_migration_v3_test.dart](../test/data/db/oh_database_migration_v3_test.dart), [sorting_and_conflicts_test.dart](../test/data/media/sorting_and_conflicts_test.dart), [phase2_high_fixes_test.dart](../test/regression/phase2_high_fixes_test.dart) +7 |
| [video_models.dart](../lib/data/media/video_models.dart) | 558 | VideoSortOption, MediaSortField, SortDirection, MediaSortConfig, VideoFilterChip | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) +35 |
| [video_thumbnail_provider.dart](../lib/data/media/video_thumbnail_provider.dart) | 189 | VideoThumbnailProvider | [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart) |
| [web_qa_media_catalog.dart](../lib/data/media/web_qa_media_catalog.dart) | 183 | WebQaMediaCatalog | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart) |

## lib/data/playlists

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [smart_playlists_builder.dart](../lib/data/playlists/smart_playlists_builder.dart) | 90 | SmartPlaylistKind, SmartPlaylist, SmartPlaylistsBuilder | [folder_tree_and_smart_playlists_test.dart](../test/data/media/folder_tree_and_smart_playlists_test.dart), [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |

## lib/data/prefs

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [user_preferences.dart](../lib/data/prefs/user_preferences.dart) | 1195 | UserPreferencesRepository, UserPreferencesNotifier | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart) +40 |
| [user_preferences_model.dart](../lib/data/prefs/user_preferences_model.dart) | 302 | VaultStorageStatus, UserPreferences |  |

## lib/data/search

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [speech_index.dart](../lib/data/search/speech_index.dart) | 101 | SpeechLine, SpeechScope | [speech_index_test.dart](../test/data/search/speech_index_test.dart) |
| [universal_search_engine.dart](../lib/data/search/universal_search_engine.dart) | 210 | SearchResultType, SearchHitKind, UniversalSearchHit, UniversalSearchEngine | [universal_search_audio_test.dart](../test/data/search/universal_search_audio_test.dart), [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |

## lib/data/stats

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [watch_stats_analyzer.dart](../lib/data/stats/watch_stats_analyzer.dart) | 114 | FolderWatchStat, WatchStatsSummary, WatchStatsAnalyzer | [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart), [player_ux_watch_time_and_toast_test.dart](../test/ui/player/player_ux_watch_time_and_toast_test.dart) |

## lib/data/store

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [extended_metadata_models.dart](../lib/data/store/extended_metadata_models.dart) | 786 | FolderTag, FolderExtraConfig, VideoExtraMeta, TrashEntry, StudyNoteExtra | [universal_search_audio_test.dart](../test/data/search/universal_search_audio_test.dart), [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart), [player_controller_enhancements_test.dart](../test/ui/player/player_controller_enhancements_test.dart) |
| [extended_metadata_store.dart](../lib/data/store/extended_metadata_store.dart) | 553 | ExtendedMetadataNotifier | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [folder_tree_and_smart_playlists_test.dart](../test/data/media/folder_tree_and_smart_playlists_test.dart), [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart) +7 |

## lib/data/study

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [study_progress_analyzer.dart](../lib/data/study/study_progress_analyzer.dart) | 80 | CourseProgressSummary, StudyProgressAnalyzer | [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |

## lib/data/tasks

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [background_task_manager.dart](../lib/data/tasks/background_task_manager.dart) | 283 | BackgroundTaskManager | [background_tasks_ui_test.dart](../test/ui/tasks/background_tasks_ui_test.dart) |
| [background_task_models.dart](../lib/data/tasks/background_task_models.dart) | 178 | BackgroundTaskType, BackgroundTaskStatus, BackgroundTaskRecord, BackgroundTasksState |  |

## lib/data/transcription

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [transcription_models.dart](../lib/data/transcription/transcription_models.dart) | 396 | TranscriptionLanguageMode, WhisperModelSpec, TranscriptSegment, TranscriptionStatus, TranscriptionJobState | [audio_overhaul_test.dart](../test/ui/audio/audio_overhaul_test.dart), [settings_and_widget_preview_v2_test.dart](../test/ui/settings/settings_and_widget_preview_v2_test.dart) |
| [transcription_service.dart](../lib/data/transcription/transcription_service.dart) | 753 | TranscriptionService | [speech_index_test.dart](../test/data/search/speech_index_test.dart), [transcription_service_test.dart](../test/data/transcription/transcription_service_test.dart), [media_lab.dart](../test/device/media_lab.dart) +1 |

## lib/data/update

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [app_update_io.dart](../lib/data/update/app_update_io.dart) | 258 | AppUpdateCancelledException, AppUpdatePausedException, AppUpdateInsufficientStorageException, AppUpdateTransport | [background_update_test.dart](../test/data/update/background_update_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [app_update_io_stub.dart](../lib/data/update/app_update_io_stub.dart) | 61 | AppUpdateCancelledException, AppUpdatePausedException, AppUpdateInsufficientStorageException, AppUpdateTransport | [background_update_test.dart](../test/data/update/background_update_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [app_update_models.dart](../lib/data/update/app_update_models.dart) | 338 | UpdatePriority, AppUpdateInfo, AppUpdatePhase, AppUpdateState | [universal_search_audio_test.dart](../test/data/search/universal_search_audio_test.dart) |
| [app_update_service.dart](../lib/data/update/app_update_service.dart) | 598 | AppUpdateNotifier | [background_update_test.dart](../test/data/update/background_update_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart), [incoming_share_and_shell_test.dart](../test/ui/navigation/incoming_share_and_shell_test.dart) |

## lib/data/widget

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [continue_watching_widget_sync_service.dart](../lib/data/widget/continue_watching_widget_sync_service.dart) | 505 | WidgetMediaContext, ContinueWatchingWidgetSyncService | [continue_watching_regression_test.dart](../test/data/media/continue_watching_regression_test.dart), [continue_watching_widget_sync_test.dart](../test/data/widget/continue_watching_widget_sync_test.dart) |

## lib/l10n

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [app_localizations.dart](../lib/l10n/app_localizations.dart) | 5204 | AppLocalizations | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) +35 |
| [app_localizations_ar.dart](../lib/l10n/app_localizations_ar.dart) | 2855 | AppLocalizationsAr |  |
| [app_localizations_en.dart](../lib/l10n/app_localizations_en.dart) | 2846 | AppLocalizationsEn |  |

## lib

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [main.dart](../lib/main.dart) | 125 | OHPlayerApp | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [widget_test.dart](../test/app/widget_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |

## lib/player/audio

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [mpv_audio_pipeline.dart](../lib/player/audio/mpv_audio_pipeline.dart) | 85 | AudioProfileMath, MpvAudioPipeline | [mpv_audio_pipeline_test.dart](../test/player/audio/mpv_audio_pipeline_test.dart) |
| [silence_skip_controller.dart](../lib/player/audio/silence_skip_controller.dart) | 487 | SilenceAudioAction, SkipSilenceConfigX, SilenceInterval, SilenceSkipController | [silence_skip_controller_test.dart](../test/player/audio/silence_skip_controller_test.dart), [audio_overhaul_test.dart](../test/ui/audio/audio_overhaul_test.dart) |

## lib/player/engine

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [mpv_player_engine_adapter.dart](../lib/player/engine/mpv_player_engine_adapter.dart) | 567 | MpvPlayerEngineAdapter | [media_lab.dart](../test/device/media_lab.dart) |
| [player_engine_adapter.dart](../lib/player/engine/player_engine_adapter.dart) | 44 | PlayerEngineAdapter | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart) +20 |
| [qa_preview_player_engine_adapter.dart](../lib/player/engine/qa_preview_player_engine_adapter.dart) | 244 | QaPreviewPlayerEngineAdapter |  |

## lib/player/gestures

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [gesture_math.dart](../lib/player/gestures/gesture_math.dart) | 167 | VerticalDragZone, GestureMath | [gesture_math_test.dart](../test/player/gestures/gesture_math_test.dart), [r2_phase2_high_fixes_test.dart](../test/regression/r2_phase2_high_fixes_test.dart), [player_controller_enhancements_test.dart](../test/ui/player/player_controller_enhancements_test.dart) +1 |
| [system_hardware_controller.dart](../lib/player/gestures/system_hardware_controller.dart) | 163 | SystemHardwareController, DeviceSystemHardwareController, NoopSystemHardwareController | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [media_lab.dart](../test/device/media_lab.dart) +9 |

## lib/player/skip

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [custom_skip_controller.dart](../lib/player/skip/custom_skip_controller.dart) | 102 | SkipDirection, SkipBurstState, CustomSkipController | [custom_skip_controller_test.dart](../test/player/skip/custom_skip_controller_test.dart), [r2_phase2_high_fixes_test.dart](../test/regression/r2_phase2_high_fixes_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) +3 |

## lib/player/streaming

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [streaming_ux_math.dart](../lib/player/streaming/streaming_ux_math.dart) | 42 | StreamingUxMath | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [power_tools_test.dart](../test/player/tools/power_tools_test.dart) |

## lib/player/subtitle

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [arabic_subtitle_normalizer.dart](../lib/player/subtitle/arabic_subtitle_normalizer.dart) | 192 | NormalizedSubtitle, ArabicSubtitleNormalizer | [arabic_subtitle_normalizer_test.dart](../test/player/subtitle/arabic_subtitle_normalizer_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) |
| [srt_subtitle_parser.dart](../lib/player/subtitle/srt_subtitle_parser.dart) | 229 | SubtitleCue, SrtSubtitleParser | [srt_subtitle_parser_test.dart](../test/player/subtitle/srt_subtitle_parser_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) |

## lib/player/thumbnail

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [seekbar_thumbnail_cache.dart](../lib/player/thumbnail/seekbar_thumbnail_cache.dart) | 85 | SeekbarThumbnailCache | [power_tools_test.dart](../test/player/tools/power_tools_test.dart) |

## lib/player/tools

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [ab_repeat_controller.dart](../lib/player/tools/ab_repeat_controller.dart) | 77 | ABRepeatState, ABRepeatController | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [power_tools_test.dart](../test/player/tools/power_tools_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) |
| [bookmark_label_formatter.dart](../lib/player/tools/bookmark_label_formatter.dart) | 22 | BookmarkLabelFormatter | [power_tools_test.dart](../test/player/tools/power_tools_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) |
| [clip_export_manager.dart](../lib/player/tools/clip_export_manager.dart) | 323 | ClipExportJobState, ClipExportManager | [clip_export_v2_test.dart](../test/player/tools/clip_export_v2_test.dart) |
| [clip_export_service.dart](../lib/player/tools/clip_export_service.dart) | 285 | ClipExportFormat, ClipExportStatus, ClipExportMode, ClipExportQuality, ClipExportOptions | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [clip_export_service_test.dart](../test/player/tools/clip_export_service_test.dart), [clip_export_v2_test.dart](../test/player/tools/clip_export_v2_test.dart) |
| [sleep_timer_controller.dart](../lib/player/tools/sleep_timer_controller.dart) | 85 | SleepTimerMode, SleepTimerOff, SleepTimerCountdown, SleepTimerEndOfVideo, SleepTimerController | [power_tools_test.dart](../test/player/tools/power_tools_test.dart), [sleep_fade_out_test.dart](../test/player/tools/sleep_fade_out_test.dart) |
| [video_chapter.dart](../lib/player/tools/video_chapter.dart) | 106 | VideoChapter, ChapterExtractor | [power_tools_test.dart](../test/player/tools/power_tools_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) |

## lib/player/tracks

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [track_label_formatter.dart](../lib/player/tracks/track_label_formatter.dart) | 121 | MediaTrackOption, TrackLabelFormatter | [track_label_formatter_test.dart](../test/player/tracks/track_label_formatter_test.dart), [phase1_critical_fixes_test.dart](../test/regression/phase1_critical_fixes_test.dart), [audio_playback_enhancements_test.dart](../test/ui/audio/audio_playback_enhancements_test.dart) +1 |

## lib/ui/audio

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [audio_bookmarks_sheet.dart](../lib/ui/audio/audio_bookmarks_sheet.dart) | 351 | AudioBookmarksSheet | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart) |
| [audio_cover_picker_sheet.dart](../lib/ui/audio/audio_cover_picker_sheet.dart) | 413 | AudioArtworkWidget, AudioCoverPickerSheet |  |
| [audio_favorite_categories_sheet.dart](../lib/ui/audio/audio_favorite_categories_sheet.dart) | 387 | AudioFavoriteCategoriesSheet |  |
| [audio_playback_notifier.dart](../lib/ui/audio/audio_playback_notifier.dart) | 1852 | AudioRepeatMode, AudioSleepTimerMode, AudioSleepTimerModeX, AudioStopSignalNotifier, AudioPlaybackState | [media_lab.dart](../test/device/media_lab.dart), [audio_playback_enhancements_test.dart](../test/ui/audio/audio_playback_enhancements_test.dart), [audio_redesign_and_reorder_test.dart](../test/ui/audio/audio_redesign_and_reorder_test.dart) |
| [audio_queue_sheet.dart](../lib/ui/audio/audio_queue_sheet.dart) | 289 | AudioQueueSheet | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [audio_redesign_and_reorder_test.dart](../test/ui/audio/audio_redesign_and_reorder_test.dart) |
| [audio_section_screen.dart](../lib/ui/audio/audio_section_screen.dart) | 2930 | AudioSectionScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [phase7_and_8_features_test.dart](../test/regression/phase7_and_8_features_test.dart) +5 |
| [full_audio_player_sheet.dart](../lib/ui/audio/full_audio_player_sheet.dart) | 772 | FullAudioPlayerSheet | [audio_redesign_and_reorder_test.dart](../test/ui/audio/audio_redesign_and_reorder_test.dart) |

## lib/ui/components

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [app_update_banner.dart](../lib/ui/components/app_update_banner.dart) | 175 | AppUpdateBanner | [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [app_update_sheet.dart](../lib/ui/components/app_update_sheet.dart) | 416 | AppUpdateSheet | [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |

## lib/ui/components/media_actions

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [media_action_system.dart](../lib/ui/components/media_actions/media_action_system.dart) | 639 | MediaAction, MediaActionContext, MediaActionGroup, MediaActionItemSpec, MediaActionSystemSheet | [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart) |

## lib/ui/components

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [oh_dialogs.dart](../lib/ui/components/oh_dialogs.dart) | 549 | OhBottomSheetContainer, OhTextInputDialog, OhConfirmDialog, FolderDeleteChoice, OhDangerDoubleConfirmDialog | [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart), [player_ux_watch_time_and_toast_test.dart](../test/ui/player/player_ux_watch_time_and_toast_test.dart) |
| [oh_shared_widgets.dart](../lib/ui/components/oh_shared_widgets.dart) | 239 | OhBrandLogoMark, VideoThumbnailBox, MiniBadge, SectionHeader |  |
| [oh_top_toast.dart](../lib/ui/components/oh_top_toast.dart) | 313 |  | [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart) |
| [smart_library_hint_banner.dart](../lib/ui/components/smart_library_hint_banner.dart) | 104 | SmartLibraryHintBanner | [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart) |
| [visual_gesture_map_sheet.dart](../lib/ui/components/visual_gesture_map_sheet.dart) | 714 | VisualGestureMapSheet | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart) +1 |
| [whats_new_sheet.dart](../lib/ui/components/whats_new_sheet.dart) | 156 | WhatsNewSheet | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart), [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart) |

## lib/ui/folders

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [external_storage_browser_screen.dart](../lib/ui/folders/external_storage_browser_screen.dart) | 2097 | ExternalStorageBrowserScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart), [external_storage_browser_v2_test.dart](../test/ui/folders/external_storage_browser_v2_test.dart) |
| [folder_actions_sheet.dart](../lib/ui/folders/folder_actions_sheet.dart) | 654 | FolderActionsBottomSheet | [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart) |
| [folder_settings_sheet.dart](../lib/ui/folders/folder_settings_sheet.dart) | 559 | FolderSettingsSheet | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart) |
| [folder_tree_view.dart](../lib/ui/folders/folder_tree_view.dart) | 433 | FolderTreeView | [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart) |
| [folders_screen.dart](../lib/ui/folders/folders_screen.dart) | 1860 | FoldersScreen | [phase1_critical_fixes_test.dart](../test/regression/phase1_critical_fixes_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart), [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart) +2 |
| [storage_cleaner_screen.dart](../lib/ui/folders/storage_cleaner_screen.dart) | 564 | StorageCleanerScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase1_folders_and_files_test.dart](../test/regression/phase1_folders_and_files_test.dart) |

## lib/ui/library

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [file_operations_sheets.dart](../lib/ui/library/file_operations_sheets.dart) | 2227 | FolderTransferMode, SelectionTopBar, SelectionBottomActionBar, MoveToFolderBottomSheet, DeleteVideosConfirmDialog | [phase2_high_fixes_test.dart](../test/regression/phase2_high_fixes_test.dart), [r2_phase2_high_fixes_test.dart](../test/regression/r2_phase2_high_fixes_test.dart), [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart) +4 |
| [home_library_screen.dart](../lib/ui/library/home_library_screen.dart) | 2201 | HomeLibraryScreen, VideoListRowCard | [phase1_critical_fixes_test.dart](../test/regression/phase1_critical_fixes_test.dart), [r2_final_scan_fixes_test.dart](../test/regression/r2_final_scan_fixes_test.dart), [r2_phase1_critical_fixes_test.dart](../test/regression/r2_phase1_critical_fixes_test.dart) +2 |
| [library_notifier.dart](../lib/ui/library/library_notifier.dart) | 2909 | FileOpFeedbackType, ExtendedFileOpKind, FileOpFeedback, LibraryState, LibraryNotifier | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [r2_final_scan_fixes_test.dart](../test/regression/r2_final_scan_fixes_test.dart) +5 |
| [media_action_coordinator.dart](../lib/ui/library/media_action_coordinator.dart) | 470 | MediaActionCoordinator | [home_and_folders_wiring_test.dart](../test/ui/library/home_and_folders_wiring_test.dart) |
| [media_info_sheet.dart](../lib/ui/library/media_info_sheet.dart) | 217 | MediaInfoSheet | [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart) |
| [recycle_bin_screen.dart](../lib/ui/library/recycle_bin_screen.dart) | 1166 | RecycleBinItemType, RecycleBinRestoreStatus, RecycleBinRestoreOutcome, RecycleBinEntryView, RecycleBinScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart), [recycle_bin_and_file_ops_ui_test.dart](../test/ui/library/recycle_bin_and_file_ops_ui_test.dart) |
| [video_actions_sheet.dart](../lib/ui/library/video_actions_sheet.dart) | 870 | VideoActionsBottomSheet, LibraryFilterSortBottomSheet | [phase7_and_8_features_test.dart](../test/regression/phase7_and_8_features_test.dart), [media_actions_and_sheets_test.dart](../test/ui/components/media_actions_and_sheets_test.dart), [minimal_home_redesign_test.dart](../test/ui/library/minimal_home_redesign_test.dart) |

## lib/ui/navigation

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [oh_main_shell.dart](../lib/ui/navigation/oh_main_shell.dart) | 1039 | MainTab, OHMainShell | [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [incoming_share_and_shell_test.dart](../test/ui/navigation/incoming_share_and_shell_test.dart), [selection_mode_visibility_test.dart](../test/ui/navigation/selection_mode_visibility_test.dart) |

## lib/ui/player

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [audio_subtitle_sheet.dart](../lib/ui/player/audio_subtitle_sheet.dart) | 853 | AudioSubtitleBottomSheet |  |
| [cinema_seek_bar.dart](../lib/ui/player/cinema_seek_bar.dart) | 334 | CinemaSeekBar | [phase1_critical_fixes_test.dart](../test/regression/phase1_critical_fixes_test.dart), [player_alignment_and_seekbar_test.dart](../test/ui/player/player_alignment_and_seekbar_test.dart) |
| [custom_skip_controls.dart](../lib/ui/player/custom_skip_controls.dart) | 608 | CustomSkipButton, CenterPlayPauseButton, SkipBurstOverlay, LiveSkipDurationPicker, SpeedPickerBottomSheet | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [r2_phase2_high_fixes_test.dart](../test/regression/r2_phase2_high_fixes_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) +2 |
| [floating_mini_player.dart](../lib/ui/player/floating_mini_player.dart) | 594 | FloatingMiniPlayer | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [v25_fixes_audio_pip_and_updates_test.dart](../test/regression/v25_fixes_audio_pip_and_updates_test.dart) |
| [mini_player_controller.dart](../lib/ui/player/mini_player_controller.dart) | 50 | MiniPlayerNotifier | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart) |
| [playback_stats_sheet.dart](../lib/ui/player/playback_stats_sheet.dart) | 302 | PlaybackStatsSheet | [phase3_medium_fixes_test.dart](../test/regression/phase3_medium_fixes_test.dart), [phase4_low_fixes_test.dart](../test/regression/phase4_low_fixes_test.dart) |
| [player_controller.dart](../lib/ui/player/player_controller.dart) | 2866 | PlayerController | [architecture_and_security_audit_test.dart](../test/app/architecture_and_security_audit_test.dart), [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart) +19 |
| [player_overlays.dart](../lib/ui/player/player_overlays.dart) | 655 | HoldSpeedBanner, GestureHudCard, LockOverlayBadge, SeekbarThumbnailPreviewCard | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [phase1_critical_fixes_test.dart](../test/regression/phase1_critical_fixes_test.dart), [r2_phase3_4_med_low_fixes_test.dart](../test/regression/r2_phase3_4_med_low_fixes_test.dart) +2 |
| [player_screen.dart](../lib/ui/player/player_screen.dart) | 2199 | PlayerScreen, QaCinemaPreviewFrame | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [production_exhaustive_e2e_test.dart](../test/app/production_exhaustive_e2e_test.dart), [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart) +4 |
| [player_ui_state.dart](../lib/ui/player/player_ui_state.dart) | 595 | LockMode, ScreenshotFeedback, GestureHudState, BrightnessHud, VolumeHud |  |
| [power_tools_sheet.dart](../lib/ui/player/power_tools_sheet.dart) | 2150 | PowerToolsSheet | [clip_export_v2_test.dart](../test/player/tools/clip_export_v2_test.dart), [phase3_medium_fixes_test.dart](../test/regression/phase3_medium_fixes_test.dart), [ui_ux_redesign_and_seekbar_test.dart](../test/ui/player/ui_ux_redesign_and_seekbar_test.dart) |

## lib/ui/playlists

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [playlists_screen.dart](../lib/ui/playlists/playlists_screen.dart) | 2612 | PlaylistsScreen, AddToPlaylistBottomSheet | [folder_long_press_actions_test.dart](../test/ui/folders/folder_long_press_actions_test.dart), [playlists_unified_test.dart](../test/ui/playlists/playlists_unified_test.dart) |

## lib/ui/search

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [speech_files_sheet.dart](../lib/ui/search/speech_files_sheet.dart) | 214 | SpeechFilesSheet |  |
| [universal_search_screen.dart](../lib/ui/search/universal_search_screen.dart) | 492 | UniversalSearchScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart), [settings_and_widget_preview_v2_test.dart](../test/ui/settings/settings_and_widget_preview_v2_test.dart) |

## lib/ui/settings

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [action_bar_customizer_screen.dart](../lib/ui/settings/action_bar_customizer_screen.dart) | 432 | ActionBarCustomizerScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase4_low_fixes_test.dart](../test/regression/phase4_low_fixes_test.dart), [settings_and_widget_preview_v2_test.dart](../test/ui/settings/settings_and_widget_preview_v2_test.dart) |
| [appearance_customization_screen.dart](../lib/ui/settings/appearance_customization_screen.dart) | 942 | AppearanceCustomizationScreen | [settings_and_customization_test.dart](../test/ui/settings/settings_and_customization_test.dart) |
| [quick_profiles_card.dart](../lib/ui/settings/quick_profiles_card.dart) | 157 | QuickProfilesCard | [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |
| [settings_screen.dart](../lib/ui/settings/settings_screen.dart) | 1105 | SettingsScreen | [ui_ux_redesign_and_seekbar_test.dart](../test/ui/player/ui_ux_redesign_and_seekbar_test.dart), [settings_and_customization_test.dart](../test/ui/settings/settings_and_customization_test.dart), [settings_and_widget_preview_v2_test.dart](../test/ui/settings/settings_and_widget_preview_v2_test.dart) |
| [skip_silence_settings_sheet.dart](../lib/ui/settings/skip_silence_settings_sheet.dart) | 402 | SkipSilenceSettingsSheet | [settings_and_customization_test.dart](../test/ui/settings/settings_and_customization_test.dart) |
| [widget_preview_card.dart](../lib/ui/settings/widget_preview_card.dart) | 842 | ContinueWatchingWidgetPreviewCard | [widget_pip_and_gestures_test.dart](../test/app/widget_pip_and_gestures_test.dart), [settings_and_widget_preview_v2_test.dart](../test/ui/settings/settings_and_widget_preview_v2_test.dart) |

## lib/ui/stats

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [watch_stats_screen.dart](../lib/ui/stats/watch_stats_screen.dart) | 369 | WatchStatsScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase9_and_10_features_test.dart](../test/regression/phase9_and_10_features_test.dart) |

## lib/ui/study

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [course_progress_card.dart](../lib/ui/study/course_progress_card.dart) | 77 | CourseProgressCard | [phase2_to_5_features_test.dart](../test/regression/phase2_to_5_features_test.dart) |

## lib/ui/tasks

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [background_tasks_sheet.dart](../lib/ui/tasks/background_tasks_sheet.dart) | 333 | BackgroundTasksSheet | [background_tasks_ui_test.dart](../test/ui/tasks/background_tasks_ui_test.dart) |

## lib/ui/transcription

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [saved_transcripts_sheet.dart](../lib/ui/transcription/saved_transcripts_sheet.dart) | 271 | SavedTranscriptsSheet |  |
| [stt_models_sheet.dart](../lib/ui/transcription/stt_models_sheet.dart) | 368 | SttModelsSheet | [transcription_ui_test.dart](../test/ui/transcription/transcription_ui_test.dart) |
| [transcription_sheet.dart](../lib/ui/transcription/transcription_sheet.dart) | 837 | TranscriptionSheet | [transcription_ui_test.dart](../test/ui/transcription/transcription_ui_test.dart) |

## lib/ui/vault

| File | Lines | Selected declarations | Direct test references |
|---|---:|---|---|
| [private_vault_screen.dart](../lib/ui/vault/private_vault_screen.dart) | 1015 | PrivateVaultScreen | [full_app_exhaustive_audit_test.dart](../test/app/full_app_exhaustive_audit_test.dart), [phase7_and_8_features_test.dart](../test/regression/phase7_and_8_features_test.dart), [r2_phase1_critical_fixes_test.dart](../test/regression/r2_phase1_critical_fixes_test.dart) +1 |
