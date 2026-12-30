// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'OH Player';

  @override
  String get deviceProfileTitle => 'Device Capability Profile';

  @override
  String get displayMetric => 'Display';

  @override
  String get hdrMetric => 'HDR Output';

  @override
  String get audioMetric => 'Audio FX';

  @override
  String get inputMetric => 'Input & OS';

  @override
  String get customSkipPreviewTitle => 'Custom Skip Defaults';

  @override
  String get customSkipPreviewHint =>
      'Independent backward & forward jump seconds';

  @override
  String get skipBackwardLabel => 'Rewind';

  @override
  String get skipForwardLabel => 'Forward';

  @override
  String get accentThemeTitle => 'OLED Accent Theme';

  @override
  String get accentCinema => 'Cinema Red';

  @override
  String get accentGalaxy => 'Galaxy Blue';

  @override
  String get accentGold => 'Warm Gold';

  @override
  String get accentEmerald => 'Emerald Mint';

  @override
  String get accentCyan => 'Electric Cyan';

  @override
  String get accentViolet => 'Royal Violet';

  @override
  String get accentOrange => 'Sunset Orange';

  @override
  String get accentRose => 'Neon Rose';

  @override
  String get accentTitanium => 'Ice Titanium';

  @override
  String get skipSilenceActiveBadge => 'Skipping silence';

  @override
  String get languageSwitchLabel => 'العربية';

  @override
  String get statusSdrFallback => 'SDR Fallback';

  @override
  String get navHome => 'Home';

  @override
  String get navFolders => 'Folders';

  @override
  String get navAudio => 'Audio';

  @override
  String get navSettings => 'Settings';

  @override
  String get continueWatching => 'Continue Watching';

  @override
  String get allVideos => 'All Videos';

  @override
  String videosCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
      zero: '0 videos',
    );
    return '$_temp0';
  }

  @override
  String get searchHint => 'Search videos or folders…';

  @override
  String get filterAll => 'All';

  @override
  String get filterUnwatched => 'Unwatched';

  @override
  String get filterLong => '20m+';

  @override
  String get filterHd4k => '1080p / 4K';

  @override
  String get sortDateDesc => 'Newest';

  @override
  String get sortNameAsc => 'Name (A–Z)';

  @override
  String get sortDurationDesc => 'Longest';

  @override
  String get sortSizeDesc => 'Largest';

  @override
  String get sortRecentlyPlayed => 'Recently Played';

  @override
  String get emptyLibraryTitle => 'No videos found';

  @override
  String get emptyLibrarySubtitle =>
      'Add MP4 or MKV videos to your device or clear your active filter.';

  @override
  String get permissionTitle => 'Access Local Videos';

  @override
  String get permissionSubtitle =>
      'OH Player scans only videos stored on your device. Zero ads, zero uploads, 100% private.';

  @override
  String get permissionGrantBtn => 'Allow Video Access';

  @override
  String get permissionPickFile => 'Open a Single Video File';

  @override
  String get iosImportFiles => 'Import from Files';

  @override
  String get iosFilesHint =>
      'Drop MKV, MP4, SRT or MP3 files into On My iPhone → OH Player in the Files app.';

  @override
  String get sheetStartOver => 'Start Over';

  @override
  String get sheetMarkWatched => 'Mark Watched';

  @override
  String get sheetClose => 'Close';

  @override
  String get foldersTitle => 'Folders';

  @override
  String hiddenFoldersTitle(int count) {
    return 'Hidden Folders ($count)';
  }

  @override
  String get folderHide => 'Hide';

  @override
  String get folderRestore => 'Restore';

  @override
  String get folderEmptyTitle => 'No folders visible';

  @override
  String get folderEmptySubtitle =>
      'Check hidden folders below or grant video access.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get libraryPrefsTitle => 'Library Preferences';

  @override
  String get hideShortClipsTitle => 'Hide short clips (<5s)';

  @override
  String get hideShortClipsHint =>
      'Keeps status fragments and tiny clips out of your library';

  @override
  String get clearHistoryBtn => 'Clear Watch History';

  @override
  String get languageSectionTitle => 'App Language';

  @override
  String nextPhaseCta(String version) {
    return 'OH Player Version $version';
  }

  @override
  String get skipPickerBackwardTitle => 'Customize Rewind Seconds';

  @override
  String get skipPickerForwardTitle => 'Customize Forward Seconds';

  @override
  String get skipPickerSubtitle =>
      'Pick a preset or enter any custom value (1–300s). Double-tap uses this exact value.';

  @override
  String get skipPickerCustomHint => 'Custom seconds (1–300)';

  @override
  String get applyBtn => 'Apply';

  @override
  String get speedSheetTitle => 'Playback Speed';

  @override
  String resumedFromLabel(String time) {
    return 'Resumed from $time';
  }

  @override
  String holdSpeedBanner(String speed) {
    return '$speed Fast Forward';
  }

  @override
  String get hudExtraDim => 'Extra Dim';

  @override
  String get hudBoost => 'Boost';

  @override
  String get screenLockActive => 'Screen Locked';

  @override
  String get kidsLockActive => 'Kids Lock Active';

  @override
  String get holdToUnlock => 'Long-press to unlock';

  @override
  String get actionLock => 'Lock';

  @override
  String get actionSubtitles => 'Subtitles';

  @override
  String get actionAudioFx => 'Audio';

  @override
  String get actionResize => 'Aspect';

  @override
  String get actionMute => 'Mute';

  @override
  String get actionRotate => 'Rotate';

  @override
  String get actionPip => 'PiP';

  @override
  String get actionAudioBg => 'BG Audio';

  @override
  String get actionDecoder => 'Decoder';

  @override
  String get actionBarCustomizerTitle => 'Customize Action Bar';

  @override
  String get actionBarPreviewLabel => 'LIVE PLAYER BAR PREVIEW';

  @override
  String get resetDefault => 'Reset to Default';

  @override
  String get customizeBarHint =>
      'Show, hide & reorder buttons inside the player';

  @override
  String get holdSpeedTitle => 'Hold-to-Fast-Forward Speed';

  @override
  String get volumeBoostTitle => 'Volume Boost (up to 200%)';

  @override
  String get volumeBoostHint => 'Amplify quiet audio up to 200%';

  @override
  String get subNoneLoaded => 'No external subtitle loaded';

  @override
  String get subLoadExternal => 'Load Subtitle (.srt/.vtt/.ass)';

  @override
  String get subTurnOff => 'Turn Off';

  @override
  String get subSyncTitle => 'Subtitle Sync';

  @override
  String get subFontSize => 'Font Size';

  @override
  String get subColor => 'Subtitle Color';

  @override
  String get subBgOpacity => 'Background Opacity';

  @override
  String get audioModeTitle => 'Sound Enhancement Mode';

  @override
  String get audioModeStandard => 'Standard';

  @override
  String get audioModeDialogue => 'Dialogue Boost';

  @override
  String get audioModeNight => 'Night Mode';

  @override
  String get skipSilenceTitle => 'Skip Silence';

  @override
  String get skipSilenceHint => 'Ideal for lectures, courses & podcasts';

  @override
  String get btSyncTitle => 'Bluetooth A/V Sync';

  @override
  String get btSyncOffset => 'Audio Delay';

  @override
  String get skipIntroBtn => 'Skip Intro';

  @override
  String endsAtLabel(String time) {
    return 'Ends $time';
  }

  @override
  String get skipIntroPresetTitle => 'Skip Intro';

  @override
  String get skipIntroOff => 'Off';

  @override
  String get actionNightFilter => 'Night Filter';

  @override
  String get actionStats => 'Stats';

  @override
  String get statsSheetTitle => 'Playback Stats';

  @override
  String get statsResolution => 'Resolution';

  @override
  String get statsDecoder => 'Decoder';

  @override
  String get statsVideoCodec => 'Video Codec';

  @override
  String get statsAudioCodec => 'Audio Codec';

  @override
  String get statsRefreshDropped => 'Refresh & Drops';

  @override
  String get statsHdrCache => 'HDR & Cache';

  @override
  String get forceSdrTitle => 'Force SDR';

  @override
  String get forceSdrHint =>
      'Disable HDR tone-mapping if a movie looks too dark or bright';

  @override
  String get nightFilterTitle => 'Night Visual Filter';

  @override
  String get nightFilterHint =>
      'Warm amber veil for comfortable OLED viewing in the dark';

  @override
  String get autoPlayNextTitle => 'Auto-play Next Episode';

  @override
  String get actionTools => 'Tools';

  @override
  String get toolsSheetTitle => 'Power Tools';

  @override
  String get toolsTabTools => 'Tools';

  @override
  String get toolsTabBookmarks => 'Bookmarks';

  @override
  String get toolsTabChapters => 'Chapters';

  @override
  String get abRepeatTitle => 'A-B Repeat Loop';

  @override
  String get abSetA => 'Set A';

  @override
  String get abSetB => 'Set B';

  @override
  String get abClear => 'Clear';

  @override
  String get sleepTimerTitle => 'Sleep Timer';

  @override
  String get sleepOff => 'Off';

  @override
  String get sleepEndOfVideo => 'End of Video';

  @override
  String get flipTitle => 'Mirror / Flip';

  @override
  String get flipNone => 'Normal';

  @override
  String get flipH => 'Flip H';

  @override
  String get flipV => 'Flip V';

  @override
  String get flipBoth => 'Both';

  @override
  String get screenshotCaptureBtn => 'Capture Original Frame';

  @override
  String get bookmarkAddBtn => 'Add Bookmark Here';

  @override
  String get bookmarkEmpty =>
      'No bookmarks yet. Tap above to save the current scene.';

  @override
  String get chaptersEmpty => 'No chapters found in this video.';

  @override
  String get vaultTitle => 'Private Vault';

  @override
  String get vaultSubtitle =>
      'Protected with Biometrics or a salted 4-digit PIN (PBKDF2).';

  @override
  String get vaultConfirmPin => 'Confirm 4-digit PIN';

  @override
  String get vaultPinMismatch => 'PINs must match and be 4 digits.';

  @override
  String get vaultSetupBtn => 'Set Vault PIN';

  @override
  String vaultLockedOut(int seconds) {
    return 'Too many attempts. Try again in ${seconds}s.';
  }

  @override
  String get vaultUnlockBiometric => 'Unlock with Biometrics';

  @override
  String get vaultUnlockFaceId => 'Unlock with Face ID';

  @override
  String get vaultUnlockPin => 'Enter 4-digit PIN';

  @override
  String get vaultWrongPin => 'Incorrect PIN. Try again.';

  @override
  String get vaultEmpty => 'Your Private Vault is empty.';

  @override
  String get vaultLockNow => 'Lock Vault';

  @override
  String get catAll => 'All';

  @override
  String get catMovies => 'Movies';

  @override
  String get catSeries => 'Series';

  @override
  String get catMore => 'More';

  @override
  String get actionPlayNow => 'Play Now';

  @override
  String get actionResumeNow => 'Resume';

  @override
  String get moveToVault => 'Move to Private Vault';

  @override
  String episodesCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count eps',
      one: '1 ep',
      zero: '0 eps',
    );
    return '$_temp0';
  }

  @override
  String get audioSectionTitle => 'Audio Library';

  @override
  String get audioSectionToggle => 'Audio Section (Optional)';

  @override
  String get audioSectionHint =>
      'Show a dedicated Audio tab for local MP3, FLAC, M4A & podcasts';

  @override
  String get audioPermissionGrantBtn => 'Allow Audio Access';

  @override
  String get audioPermissionTitle => 'Access Local Audio';

  @override
  String get audioPermissionSubtitle =>
      'Grant audio access to browse and play music, lectures & podcasts offline.';

  @override
  String get audioEmpty => 'No local audio files found on this device.';

  @override
  String get subSecondaryTitle => 'Secondary Subtitle (Dual Sub)';

  @override
  String get subLoadSecondary => 'Add 2nd Sub (.srt/.vtt/.ass)';

  @override
  String get subTapToSync => 'Sync Here';

  @override
  String get subEmbeddedTracks => 'Embedded Subtitle Tracks';

  @override
  String get audioEmbeddedTracks => 'Audio Tracks';

  @override
  String get subOffTrack => 'Off';

  @override
  String get playbackErrorTitle => 'Could not play video';

  @override
  String get retryBtn => 'Retry';

  @override
  String get switchDecoderBtn => 'Switch Decoder';

  @override
  String get smartRewindTitle => 'Smart Rewind on Resume';

  @override
  String get smartRewindHint =>
      'Automatically rewind 2s after pausing longer than 30s';

  @override
  String get vaultChangePin => 'Change Vault PIN';

  @override
  String get clearHistoryConfirmTitle => 'Clear Watch History?';

  @override
  String get clearHistoryConfirmMsg =>
      'This removes saved playback positions for all videos. Your video files stay untouched.';

  @override
  String get cancelBtn => 'Cancel';

  @override
  String get resizeFit => 'Fit';

  @override
  String get resizeCrop => 'Crop';

  @override
  String get resizeStretch => 'Stretch';

  @override
  String get a11yPlay => 'Play';

  @override
  String get a11yPause => 'Pause';

  @override
  String a11yRewindSeconds(int seconds) {
    return 'Rewind $seconds seconds';
  }

  @override
  String a11yForwardSeconds(int seconds) {
    return 'Forward $seconds seconds';
  }

  @override
  String get actionMore => 'More';

  @override
  String get quickOptionsTitle => 'Quick Options';

  @override
  String get customizerTipBanner =>
      'Pick up to 5 buttons for the bottom bar (the rest stay inside ⋮ More). Long-press any item or tap ⓘ to see what it does.';

  @override
  String get customizerMaxHint =>
      'Showing first 5 enabled buttons in the bottom bar';

  @override
  String get descBtnLock =>
      'Lock touch controls so you never tap accidentally while watching.';

  @override
  String get descBtnSubtitles =>
      'Load SRT/VTT/ASS subtitles, Dual Sub, sync timing, and switch audio tracks.';

  @override
  String get descBtnAudioFx =>
      'Boost dialogue clarity, enable Night Mode audio, or skip silence.';

  @override
  String get descBtnSpeed =>
      'Change video playback speed from 0.25x up to 3.0x.';

  @override
  String get descBtnResize =>
      'Cycle screen fit mode: Fit, Crop (full screen), or Stretch.';

  @override
  String get descBtnMute => 'Instantly mute or unmute audio playback.';

  @override
  String get descBtnRotate =>
      'Manually switch between landscape and portrait orientation.';

  @override
  String get descBtnPip =>
      'Shrink video into a floating Picture-in-Picture window.';

  @override
  String get descBtnBackgroundAudio =>
      'Keep audio playing in the background when the screen is off.';

  @override
  String get descBtnDecoder =>
      'Switch engine between HW+ (auto), HW (fast), and SW (FFmpeg).';

  @override
  String get descBtnNightFilter =>
      'Add a warm amber veil for comfortable viewing in the dark.';

  @override
  String get descBtnStats =>
      'Show live resolution, codec, HDR mode, FPS, and dropped frames.';

  @override
  String get descBtnTools =>
      'Open A–B Repeat, Sleep Timer, Mirror/Flip, Screenshot & Bookmarks.';

  @override
  String get tipsTitle => 'Quick Guide to OH Player';

  @override
  String get tips1 =>
      'Long-press any player button or customizer item to see what it does.';

  @override
  String get tips2 =>
      'Long-press the 10s skip buttons to change jump seconds (1–300s).';

  @override
  String get tips3 =>
      'Swipe right for brightness, left for volume, double-tap right/left for ±10s, or hold video for 2x speed.';

  @override
  String get tips4 =>
      'Tap ⋮ More inside the player for Decoder (HW+/SW), Night Filter, A–B Repeat & Sleep Timer.';

  @override
  String get tipsGotIt => 'Got it';

  @override
  String get openQuickGuideBtn => 'Quick Tips & Help';

  @override
  String get bookmarkNameHint => 'Custom marker name';

  @override
  String get bookmarkSaveBtn => 'Save Marker';

  @override
  String get bookmarkRenameTitle => 'Rename Marker';

  @override
  String get audioDescStandard => 'Original unmodified audio output.';

  @override
  String get audioDescDialogue =>
      'Boosts human voice clarity and cuts low rumble.';

  @override
  String get audioDescNight =>
      'Compresses loud explosions and lifts quiet whispers.';

  @override
  String fileOpSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get fileOpSelectAll => 'All';

  @override
  String get fileOpMove => 'Move';

  @override
  String get fileOpVault => 'Vault';

  @override
  String get fileOpDelete => 'Delete';

  @override
  String get fileOpMoveToFolderTitle => 'Move to Folder';

  @override
  String get fileOpCreateFolder => 'Create New Folder';

  @override
  String get fileOpFolderNameHint => 'Folder name';

  @override
  String get fileOpCreateAndMove => 'Create & Move';

  @override
  String get fileOpDeleteConfirmTitle => 'Delete Videos?';

  @override
  String fileOpDeleteConfirmBody(int count) {
    return 'Permanently remove $count selected item(s) from this device?';
  }

  @override
  String get fileOpCancel => 'Cancel';

  @override
  String fileOpMovedSuccess(int count) {
    return 'Moved $count video(s)';
  }

  @override
  String fileOpDeletedSuccess(int count) {
    return 'Deleted $count video(s)';
  }

  @override
  String fileOpPartialFailure(int failed) {
    return 'Completed with $failed failed item(s)';
  }

  @override
  String get fileOpNoFolders => 'No folders available yet';

  @override
  String get zoomResetLabel => 'Reset';

  @override
  String statsDroppedShort(int count) {
    return '$count drop';
  }

  @override
  String get bookmarkDefaultScene => 'Scene';

  @override
  String get screenshotSaved => 'Saved to OH Player album';

  @override
  String get screenshotCaptured => 'Screenshot captured';

  @override
  String get screenshotUnavailable => 'Frame capture unavailable';

  @override
  String get screenshotPermissionDenied => 'Gallery permission denied';

  @override
  String get screenshotFailed => 'Failed to save frame';

  @override
  String get subtitleLoadFailed => 'Could not load subtitle file';

  @override
  String get defaultSpeakerName => 'Speaker';

  @override
  String get unknownArtistLabel => 'Unknown Artist';

  @override
  String get vaultPinChanged => 'Vault PIN updated';

  @override
  String get fileOpCreateFolderFailed => 'Could not create folder';

  @override
  String get fileOpFailed => 'Operation failed';

  @override
  String get bgAudioEnabledNotice => 'Background audio enabled';

  @override
  String get bgAudioDisabledNotice => 'Background audio stopped';

  @override
  String get audioSearchHint => 'Search audio, artist, album...';

  @override
  String get iosAudioEmptyHint =>
      'Import MP3, FLAC, M4A, or WAV files from the Files app.';

  @override
  String get sleepEndShort => 'END';

  @override
  String get clockAm => 'AM';

  @override
  String get clockPm => 'PM';

  @override
  String chapterNumber(int index) {
    return 'Chapter $index';
  }

  @override
  String get audioChannelStereo => 'Stereo';

  @override
  String get audioChannelMono => 'Mono';

  @override
  String get actionKidsLock => 'Kids Lock';

  @override
  String get vaultUnlockTouchId => 'Unlock with Touch ID';

  @override
  String get vaultRestoreToLibrary => 'Restore to Library';

  @override
  String get iosPhotosDeniedBanner =>
      'Photos library access is off. Enable it in Settings to see Photos videos.';

  @override
  String get openSettingsBtn => 'Settings';

  @override
  String get skipPickerInvalidRange => 'Enter 1-300 seconds';

  @override
  String get filterFavorites => 'Favorites';

  @override
  String get playlistsTitle => 'Playlists';

  @override
  String get playlistFavoritesTitle => 'Favorites';

  @override
  String get playlistCreateNew => 'New Playlist';

  @override
  String get playlistNameHint => 'Playlist name';

  @override
  String get playlistRename => 'Rename';

  @override
  String get playlistDelete => 'Delete';

  @override
  String get playlistPlayAll => 'Play All';

  @override
  String get playlistAddBtn => 'Add to Playlist';

  @override
  String get playlistAddedNotice => 'Added to playlist';

  @override
  String get playlistEmptyTitle => 'No playlists yet';

  @override
  String get playlistEmptySubtitle =>
      'Create a playlist to group videos and play them in order.';

  @override
  String get playlistItemsEmpty => 'No videos in this playlist yet.';

  @override
  String get favoriteAdd => 'Favorite';

  @override
  String get favoriteRemove => 'Unfavorite';

  @override
  String get sleepFadeOutTitle => 'Fade out audio (last 10s)';

  @override
  String get clipExportTitle => 'Export Clip';

  @override
  String get clipExportMp4Btn => 'Export MP4';

  @override
  String get clipExportGifBtn => 'Export GIF';

  @override
  String get clipExporting => 'Exporting...';

  @override
  String get clipExportSaved => 'Saved to OH Player album';

  @override
  String get clipExportDenied => 'Gallery permission denied';

  @override
  String get clipExportUnsupported => 'Clip export unavailable for this format';

  @override
  String get clipExportFailed => 'Could not export clip';

  @override
  String clipDurationSecLabel(int seconds) {
    return '${seconds}s';
  }

  @override
  String get libraryFilterSortBtn => 'Filter & Sort';

  @override
  String get librarySortTitle => 'Sort by';

  @override
  String get libraryFilterTitle => 'Filter';

  @override
  String get libraryRescanTitle => 'Rescan Device Videos';

  @override
  String get libraryRescanHint => 'Scan storage for newly added videos';

  @override
  String get libraryRescanDone => 'Library updated';

  @override
  String get videoMoreOptions => 'More options';

  @override
  String get videoLessOptions => 'Less options';

  @override
  String get foldersQuickSpaces => 'Collections & Privacy';

  @override
  String get foldersDeviceSection => 'Device Folders';

  @override
  String playlistsCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count playlists',
      one: '1 playlist',
      zero: '0 playlists',
    );
    return '$_temp0';
  }

  @override
  String favoritesCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count favorites',
      one: '1 favorite',
      zero: '0 favorites',
    );
    return '$_temp0';
  }

  @override
  String vaultSubtitleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'PIN & Biometrics · $count videos',
      one: 'PIN & Biometrics · 1 video',
      zero: 'PIN & Biometrics · 0 videos',
    );
    return '$_temp0';
  }

  @override
  String get playlistsYourSection => 'Your Playlists';

  @override
  String get favoritesEmptyHint =>
      'Tap Favorite on any video in your library to save it here for quick access.';

  @override
  String get playlistEmptyAddHint =>
      'Open any video menu in your library and choose Add to Playlist.';

  @override
  String get descBtnKidsLock =>
      'Lock screen and require long-press unlock for kids.';

  @override
  String get descBtnZoomReset => 'Return video zoom and pan back to 100%.';

  @override
  String get folderCreateNew => 'New Folder';

  @override
  String get folderAddVideos => 'Add Videos';

  @override
  String get folderAddVideosTitle => 'Add Videos to Folder';

  @override
  String folderAddSelectedCount(int count) {
    return 'Add ($count)';
  }

  @override
  String get folderCreatedSuccess => 'Folder created';

  @override
  String get folderEmptyAddHint =>
      'Add videos from your device library to organize them here.';

  @override
  String get folderNoMovableVideos =>
      'No other movable videos available on this device.';

  @override
  String get toolsDescQuickOptions =>
      'Extra playback controls not pinned to the bottom bar.';

  @override
  String get toolsDescAbRepeat =>
      'Loop any scene continuously between point A and point B.';

  @override
  String get toolsDescSleepTimer =>
      'Pause playback automatically after a set time or at video end.';

  @override
  String get toolsDescClipExport =>
      'Save a short MP4 video clip or animated GIF straight to your gallery.';

  @override
  String get toolsDescFlip =>
      'Mirror the video horizontally or vertically for dances & tutorials.';

  @override
  String get toolsDescScreenshot =>
      'Save the current raw video frame at full original resolution.';

  @override
  String get toolsDescStats =>
      'Inspect live resolution, codec, HDR, FPS & dropped frames.';

  @override
  String get folderViewFlat => 'Flat';

  @override
  String get folderViewTree => 'Tree';

  @override
  String get folderPinned => 'Pinned';

  @override
  String get folderPin => 'Pin to top';

  @override
  String get folderUnpin => 'Unpin';

  @override
  String get folderSettingsTitle => 'Folder Settings & Presets';

  @override
  String get folderTagLabel => 'Folder Tag';

  @override
  String get folderTagGeneral => 'General';

  @override
  String get folderTagSeries => 'Series';

  @override
  String get folderTagCourse => 'Course';

  @override
  String get folderTagMovies => 'Movies';

  @override
  String get folderTagFamily => 'Family';

  @override
  String get folderTagClips => 'Clips';

  @override
  String get folderRename => 'Rename Folder';

  @override
  String get folderRenamedSuccess => 'Folder renamed';

  @override
  String get folderRenamedAlias => 'Display name updated';

  @override
  String get folderDelete => 'Delete Folder';

  @override
  String get folderDeleteTitle => 'Delete Folder?';

  @override
  String folderDeleteSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0 · $size will be removed.';
  }

  @override
  String get folderDeleteEmptyOnly => 'Empty videos only';

  @override
  String get folderDeleteAll => 'Delete folder & all videos';

  @override
  String get folderDeleteAck => 'I understand these videos will be removed';

  @override
  String get folderDeletedSuccess => 'Folder deleted';

  @override
  String get folderLockVault => 'Lock entire folder in Vault';

  @override
  String get folderLockVaultHint =>
      'Hide this folder & all its videos behind your PIN';

  @override
  String get folderVaultLockedNotice => 'Folder locked in Private Vault';

  @override
  String get folderVaultUnlockedNotice => 'Folder unlocked from Private Vault';

  @override
  String get folderVaultPinRequired => 'Set up a Private Vault PIN first';

  @override
  String get folderPresetsTitle => 'Playback Presets';

  @override
  String get folderPresetDefaultSpeed => 'Default Speed';

  @override
  String get folderPresetAppDefault => 'Default';

  @override
  String get folderPresetAutoSilence => 'Auto Skip Silence';

  @override
  String get folderPresetAudioLang => 'Preferred Audio';

  @override
  String get folderPresetSubLang => 'Preferred Subtitle';

  @override
  String get folderPresetLangAuto => 'Auto';

  @override
  String get folderPresetLangArabic => 'Arabic';

  @override
  String get folderPresetLangEnglish => 'English';

  @override
  String get folderPresetLangOff => 'Off';

  @override
  String get folderTreeAll => 'All Folders';

  @override
  String get folderDangerZone => 'Folder Management';

  @override
  String get videoRename => 'Rename';

  @override
  String get videoRenameTitle => 'Rename Video';

  @override
  String get videoRenamedSuccess => 'Video renamed';

  @override
  String get videoRenamedAlias =>
      'Display name saved (original file protected)';

  @override
  String get videoResetAlias => 'Reset';

  @override
  String get storageCleanerTitle => 'Storage Cleaner';

  @override
  String get storageCleanerSubtitle =>
      'Find duplicates, large files & watched videos';

  @override
  String get storageCleanerTotalLibrary => 'Library Size';

  @override
  String get storageCleanerReclaimable => 'Reclaimable';

  @override
  String get storageCleanerTabDuplicates => 'Duplicates';

  @override
  String get storageCleanerTabLargest => 'Largest';

  @override
  String get storageCleanerTabWatched => 'Watched';

  @override
  String get storageCleanerKeepBadge => 'Keep';

  @override
  String storageCleanerFreeCta(String size, int count) {
    return 'Free $size ($count)';
  }

  @override
  String get storageCleanerNoDuplicates =>
      'No duplicate videos found — your storage is clean.';

  @override
  String get storageCleanerNoWatched => 'No completed videos to clean yet.';

  @override
  String get storageCleanerNoVideos => 'No videos in library yet.';

  @override
  String get storageCleanerConfirmTitle => 'Clean selected videos?';

  @override
  String storageCleanerConfirmMessage(int count, String size) {
    return 'Remove $count selected videos ($size) to free up space?';
  }

  @override
  String storageCleanerDone(String size, int count) {
    return 'Freed $size ($count videos)';
  }

  @override
  String get vaultLockedFoldersSection => 'Locked Folders';

  @override
  String get vaultUnlockFolder => 'Unlock';

  @override
  String get vaultCurrentPin => 'Current 4-digit PIN';

  @override
  String get vaultNewPin => 'New 4-digit PIN';

  @override
  String get vaultUnhideConfirmTitle => 'Restore to Library?';

  @override
  String vaultUnhideConfirmBody(String title) {
    return 'Move \"$title\" back to your public library?';
  }

  @override
  String vaultUnlockFolderConfirmBody(String name) {
    return 'Unlock folder \"$name\" and make its videos visible in the library?';
  }

  @override
  String get actionPlayAsAudio => 'Play as Audio-Only';

  @override
  String get actionExtractAudio => 'Extract Audio (.m4a)';

  @override
  String get audioExtractingNotice => 'Extracting audio track...';

  @override
  String get audioExtractedSuccess => 'Audio saved to your library';

  @override
  String get audioExtractFailed => 'Could not extract audio track';

  @override
  String get audioQueueTitle => 'Up Next Queue';

  @override
  String get audioQueueEmpty => 'Queue is empty';

  @override
  String get audioPlayNext => 'Play Next';

  @override
  String get audioAddToQueue => 'Add to Queue';

  @override
  String get audioAddedToQueue => 'Added to audio queue';

  @override
  String get audioClearUpcoming => 'Clear Upcoming';

  @override
  String get audioRepeatOff => 'Repeat Off';

  @override
  String get audioRepeatAll => 'Repeat All';

  @override
  String get audioRepeatOne => 'Repeat One';

  @override
  String get audioShuffleOn => 'Shuffle On';

  @override
  String get audioShuffleOff => 'Shuffle Off';

  @override
  String get audioSleepTimerTitle => 'Audio Sleep Timer';

  @override
  String get audioSleepOff => 'Off';

  @override
  String get audioSleepEndOfTrack => 'End of track';

  @override
  String get audioBookmarksTitle => 'Audio Bookmarks';

  @override
  String get audioBookmarkAdd => 'Save Current Moment';

  @override
  String get audioBookmarksEmpty => 'No bookmarks for this audio yet';

  @override
  String get audioSkipSilence => 'Skip Silence';

  @override
  String get audioPlayingVideoNotice => 'Playing video as audio-only';

  @override
  String get externalStorageTitle => 'USB OTG & SD Card';

  @override
  String get externalStorageSubtitle =>
      'Browse & play directly without copying';

  @override
  String get externalStoragePickFiles => 'Open from System Files / USB';

  @override
  String get externalStorageEmpty => 'No media files found in this folder';

  @override
  String get externalStorageNoVolumes =>
      'No external USB or SD storage detected';

  @override
  String get externalStorageDirectBadge => 'Direct Play';

  @override
  String get widgetPreviewTitle => 'Continue Watching Widget';

  @override
  String get widgetPreviewSubtitle =>
      'Add OH Player widget from your home screen';

  @override
  String get widgetPreviewEmpty =>
      'Play any video to populate your OLED widget';

  @override
  String get widgetSyncNow => 'Sync Widget';

  @override
  String get widgetSyncedNotice => 'Home screen widget updated';

  @override
  String get watchStatsTitle => 'Watch Stats & Insights';

  @override
  String get watchStatsTotalTime => 'Actual Watch Time';

  @override
  String get watchStatsSubtitle =>
      'Real playback time spent watching (excludes skips & pauses)';

  @override
  String get watchStatsCompleted => 'Completed';

  @override
  String get watchStatsTimeSaved => 'Time Saved';

  @override
  String get watchStatsLibraryCount => 'In Library';

  @override
  String get watchStatsBreakdown => 'Library Breakdown';

  @override
  String get watchStatsTopFolders => 'Top Folders';

  @override
  String get watchStatsEmpty =>
      'Start watching videos to build your local stats';

  @override
  String get gestureMapTitle => 'Visual Gesture Guide';

  @override
  String get gestureMapSubtitle => 'Tap any screen zone to learn its gesture';

  @override
  String get gestureZoneBrightness => 'Brightness';

  @override
  String get gestureZoneBrightnessDesc =>
      'Swipe up or down on the left side to adjust screen brightness & Extra-Dim.';

  @override
  String get gestureZoneVolume => 'Volume & Boost';

  @override
  String get gestureZoneVolumeDesc =>
      'Swipe up or down on the right side to adjust volume and up to 200% boost.';

  @override
  String get gestureZoneSeek => 'Precision Scrub';

  @override
  String get gestureZoneSeekDesc =>
      'Drag horizontally anywhere in the center to scrub with live time preview.';

  @override
  String get gestureZoneDoubleTap => 'Double-Tap Skip';

  @override
  String get gestureZoneDoubleTapDesc =>
      'Double-tap the right side to skip forward 10s, or the left side to rewind 10s.';

  @override
  String get gestureZoneHoldSpeed => 'Hold 2x & Pinch Zoom';

  @override
  String get gestureZoneHoldSpeedDesc =>
      'Press and hold for temporary 2x speed, or pinch with two fingers to zoom.';

  @override
  String get mediaInfoTitle => 'Media Info';

  @override
  String get mediaInfoResolution => 'Resolution';

  @override
  String get mediaInfoAspectRatio => 'Aspect Ratio';

  @override
  String get mediaInfoDuration => 'Duration';

  @override
  String get mediaInfoFileSize => 'File Size';

  @override
  String get mediaInfoBitrate => 'Est. Bitrate';

  @override
  String get mediaInfoContainer => 'Format / MIME';

  @override
  String get mediaInfoFolder => 'Folder';

  @override
  String get mediaInfoProgress => 'Watch Progress';

  @override
  String get mediaInfoSavedSpeed => 'Saved Speed';

  @override
  String get mediaInfoPath => 'File Path';

  @override
  String get mediaInfoCopyPath => 'Copy Path';

  @override
  String get mediaInfoPathCopied => 'Path copied to clipboard';

  @override
  String smartHintDuplicatesTitle(String size) {
    return 'Reclaim $size from duplicates';
  }

  @override
  String smartHintWatchedTitle(int count, String size) {
    return 'Clean $count watched videos ($size)';
  }

  @override
  String smartHintPresetTitle(String folder) {
    return 'Set speed preset for $folder';
  }

  @override
  String get smartHintOpenCleaner => 'Open Cleaner';

  @override
  String get smartHintConfigure => 'Configure';

  @override
  String get whatsNewTitle => 'What\'s New in OH Player';

  @override
  String whatsNewVersionBadge(Object version) {
    return 'Version $version';
  }

  @override
  String get layoutTwoColumns => '2 Columns';

  @override
  String get layoutThreeColumns => '3 Columns';

  @override
  String get layoutLibrary => 'Library';

  @override
  String get whatsNewBtn => 'What\'s New';

  @override
  String get whatsNewClose => 'Awesome';

  @override
  String get folderActionAddToPlaylist => 'Add to Playlist';

  @override
  String folderActionAddToPlaylistHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add all $count videos to a playlist',
      one: 'Add 1 video to a playlist',
    );
    return '$_temp0';
  }

  @override
  String get folderEmptyNoVideosHint => 'This folder has no videos yet';

  @override
  String get folderActionMove => 'Move Folder';

  @override
  String get folderActionMoveHint =>
      'Move folder and its videos to another location';

  @override
  String get folderMoveToTitle => 'Move Folder To';

  @override
  String get folderMovedSuccess => 'Folder moved';

  @override
  String get folderMoveInvalidDest => 'Cannot move a folder into itself';

  @override
  String get folderActionMoveToVault => 'Move to Private Vault';

  @override
  String get folderActionQuickPin => 'Pin';

  @override
  String get folderActionQuickUnpin => 'Unpin';

  @override
  String get folderActionQuickRename => 'Rename';

  @override
  String get folderActionQuickSettings => 'Settings';

  @override
  String get gestureCustomizerTitle => 'Customize Player Gestures';

  @override
  String get gestureCustomizerHint =>
      'Swap sides or assign Zoom, Speed, Brightness, Volume & more';

  @override
  String get gestureSideLeft => 'Left Side';

  @override
  String get gestureSideRight => 'Right Side';

  @override
  String get gestureSwapSidesBtn => 'Swap';

  @override
  String get gestureResetDefaultsBtn => 'Reset Defaults';

  @override
  String get gestureActionZoom => 'Zoom In / Out';

  @override
  String get gestureActionZoomDesc =>
      'Swipe to smoothly zoom the video between 100% and 400%.';

  @override
  String get gestureActionSpeed => 'Playback Speed';

  @override
  String get gestureActionSpeedDesc =>
      'Swipe to adjust playback speed smoothly from 0.25x to 3.0x.';

  @override
  String get gestureActionOff => 'Off';

  @override
  String get gestureActionOffDesc =>
      'Ignore swipes on this zone to prevent accidental touches.';

  @override
  String get gestureToggleDoubleTap => 'Double-Tap Skip';

  @override
  String get gestureToggleLongPress => 'Long-Press Fast Speed';

  @override
  String get gestureTogglePinchZoom => 'Pinch to Zoom';

  @override
  String get gestureChooseActionHint => 'Choose action for this zone:';

  @override
  String get folderHiddenBadge => 'Hidden';

  @override
  String get folderDeleteEmptyFolderHint => 'Remove this empty folder';

  @override
  String folderDeleteEmptyConfirmMsg(String name) {
    return 'Delete empty folder \"$name\"?';
  }

  @override
  String get widgetAddToHome => 'Add to Home Screen';

  @override
  String get widgetPinnedNotice => 'Widget pin dialog opened';

  @override
  String get widgetPinFallbackNotice =>
      'Long-press your home screen → Widgets → OH Player';

  @override
  String get widgetResumeCta => 'Resume';

  @override
  String get widgetOpenLibraryCta => 'Open Library';

  @override
  String get widgetEmptyTitle => 'Ready for Cinema';

  @override
  String widgetRemainingHours(int hours, int mins) {
    return '${hours}h ${mins}m left';
  }

  @override
  String widgetRemainingMins(int mins) {
    return '${mins}m left';
  }

  @override
  String widgetRemainingSecs(int secs) {
    return '${secs}s left';
  }

  @override
  String get widgetAlmostDone => 'Almost done';

  @override
  String pipRewindTooltip(int seconds) {
    return 'Rewind ${seconds}s';
  }

  @override
  String pipForwardTooltip(int seconds) {
    return 'Forward ${seconds}s';
  }

  @override
  String get pipSpeedTooltip => 'Cycle speed';

  @override
  String get pipExpandTooltip => 'Full screen';

  @override
  String get pipCloseTooltip => 'Close mini-player';

  @override
  String get pressBackAgainToExit => 'Press back again to exit';

  @override
  String get updateAvailableTitle => 'Update Available';

  @override
  String get updateUrgentBadge => 'Important Update';

  @override
  String get updateRoutineBadge => 'New Features';

  @override
  String get updateNowBtn => 'Update Now';

  @override
  String get updateLaterBtn => 'Later';

  @override
  String get updateDownloadInstallBtn => 'Download & Install';

  @override
  String get updateDownloadingLabel => 'Downloading update...';

  @override
  String get updateCancelDownloadBtn => 'Cancel Download';

  @override
  String get updateInstallNowBtn => 'Install Update';

  @override
  String get updatePermissionNeededTitle => 'Allow App Installs';

  @override
  String get updatePermissionNeededMsg =>
      'Enable \"Install unknown apps\" for OH Player so the downloaded update can be installed.';

  @override
  String get updateOpenPermissionSettingsBtn => 'Open Install Permission';

  @override
  String get updateCheckBtn => 'Check for Updates';

  @override
  String get updateCheckingLabel => 'Checking GitHub releases...';

  @override
  String updateUpToDateNotice(String version) {
    return 'You are on the latest version (v$version)';
  }

  @override
  String get updateCheckFailedNotice =>
      'Could not check for updates. Check your connection and try again.';

  @override
  String get updateDownloadFailedNotice => 'Download failed. Please try again.';

  @override
  String updateVersionTransition(String current, String latest) {
    return 'v$current → v$latest';
  }

  @override
  String updateApkVariantLabel(String variant) {
    return 'Package: $variant';
  }

  @override
  String get updatePrivacyNote =>
      'Downloads directly from GitHub (Elhendawy-1/OHPlayer). No personal data or media is ever shared.';

  @override
  String get audioPreviousTooltip => 'Previous track';

  @override
  String get audioNextTooltip => 'Next track';

  @override
  String get audioCloseTooltip => 'Close audio player';

  @override
  String get recycleBinTitle => 'Recycle Bin';

  @override
  String get recycleBinSubtitle =>
      'Items stay here for 30 days before automatic permanent deletion';

  @override
  String get recycleBinEmptyTitle => 'Recycle Bin is empty';

  @override
  String get recycleBinEmptySubtitle =>
      'Deleted videos, audio files, and folders are kept safely for 30 days.';

  @override
  String recycleBinRetentionDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'Expires today',
    );
    return '$_temp0';
  }

  @override
  String get recycleBinRestore => 'Restore';

  @override
  String get recycleBinRestoreSelected => 'Restore Selected';

  @override
  String get recycleBinRestoreAll => 'Restore All';

  @override
  String get recycleBinDeleteForever => 'Delete Forever';

  @override
  String get recycleBinEmptyAction => 'Empty Bin';

  @override
  String get recycleBinDeleteConfirmTitle => 'Delete Forever?';

  @override
  String recycleBinDeleteConfirmBody(int count) {
    return 'Permanently delete $count item(s)? This cannot be undone.';
  }

  @override
  String get recycleBinEmptyConfirmTitle => 'Empty Recycle Bin?';

  @override
  String recycleBinEmptyConfirmBody(int count, String size) {
    return 'Permanently erase all $count item(s) ($size)? This cannot be undone.';
  }

  @override
  String recycleBinMovedNotice(int count) {
    return 'Moved $count item(s) to Recycle Bin';
  }

  @override
  String recycleBinRestoredNotice(int count) {
    return 'Restored $count item(s)';
  }

  @override
  String recycleBinDeletedNotice(int count) {
    return 'Permanently deleted $count item(s)';
  }

  @override
  String recycleBinOriginalLocation(String path) {
    return 'Original: $path';
  }

  @override
  String get recycleBinTypeVideo => 'Video';

  @override
  String get recycleBinTypeAudio => 'Audio';

  @override
  String get recycleBinTypeFolder => 'Folder';

  @override
  String get recycleBinParentRecreated => 'Original folder was recreated';

  @override
  String get recycleBinExternalDisconnected =>
      'Original external storage is disconnected. Reconnect it or choose another location.';

  @override
  String get recycleBinPermissionExpired =>
      'Folder access permission expired. Re-grant access to restore here.';

  @override
  String get recycleBinRestoreToFallback => 'Choose Another Folder';

  @override
  String recycleBinItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get extStorageTypeUsbFlash => 'USB Flash Drive';

  @override
  String get extStorageTypeUsbOtg => 'USB OTG';

  @override
  String get extStorageTypeSdCard => 'SD Card';

  @override
  String get extStorageTypeExternalDrive => 'External Drive';

  @override
  String get extStorageTypeMtpPhone => 'Connected Phone (MTP)';

  @override
  String extStorageSpaceSummary(String free, String total) {
    return '$free free of $total';
  }

  @override
  String get extStorageConnectBtn => 'Connect Storage / Grant Folder Access';

  @override
  String get extStorageGrantedFolders => 'Connected Folders';

  @override
  String get extStorageRemoveGrant => 'Disconnect Folder';

  @override
  String get extStorageMtpBannerTitle => 'MTP Device Detected';

  @override
  String get extStorageMtpBannerBody =>
      'Use Android\'s system file picker to grant folder access or stream files directly from this connected phone.';

  @override
  String get extStorageDisconnectedBanner => 'External storage disconnected';

  @override
  String get extStorageReconnectedBanner => 'External storage connected';

  @override
  String get extStoragePlaybackInterrupted =>
      'Playback paused — external storage was disconnected.';

  @override
  String get extStorageRefresh => 'Refresh Drives';

  @override
  String get extStorageStreamingHint => 'Direct zero-copy streaming playback';

  @override
  String get fileOpCopy => 'Copy';

  @override
  String get fileOpCopyToFolderTitle => 'Copy to Folder';

  @override
  String fileOpCopiedSuccess(int count) {
    return 'Copied $count item(s)';
  }

  @override
  String get fileOpCreateHere => 'New Folder Here';

  @override
  String get fileOpDeselectAll => 'Deselect All';

  @override
  String get fileOpDoneSelection => 'Done';

  @override
  String get conflictDialogTitle => 'Name Conflict';

  @override
  String conflictDialogBody(String name) {
    return '\"$name\" already exists in the destination folder.';
  }

  @override
  String conflictDialogBatchBody(int count) {
    return '$count item(s) already exist in the destination folder.';
  }

  @override
  String get conflictActionReplace => 'Replace';

  @override
  String get conflictActionKeepBoth => 'Keep Both';

  @override
  String get conflictActionSkip => 'Skip';

  @override
  String get conflictApplyToAll => 'Apply to all conflicts';

  @override
  String get sortFieldName => 'Name';

  @override
  String get sortFieldDateCreated => 'Date Created';

  @override
  String get sortFieldDateModified => 'Date Modified';

  @override
  String get sortFieldDateAdded => 'Date Added';

  @override
  String get sortFieldSize => 'Size';

  @override
  String get sortFieldMediaType => 'File Type';

  @override
  String get sortFieldDuration => 'Duration';

  @override
  String get sortFieldRecentlyPlayed => 'Recently Played';

  @override
  String get sortDirectionAsc => 'Ascending';

  @override
  String get sortDirectionDesc => 'Descending';

  @override
  String folderInfoMediaSummary(int videos, int audios, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      videos,
      locale: localeName,
      other: '$videos videos',
      one: '1 video',
    );
    return '$_temp0 · $audios audio · $size';
  }

  @override
  String get folderInfoTitle => 'Folder Info';

  @override
  String get foldersRecycleBinTile => 'Recycle Bin';

  @override
  String get actionShare => 'Share';

  @override
  String actionShareSelected(int count) {
    return 'Share ($count)';
  }

  @override
  String get shareFolderTitle => 'Share Folder';

  @override
  String get shareFolderMediaFiles => 'Share Media Files';

  @override
  String get shareFolderAsZip => 'Share as ZIP Archive';

  @override
  String get shareCreatingZip => 'Creating ZIP archive...';

  @override
  String get shareZipFailed => 'Could not create ZIP archive';

  @override
  String get shareEmptyFolderNotice => 'No media files in this folder to share';

  @override
  String get shareFailedNotice => 'Could not share selected item(s)';

  @override
  String incomingSharedMediaNotice(int count) {
    return 'Opened $count shared item(s)';
  }

  @override
  String get audioTabTracks => 'Tracks';

  @override
  String get audioTabFolders => 'Audio Folders';

  @override
  String get audioTabPlaylists => 'Audio Playlists';

  @override
  String get audioManageFolders => 'Manage Audio Folders';

  @override
  String get audioFolderInclude => 'Include Folder';

  @override
  String get audioFolderExclude => 'Exclude Folder';

  @override
  String get audioFolderIncludedBadge => 'Included';

  @override
  String get audioFolderExcludedBadge => 'Excluded';

  @override
  String get audioPlaylistCreate => 'New Audio Playlist';

  @override
  String get audioPlaylistRename => 'Rename Audio Playlist';

  @override
  String get audioPlaylistDelete => 'Delete Audio Playlist';

  @override
  String get audioPlaylistAddBtn => 'Add to Audio Playlist';

  @override
  String get audioPlaylistEmpty => 'No audio playlists yet';

  @override
  String get audioMinDurationTitle => 'Hide short audio clips';

  @override
  String audioMinDurationValue(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Under ${seconds}s',
      zero: 'Off (show all)',
    );
    return '$_temp0';
  }

  @override
  String get audioLocalAlbumDefault => 'Local Audio';

  @override
  String get audioVideoSourceLabel => 'Video Audio';

  @override
  String get audioOpenContainingFolder => 'Open Containing Folder';

  @override
  String audioTracksCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
      zero: '0 tracks',
    );
    return '$_temp0';
  }

  @override
  String get collectionsTabFolders => 'Folders';

  @override
  String get collectionsTabPlaylists => 'Playlists';

  @override
  String get collectionsTabSmart => 'Smart Playlists';

  @override
  String get smartPlaylistRecentlyAdded => 'Recently Added';

  @override
  String get smartPlaylistUnwatched => 'Unwatched';

  @override
  String get smartPlaylistContinueWatching => 'Continue Watching';

  @override
  String get smartPlaylistUltraHd4k => '4K Ultra HD';

  @override
  String get smartPlaylistLongVideos => 'Long Videos (30m+)';

  @override
  String get playlistShuffleAll => 'Shuffle All';

  @override
  String get playlistDeleteConfirmTitle => 'Delete Playlist?';

  @override
  String playlistDeleteConfirmBody(String name) {
    return 'Delete \"$name\"? Your video and audio files stay untouched.';
  }

  @override
  String get playlistItemRemovedNotice => 'Removed from playlist';

  @override
  String get actionUndo => 'Undo';

  @override
  String get clipExportSettingsTitle => 'Export Settings';

  @override
  String get clipExportFormatLabel => 'Format';

  @override
  String get clipExportResolutionLabel => 'Resolution';

  @override
  String get clipExportResolutionOriginal => 'Original';

  @override
  String get clipExportFpsLabel => 'Frame Rate';

  @override
  String get clipExportQualityLabel => 'Quality';

  @override
  String get clipExportQualityLow => 'Low';

  @override
  String get clipExportQualityMedium => 'Medium';

  @override
  String get clipExportQualityHigh => 'High';

  @override
  String get clipExportBitrateLabel => 'Bitrate';

  @override
  String get clipExportModeFastRemux => 'Fast Remux (Lossless)';

  @override
  String get clipExportModeTranscode => 'Compatibility Transcode';

  @override
  String clipExportProgressPercent(int percent) {
    return 'Exporting $percent%';
  }

  @override
  String clipExportEtaRemaining(String time) {
    return '~$time remaining';
  }

  @override
  String get clipExportCancelBtn => 'Cancel Export';

  @override
  String get clipExportCancelledNotice => 'Export cancelled';

  @override
  String get clipExportBackgroundNotice =>
      'Export continues safely in the background';

  @override
  String get clipExportShareOutput => 'Share Output';

  @override
  String get widgetMaxItemsTitle => 'Widget History Items';

  @override
  String widgetMaxItemsHint(int count) {
    return 'Show up to $count recent videos & audio tracks';
  }

  @override
  String get widgetMediaHistorySubtitle =>
      'Browse recent video & audio history from your home screen';

  @override
  String get widgetPrevItemTooltip => 'Previous item';

  @override
  String get widgetNextItemTooltip => 'Next item';

  @override
  String get widgetAudioBadge => 'Audio';

  @override
  String get widgetVideoBadge => 'Video';

  @override
  String get autoCheckUpdatesTitle => 'Auto-Check Updates on Startup';

  @override
  String get autoCheckUpdatesHint =>
      'Turn off for strict 100% offline startup (manual check stays available)';

  @override
  String watchStatsUnitHours(int hours) {
    return '${hours}h';
  }

  @override
  String watchStatsUnitMins(int mins) {
    return '${mins}m';
  }

  @override
  String watchStatsUnitSecs(int secs) {
    return '${secs}s';
  }

  @override
  String get quickProfilesTitle => 'Quick Profiles';

  @override
  String get quickProfilesSubtitle =>
      'Apply curated playback presets in one tap';

  @override
  String get quickProfileDefault => 'Default';

  @override
  String get quickProfileStudy => 'Study';

  @override
  String get quickProfileNight => 'Night';

  @override
  String quickProfileAppliedNotice(String profile) {
    return 'Applied $profile profile';
  }

  @override
  String get courseProgressTitle => 'Course Progress';

  @override
  String courseProgressRemainingAtSpeed(String time, String speed) {
    return '$time left at $speed';
  }

  @override
  String get universalSearchHint =>
      'Search videos, audio, folders, playlists, subtitles...';

  @override
  String get universalSearchPrompt =>
      'Instant offline search across your library, including audio, bookmarks & subtitle text';

  @override
  String get universalSearchNoResults => 'No matching results';

  @override
  String get universalSearchAudioBadge => 'Audio';

  @override
  String get skipSilenceSensitivityLabel => 'Sensitivity';

  @override
  String get skipSilenceSensitivityLow => 'Low';

  @override
  String get skipSilenceSensitivityBalanced => 'Balanced';

  @override
  String get skipSilenceSensitivityHigh => 'High';

  @override
  String get skipSilenceMinDurationLabel => 'Minimum Silence Duration';

  @override
  String get skipSilenceRetainedPauseLabel => 'Natural Pause Retained';

  @override
  String get skipSilenceSpeechPaddingLabel => 'Speech Padding';

  @override
  String get skipSilenceMusicAwareTitle => 'Music-Aware Protection';

  @override
  String get skipSilenceMusicAwareHint =>
      'Prevents skipping quiet music or ambient passages';

  @override
  String get skipSilenceResetBtn => 'Reset Skip Silence Defaults';

  @override
  String get tasksCenterTitle => 'Background Tasks';

  @override
  String get tasksActiveTab => 'Active';

  @override
  String get tasksCompletedTab => 'Completed';

  @override
  String get tasksClearCompleted => 'Clear Completed';

  @override
  String get tasksEmptyTitle => 'No background tasks';

  @override
  String get tasksEmptySubtitle =>
      'Exports, conversions, and downloads will appear here.';

  @override
  String get taskStatusQueued => 'Queued';

  @override
  String get taskStatusPreparing => 'Preparing';

  @override
  String get taskStatusRunning => 'Running';

  @override
  String get taskStatusPaused => 'Paused';

  @override
  String get taskStatusCompleted => 'Completed';

  @override
  String get taskStatusFailed => 'Failed';

  @override
  String get taskStatusCancelled => 'Cancelled';

  @override
  String get taskActionPause => 'Pause';

  @override
  String get taskActionResume => 'Resume';

  @override
  String get taskActionCancel => 'Cancel';

  @override
  String get taskActionRetry => 'Retry';

  @override
  String get taskActionDismiss => 'Dismiss';

  @override
  String get updateDownloadPause => 'Pause';

  @override
  String get updateDownloadResume => 'Resume';

  @override
  String get updateDownloadSpeed => 'Speed';

  @override
  String get updateDownloadEta => 'ETA';

  @override
  String get updateStorageRequired => 'Storage required';

  @override
  String get updateDownloadBackgroundHint =>
      'Download continues safely in the background';

  @override
  String get updateDownloadInBrowserBtn => 'Download in Browser';

  @override
  String get updateDownloadInBrowserHint =>
      'Opens official GitHub release in your browser';

  @override
  String get updateBrowserOpenFailedNotice =>
      'Could not open browser. Try downloading in-app.';

  @override
  String get updateInsufficientStorageNotice =>
      'Not enough storage space to download this update.';

  @override
  String get updateVerificationFailedNotice =>
      'Update verification failed. Please retry or download in browser.';

  @override
  String get themeModeTitle => 'Theme Mode';

  @override
  String get themeModeSystem => 'System';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Studio Dark';

  @override
  String get themeModeAmoled => 'AMOLED Black';

  @override
  String get themeCustomAccent => 'Custom Accent';

  @override
  String get themeDynamicColor => 'Dynamic Color';

  @override
  String get themeHighContrast => 'High Contrast';

  @override
  String get themeResetBtn => 'Reset Appearance Defaults';

  @override
  String get layoutCustomizationTitle => 'Layout & Library';

  @override
  String get layoutViewModeGrid => 'Grid View';

  @override
  String get layoutViewModeList => 'List View';

  @override
  String get layoutGridColumns => 'Grid Columns';

  @override
  String get layoutDensityTitle => 'Density';

  @override
  String get layoutDensityComfortable => 'Comfortable';

  @override
  String get layoutDensityCompact => 'Compact';

  @override
  String get layoutThumbnailSize => 'Thumbnail Size';

  @override
  String get layoutThumbSmall => 'Small';

  @override
  String get layoutThumbMedium => 'Medium';

  @override
  String get layoutThumbLarge => 'Large';

  @override
  String get layoutMetadataTitle => 'Card Metadata';

  @override
  String get layoutDefaultTab => 'Default Landing Tab';

  @override
  String get layoutNavBarStyle => 'Navigation Bar Style';

  @override
  String get layoutNavFloating => 'Floating Pill';

  @override
  String get layoutNavDocked => 'Docked Bar';

  @override
  String get layoutResetBtn => 'Reset Layout Defaults';

  @override
  String get audioPlayerTitle => 'Now Playing';

  @override
  String get audioPlayerLyrics => 'Lyrics';

  @override
  String get audioPlayerQueue => 'Queue';

  @override
  String get audioPlayerShuffle => 'Shuffle';

  @override
  String get audioPlayerRepeat => 'Repeat';

  @override
  String get trashModeNative => 'System Trash';

  @override
  String get trashModeAppStaged => 'App Recycle Bin';

  @override
  String get trashModePermanent => 'Permanent Delete';

  @override
  String get settingsCatAppearance => 'Appearance & Layout';

  @override
  String get settingsCatPlayback => 'Playback & Controls';

  @override
  String get settingsCatAudio => 'Audio & Silence';

  @override
  String get settingsCatLibrary => 'Library & Storage';

  @override
  String get settingsCatIntelligence => 'Subtitles & Speech';

  @override
  String get settingsCatSystem => 'Tasks, Privacy & Updates';

  @override
  String get clipExportFormatGif => 'Animated GIF';

  @override
  String get clipExportFormatMp4 => 'MP4 Video';

  @override
  String get clipExportQuality => 'Quality';

  @override
  String get clipExportFps => 'Frame Rate';

  @override
  String get clipExportStartBtn => 'Start Export';

  @override
  String get clipExportBurnSubs => 'Burn Subtitles';

  @override
  String get settingsSectionAppearanceLayout => 'Appearance & Layout';

  @override
  String get settingsSectionPlaybackVideo => 'Playback & Video';

  @override
  String get settingsSectionAudioSkipSilence => 'Audio & Skip Silence';

  @override
  String get settingsSectionMediaLibraryStorage => 'Media Library & Storage';

  @override
  String get settingsSectionSystemUpdates => 'System & Updates';

  @override
  String get settingsSectionStatsDiagnostics => 'Stats & Diagnostics';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get skipSilenceSettingsTitle => 'Skip Silence Settings';

  @override
  String get tasksRecentTab => 'Recent';

  @override
  String get tasksOpenOutput => 'Open Output';

  @override
  String get appearanceDynamicColorHint =>
      'Adapt accent palette to your system wallpaper';

  @override
  String get appearanceHighContrastHint =>
      'Increase border and text contrast across all screens';

  @override
  String wcagContrastBadge(String ratio) {
    return 'WCAG $ratio:1';
  }

  @override
  String get colorHueLabel => 'Hue';

  @override
  String get colorSaturationLabel => 'Saturation';

  @override
  String get colorLightnessLabel => 'Lightness';

  @override
  String get colorHexLabel => 'Hex';

  @override
  String get layoutDensitySpacious => 'Spacious';

  @override
  String get layoutDefaultLibraryView => 'Default Library View';

  @override
  String get layoutMetaDuration => 'Duration';

  @override
  String get layoutMetaSize => 'File Size';

  @override
  String get layoutMetaResolution => 'Resolution';

  @override
  String get layoutMetaFolder => 'Folder Name';

  @override
  String get resetToDefaultsBtn => 'Reset to Defaults';

  @override
  String get resetToDefaultsConfirmTitle => 'Reset to Defaults?';

  @override
  String get resetToDefaultsConfirmBody =>
      'This will restore default settings for this section.';

  @override
  String get skipSilenceEnableTitle => 'Enable Skip Silence';

  @override
  String get skipSilenceSensitivityConservative => 'Conservative';

  @override
  String get skipSilenceSensitivityAggressive => 'Aggressive';

  @override
  String get skipSilenceRetainedNaturalPause => 'Retained Natural Pause';

  @override
  String get skipSilenceSpeechPreservationPadding =>
      'Speech Preservation Padding';

  @override
  String get skipSilenceRestoreDefaultsBtn => 'Restore Defaults';

  @override
  String get settingsHelp => 'Help & shortcuts';

  @override
  String get settingsGuideHint => 'Learn the playback controls';

  @override
  String get settingsGestureHint => 'Seek, volume and brightness';

  @override
  String get settingsTasks => 'Background Tasks';

  @override
  String get settingsTasksHint => 'Exports and updates';

  @override
  String get settingsAppearanceTitle => 'Theme, Accent & Layout';

  @override
  String get audioQueuesTitle => 'Audio Queues';

  @override
  String get audioManageQueues => 'Manage Queues';

  @override
  String get audioNewQueue => 'New Queue';

  @override
  String get audioQueueNameHint => 'Queue name';

  @override
  String get audioQueueSwitch => 'Switch';

  @override
  String get audioQueueRename => 'Rename';

  @override
  String get audioQueueMergeInto => 'Merge into...';

  @override
  String get audioQueueReplaceWith => 'Replace with...';

  @override
  String get audioQueueDelete => 'Delete';

  @override
  String get audioQueueDeleteConfirmTitle => 'Delete Queue?';

  @override
  String audioQueueDeleteConfirmBody(String name) {
    return 'Delete queue \"$name\"?';
  }

  @override
  String get audioQueueLimitReached => 'Maximum limit reached (20/20 queues)';

  @override
  String audioQueueCountBadge(int count, int max) {
    return '$count/$max';
  }

  @override
  String get audioQueueActiveBadge => 'Active';

  @override
  String get audioQueueEmptyTracks => 'No tracks in this queue';

  @override
  String audioQueueLastPlayedAt(String title, String position) {
    return 'Last: $title · $position';
  }

  @override
  String get audioQueueMergeTargetTitle => 'Merge Into Queue';

  @override
  String get audioQueueReplaceTargetTitle => 'Replace With Queue';

  @override
  String audioQueueMergedNotice(String name) {
    return 'Merged into \"$name\"';
  }

  @override
  String audioQueueReplacedNotice(String name) {
    return 'Replaced \"$name\"';
  }

  @override
  String audioQueueCreatedNotice(String name) {
    return 'Created queue \"$name\"';
  }

  @override
  String get audioQueueNoOtherQueues => 'Create another queue first';

  @override
  String get audioTuneTitle => 'Audio Tuning & Normalization';

  @override
  String get audioTransitionSectionTitle => 'Gapless & Crossfade';

  @override
  String get audioGaplessTitle => 'Gapless Playback';

  @override
  String get audioGaplessHint =>
      'Seamless transitions between consecutive tracks';

  @override
  String get audioCrossfadeTitle => 'Crossfade Duration';

  @override
  String get audioCrossfadeHint =>
      'Smoothly blend the end of one track into the next';

  @override
  String get audioCrossfadeOff => 'Off';

  @override
  String audioCrossfadeSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get audioAbRepeatTitle => 'A–B Repeat';

  @override
  String get audioAbSetA => 'Set A';

  @override
  String get audioAbSetB => 'Set B';

  @override
  String get audioAbClear => 'Clear A–B';

  @override
  String audioAbBadgeRange(String start, String end) {
    return 'A $start → B $end';
  }

  @override
  String get audioSleepCustomDuration => 'Custom Duration';

  @override
  String get audioSleepHoursLabel => 'Hours';

  @override
  String get audioSleepMinutesLabel => 'Minutes';

  @override
  String get audioSleepAfterTracks => 'Stop After Tracks';

  @override
  String get audioSleepTracksLabel => 'Tracks';

  @override
  String audioSleepTrackCountUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0';
  }

  @override
  String get audioSleepWhenTimerEnds => 'When Timer Ends';

  @override
  String get audioSleepActionPause => 'Pause playback';

  @override
  String get audioSleepActionStopService => 'Stop & close audio service';

  @override
  String audioSleepRemainingLabel(String value) {
    return 'Remaining: $value';
  }

  @override
  String get audioSpeedPitchTitle => 'Speed, Pitch & Folder Speed';

  @override
  String get audioSpeedLabel => 'Playback Speed';

  @override
  String get audioPitchLabel => 'Pitch';

  @override
  String audioPitchSemitones(String semitones) {
    return '$semitones st';
  }

  @override
  String get audioPitchReset => 'Reset 1.0x';

  @override
  String get audioFolderSpeedSectionTitle => 'Folder Speed';

  @override
  String audioFolderSpeedSave(String folder) {
    return 'Save speed for \"$folder\"';
  }

  @override
  String get audioFolderSpeedClear => 'Clear folder speed';

  @override
  String get audioFolderSpeedActiveBadge => 'Folder speed';

  @override
  String get audioFolderSpeedSetBtn => 'Folder Speed';

  @override
  String audioFolderSpeedDialogTitle(String folder) {
    return 'Speed for \"$folder\"';
  }

  @override
  String get audioFolderSpeedDefaultOption => 'App Default';

  @override
  String get audioDefaultSpeedTitle => 'Default Audio Speed';

  @override
  String get audioDefaultSpeedHint =>
      'Applied when tracks have no folder or saved speed';

  @override
  String get audioNormalizationTitle => 'Volume Normalization (ReplayGain)';

  @override
  String get audioNormalizationHint =>
      'Balance loudness across quiet and loud tracks';

  @override
  String get audioNormModeOff => 'Off';

  @override
  String get audioNormModeTrack => 'Track';

  @override
  String get audioNormModeAlbum => 'Album';

  @override
  String get audioReplayGainPreamp => 'ReplayGain Preamp';

  @override
  String get audioReplayGainFallback => 'Fallback Gain (Untagged)';

  @override
  String get audioAutoAnalyzeLoudness => 'Auto-Analyze Track Loudness';

  @override
  String get audioAutoAnalyzeLoudnessHint =>
      'Measure RMS loudness automatically when ReplayGain tags are missing';

  @override
  String get audioPreventClipping => 'Prevent Clipping';

  @override
  String get audioPreventClippingHint =>
      'Limit gain to avoid digital distortion on loud peaks';

  @override
  String get audioNormBadgeOff => 'Norm: Off';

  @override
  String get audioNormBadgeAnalyzing => 'Analyzing loudness...';

  @override
  String audioNormBadgeReplayGain(String gain) {
    return 'ReplayGain $gain';
  }

  @override
  String get watchStatsTabVideo => 'Video Stats';

  @override
  String get watchStatsTabAudio => 'Audio Stats';

  @override
  String get audioStatsTitle => 'Audio Listening Stats';

  @override
  String get audioStatsTotalTime => 'Actual Listening Time';

  @override
  String get audioStatsSubtitle =>
      'Real audio playback time (excludes pauses & seeks)';

  @override
  String get audioStatsPlayCount => 'Plays';

  @override
  String audioStatsPlaysUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plays',
      one: '1 play',
    );
    return '$_temp0';
  }

  @override
  String get audioStatsTracksPlayed => 'Tracks Played';

  @override
  String get audioStatsTopTracks => 'Top Tracks';

  @override
  String get audioStatsTopFolders => 'Top Audio Folders';

  @override
  String get audioStatsFilterWeek => 'Week';

  @override
  String get audioStatsFilterMonth => 'Month';

  @override
  String get audioStatsFilterYear => 'Year';

  @override
  String get audioStatsFilterAll => 'All';

  @override
  String get audioStatsExportCsv => 'Export CSV';

  @override
  String get audioStatsExportSuccess => 'Audio stats CSV exported';

  @override
  String get audioStatsExportFailed => 'Could not export audio stats CSV';

  @override
  String get audioStatsEmpty =>
      'Listen to audio tracks to build your local stats';

  @override
  String audioStatsHoursSuffix(String hours) {
    return '$hours hrs';
  }

  @override
  String get audioFavoriteAdd => 'Add to Favorites';

  @override
  String get audioFavoriteRemove => 'Remove from Favorites';

  @override
  String get audioFavoritesEmpty =>
      'No favorite tracks yet. Tap the heart icon on any track to add it here.';

  @override
  String get audioFavoritesCategoryEmpty =>
      'No favorite tracks in this category yet.';

  @override
  String get audioFavoritesAllChip => 'All';

  @override
  String get audioFavoritesManageCategories => 'Manage Categories';

  @override
  String get audioFavoritesNewCategory => 'New Category';

  @override
  String updateAvailableToast(String version) {
    return 'Update v$version is available';
  }

  @override
  String get audioTabArtists => 'Artists';

  @override
  String get audioTabAlbums => 'Albums';

  @override
  String get audioTabGenres => 'Genres';

  @override
  String get audioTabFavorites => 'Favorites';

  @override
  String get audioSplitArtistsTitle => 'Split Multi-Artist Tags';

  @override
  String get audioSplitArtistsSubtitle =>
      'List collaborating artists separately under Artists';

  @override
  String get audioArtistDelimitersLabel => 'Artist Delimiters';

  @override
  String get audioIgnoreArticlesTitle => 'Ignore Leading Articles';

  @override
  String get audioIgnoreArticlesSubtitle =>
      'Sort ignoring leading \"The\", \"A\", \"An\", and \"ال\"';

  @override
  String get audioTagBrowseEmpty => 'No matching items found';

  @override
  String audioArtistsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artists',
      one: '1 artist',
      zero: '0 artists',
    );
    return '$_temp0';
  }

  @override
  String audioAlbumsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
      zero: '0 albums',
    );
    return '$_temp0';
  }

  @override
  String audioGenresCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count genres',
      one: '1 genre',
      zero: '0 genres',
    );
    return '$_temp0';
  }

  @override
  String audioTracksCountSimple(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
      zero: '0 tracks',
    );
    return '$_temp0';
  }

  @override
  String get audioAutoPlaylistsSection => 'Auto Playlists';

  @override
  String get audioSmartMostPlayed => 'Most Played';

  @override
  String get audioSmartRecentlyPlayed => 'Recently Played';

  @override
  String get audioSmartRecentlyAdded => 'Recently Added';

  @override
  String get audioSmartNeverPlayed => 'Never Played';

  @override
  String get audioSmartSaveAsPlaylist => 'Save as Playlist';

  @override
  String audioSmartSavedNotice(String name) {
    return 'Saved \"$name\" to Audio Playlists';
  }

  @override
  String get audioSmartEmptyState => 'No tracks match this smart playlist yet';

  @override
  String get audioLyricsTitle => 'Lyrics';

  @override
  String get audioLyricsSyncedBadge => 'Synced .lrc';

  @override
  String get audioLyricsPlainBadge => 'Plain text';

  @override
  String get audioLyricsEmpty =>
      'No lyrics found for this track. Tap Edit to add or sync lyrics.';

  @override
  String get audioLyricsEditAction => 'Edit Lyrics';

  @override
  String get audioLyricsSaveAction => 'Save';

  @override
  String get audioLyricsExportLrc => 'Export .lrc';

  @override
  String get audioLyricsSavedNotice => 'Lyrics saved';

  @override
  String get audioLyricsStampNow => 'Stamp Now';

  @override
  String audioLyricsOffsetLabel(String offset) {
    return 'Offset: $offset';
  }

  @override
  String get audioLyricsAbSelectMode => 'Loop Lines A–B';

  @override
  String get audioLyricsAbPickStart => 'Tap start line (A)';

  @override
  String get audioLyricsAbPickEnd => 'Tap end line (B)';

  @override
  String audioLyricsAbActiveLines(int start, int end) {
    return 'Looping lines $start–$end';
  }

  @override
  String get audioLyricsAbClear => 'Clear A–B';

  @override
  String get audioLyricsTapToSeekHint => 'Tap any line to seek';

  @override
  String get mediaActionEditTags => 'Edit Tags';

  @override
  String get mediaActionCutAudio => 'Cut Audio';

  @override
  String get mediaActionViewCover => 'View Cover Art';

  @override
  String get mediaActionPinShortcut => 'Pin to Home Screen';

  @override
  String get audioTagEditorTitle => 'Edit Audio Tags';

  @override
  String audioTagBatchTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Edit Tags ($count tracks)',
      one: 'Edit Tags (1 track)',
    );
    return '$_temp0';
  }

  @override
  String get audioTagKeepExisting => 'Keep existing';

  @override
  String get audioTagFieldTitle => 'Title';

  @override
  String get audioTagFieldArtist => 'Artist';

  @override
  String get audioTagFieldAlbum => 'Album';

  @override
  String get audioTagFieldAlbumArtist => 'Album Artist';

  @override
  String get audioTagFieldGenre => 'Genre';

  @override
  String get audioTagFieldYear => 'Year';

  @override
  String get audioTagFieldTrackNo => 'Track #';

  @override
  String get audioTagFieldComment => 'Comment';

  @override
  String get audioTagChangeCover => 'Change Cover';

  @override
  String get audioTagRemoveCover => 'Remove Cover';

  @override
  String get audioTagSaveSuccessFile => 'Tags saved to audio file';

  @override
  String get audioTagSaveSuccessLibrary => 'Tags updated in library';

  @override
  String get audioCoverViewerTitle => 'Album Artwork';

  @override
  String get audioCoverSaveGallery => 'Save to Gallery';

  @override
  String get audioCoverSavedGallery => 'Cover saved to Gallery';

  @override
  String get audioCoverNoArtwork => 'No embedded cover artwork';

  @override
  String get audioCutterTitle => 'Audio Cutter';

  @override
  String get audioCutterStartLabel => 'Start';

  @override
  String get audioCutterEndLabel => 'End';

  @override
  String get audioCutterSelectedDuration => 'Selected';

  @override
  String get audioCutterPreviewSelection => 'Preview Selection';

  @override
  String get audioCutterStopPreview => 'Stop Preview';

  @override
  String get audioCutterFadeIn => 'Fade In';

  @override
  String get audioCutterFadeOut => 'Fade Out';

  @override
  String get audioCutterFormatLabel => 'Output Format';

  @override
  String get audioCutterOutputName => 'Output File Name';

  @override
  String get audioCutterExportAction => 'Export Cut';

  @override
  String get audioCutterExporting => 'Exporting audio cut...';

  @override
  String audioCutterExportSuccess(String path) {
    return 'Saved cut to $path';
  }

  @override
  String get audioCutterExportFailed => 'Could not export audio cut';

  @override
  String get audioCutterInvalidRange =>
      'Selection must be at least 0.5 seconds';

  @override
  String get audioFoldersFlatView => 'Flat Folders';

  @override
  String get audioFoldersTreeView => 'Folder Tree';

  @override
  String get audioFolderRenameTitle => 'Rename Audio Folder';

  @override
  String get audioFolderRenameHint => 'Folder name';

  @override
  String audioFolderRenamedSuccess(String name) {
    return 'Folder renamed to \"$name\"';
  }

  @override
  String audioFolderSubfoldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subfolders',
      one: '1 subfolder',
      zero: '0 folders',
    );
    return '$_temp0';
  }

  @override
  String get audioCustomizeTabsTitle => 'Customize Audio';

  @override
  String get audioCustomizeTabsSubtitle =>
      'Reorder or hide tabs, tag rules, and notification buttons';

  @override
  String get audioCustomizeTabsReset => 'Reset Default';

  @override
  String get audioCustomizeTabsMinOneError =>
      'At least one tab must remain visible';

  @override
  String get audioCustomizeNotificationTitle =>
      'Media Notification & Lockscreen';

  @override
  String get audioNotifShowFavorite => 'Show Favorite Heart';

  @override
  String get audioNotifShowShuffle => 'Show Shuffle Button';

  @override
  String get audioNotifShowRepeat => 'Show Repeat Button';

  @override
  String get selectionInvert => 'Invert Selection';

  @override
  String audioShortcutPinned(String label) {
    return 'Shortcut \"$label\" added to Home Screen';
  }

  @override
  String get audioShortcutUnsupported =>
      'Pinned shortcuts are not supported on this launcher';

  @override
  String get actionOpenWith => 'Open with...';

  @override
  String recycleBinDeletePrompt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count items to Recycle Bin?',
      one: 'Move 1 item to Recycle Bin?',
    );
    return '$_temp0';
  }

  @override
  String get folderOpenSubfolder => 'Open folder';

  @override
  String get playlistRemoveItem => 'Remove from playlist';

  @override
  String get extStorageForwardTooltip => 'Forward';

  @override
  String get unknownAlbumLabel => 'Unknown Album';

  @override
  String get unknownGenreLabel => 'Unknown Genre';

  @override
  String get backgroundTasksTitle => 'Background Tasks';

  @override
  String backgroundTasksActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active',
      one: '1 active',
    );
    return '$_temp0';
  }

  @override
  String backgroundTasksTotalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count total',
      one: '1 total',
      zero: 'No tasks',
    );
    return '$_temp0';
  }

  @override
  String get backgroundTasksEmpty => 'No background tasks yet.';

  @override
  String get backgroundTasksClearCompleted => 'Clear Completed';

  @override
  String get taskStatusActive => 'Active';

  @override
  String taskEtaSeconds(int seconds) {
    return '${seconds}s left';
  }

  @override
  String taskEtaMinutesSeconds(int minutes, int seconds) {
    return '${minutes}m ${seconds}s left';
  }

  @override
  String get deviceGalleryTrash => 'System Trash';

  @override
  String get ohPlayerTrash => 'OH Player Recycle Bin';

  @override
  String get deleteForeverAction => 'Delete Forever';

  @override
  String get internalStorageLabel => 'Internal Storage';

  @override
  String get folderNoMediaFiles => 'No media files in this folder';

  @override
  String get playlistsLogicalHint =>
      'Playlists organize shortcuts — your media files stay untouched.';

  @override
  String get audioAddFavorite => 'Add to Favorites';

  @override
  String get audioRemoveFavorite => 'Remove from Favorites';

  @override
  String get audioSetCustomCover => 'Set Custom Cover';

  @override
  String get audioFavoriteCategoriesTitle => 'Favorite Categories';

  @override
  String get audioWriteTagsToFile => 'Write tags to audio file';

  @override
  String get audioWriteTagsToFileSubtitle =>
      'Updates embedded ID3 tags when file is writable';

  @override
  String get audioLyricsEditorHint =>
      'Paste or type lyrics (supports [mm:ss.xx] timestamps)';

  @override
  String get audioCutterErrorRange => 'Invalid trim range selected';

  @override
  String get audioCutterErrorProcess => 'Could not process this audio track';

  @override
  String get audioCutterErrorSave => 'Could not save exported audio file';

  @override
  String get audioCoverSaveFailed => 'Could not save cover to Gallery';

  @override
  String get audioNotifMaxTwoHint =>
      'Android media notifications display up to 2 extra buttons alongside Prev / Play / Next.';

  @override
  String get audioCreateQueueButton => 'Create Queue';

  @override
  String audioSleepRemainingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks left',
      one: '1 track left',
    );
    return '$_temp0';
  }

  @override
  String get lyricsSidecarExportFailed =>
      'Saved in app — could not write .lrc file to storage';

  @override
  String get backupRestoreSectionTitle => 'Offline Backup & Restore';

  @override
  String get backupExportTitle => 'Export Backup (.ohbackup)';

  @override
  String get backupExportSubtitle =>
      'Save settings, playlists, bookmarks, tags, lyrics & audio queues offline';

  @override
  String get backupRestoreTitle => 'Restore Backup';

  @override
  String get backupRestoreSubtitle =>
      'Import a saved .ohbackup archive from device storage';

  @override
  String get backupExportSuccess => 'Backup exported successfully';

  @override
  String get backupRestoreSuccess => 'Backup restored successfully';

  @override
  String get backupInvalidError =>
      'Selected file is not a valid OH Player backup';

  @override
  String get backupUnsupportedVersionError =>
      'This backup was created by a newer version of OH Player';

  @override
  String get settingsAudioCustomizeTitle => 'Customize Audio Tabs & Controls';

  @override
  String get settingsAudioCustomizeSubtitle =>
      'Reorder tabs, artist splitting, and media notification buttons';

  @override
  String get audioHomeWidgetTitle => 'Audio Player Home Widget';

  @override
  String get audioHomeWidgetSubtitle =>
      'Control playback and favorites right from your home screen';

  @override
  String get addAudioWidgetAction => 'Add Audio Widget';

  @override
  String get historyClearedNotice => 'Watch history cleared';

  @override
  String get appearanceResetNotice => 'Appearance restored to defaults';

  @override
  String get layoutResetNotice => 'Layout restored to defaults';

  @override
  String get skipSilenceResetNotice => 'Skip Silence restored to defaults';

  @override
  String get actionBarMinOneNotice =>
      'Keep at least one action bar button enabled';

  @override
  String get invalidHexColorError =>
      'Enter a valid 6-digit hex color (e.g. #2563EB)';

  @override
  String get fieldRequiredError => 'Please enter a value';

  @override
  String get audioConsoleTune => 'Tune';

  @override
  String get audioConsolePitch => 'Pitch';

  @override
  String get audioConsoleSleep => 'Sleep';

  @override
  String get audioConsoleTags => 'Tags';

  @override
  String get audioConsoleCut => 'Cut';

  @override
  String get updatePerformanceRecommendationShort =>
      'Update recommended for the best performance & experience';

  @override
  String get updatePerformanceRecommendation =>
      'For the best performance, smoother playback, and latest improvements, we recommend updating to the newest version.';

  @override
  String get audioLyricsExpandTooltip => 'Expand lyrics';

  @override
  String get audioLyricsHideTooltip => 'Hide lyrics on cover';

  @override
  String get audioLyricsShowTooltip => 'Show live lyrics on cover';

  @override
  String get audioLyricsShowBadge => 'Show lyrics';

  @override
  String get audioLyricsLiveBadge => 'Live';
}
