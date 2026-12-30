import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'OH Player'**
  String get appName;

  /// No description provided for @deviceProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Device Capability Profile'**
  String get deviceProfileTitle;

  /// No description provided for @displayMetric.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get displayMetric;

  /// No description provided for @hdrMetric.
  ///
  /// In en, this message translates to:
  /// **'HDR Output'**
  String get hdrMetric;

  /// No description provided for @audioMetric.
  ///
  /// In en, this message translates to:
  /// **'Audio FX'**
  String get audioMetric;

  /// No description provided for @inputMetric.
  ///
  /// In en, this message translates to:
  /// **'Input & OS'**
  String get inputMetric;

  /// No description provided for @customSkipPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Skip Defaults'**
  String get customSkipPreviewTitle;

  /// No description provided for @customSkipPreviewHint.
  ///
  /// In en, this message translates to:
  /// **'Independent backward & forward jump seconds'**
  String get customSkipPreviewHint;

  /// No description provided for @skipBackwardLabel.
  ///
  /// In en, this message translates to:
  /// **'Rewind'**
  String get skipBackwardLabel;

  /// No description provided for @skipForwardLabel.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get skipForwardLabel;

  /// No description provided for @accentThemeTitle.
  ///
  /// In en, this message translates to:
  /// **'OLED Accent Theme'**
  String get accentThemeTitle;

  /// No description provided for @accentCinema.
  ///
  /// In en, this message translates to:
  /// **'Cinema Red'**
  String get accentCinema;

  /// No description provided for @accentGalaxy.
  ///
  /// In en, this message translates to:
  /// **'Galaxy Blue'**
  String get accentGalaxy;

  /// No description provided for @accentGold.
  ///
  /// In en, this message translates to:
  /// **'Warm Gold'**
  String get accentGold;

  /// No description provided for @accentEmerald.
  ///
  /// In en, this message translates to:
  /// **'Emerald Mint'**
  String get accentEmerald;

  /// No description provided for @accentCyan.
  ///
  /// In en, this message translates to:
  /// **'Electric Cyan'**
  String get accentCyan;

  /// No description provided for @accentViolet.
  ///
  /// In en, this message translates to:
  /// **'Royal Violet'**
  String get accentViolet;

  /// No description provided for @accentOrange.
  ///
  /// In en, this message translates to:
  /// **'Sunset Orange'**
  String get accentOrange;

  /// No description provided for @accentRose.
  ///
  /// In en, this message translates to:
  /// **'Neon Rose'**
  String get accentRose;

  /// No description provided for @accentTitanium.
  ///
  /// In en, this message translates to:
  /// **'Ice Titanium'**
  String get accentTitanium;

  /// No description provided for @skipSilenceActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Skipping silence'**
  String get skipSilenceActiveBadge;

  /// No description provided for @languageSwitchLabel.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get languageSwitchLabel;

  /// No description provided for @statusSdrFallback.
  ///
  /// In en, this message translates to:
  /// **'SDR Fallback'**
  String get statusSdrFallback;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get navFolders;

  /// No description provided for @navAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get navAudio;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @continueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get continueWatching;

  /// No description provided for @allVideos.
  ///
  /// In en, this message translates to:
  /// **'All Videos'**
  String get allVideos;

  /// No description provided for @videosCountPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 videos} =1{1 video} other{{count} videos}}'**
  String videosCountPlural(int count);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search videos or folders…'**
  String get searchHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Unwatched'**
  String get filterUnwatched;

  /// No description provided for @filterLong.
  ///
  /// In en, this message translates to:
  /// **'20m+'**
  String get filterLong;

  /// No description provided for @filterHd4k.
  ///
  /// In en, this message translates to:
  /// **'1080p / 4K'**
  String get filterHd4k;

  /// No description provided for @sortDateDesc.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get sortDateDesc;

  /// No description provided for @sortNameAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get sortNameAsc;

  /// No description provided for @sortDurationDesc.
  ///
  /// In en, this message translates to:
  /// **'Longest'**
  String get sortDurationDesc;

  /// No description provided for @sortSizeDesc.
  ///
  /// In en, this message translates to:
  /// **'Largest'**
  String get sortSizeDesc;

  /// No description provided for @sortRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get sortRecentlyPlayed;

  /// No description provided for @emptyLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'No videos found'**
  String get emptyLibraryTitle;

  /// No description provided for @emptyLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add MP4 or MKV videos to your device or clear your active filter.'**
  String get emptyLibrarySubtitle;

  /// No description provided for @permissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Access Local Videos'**
  String get permissionTitle;

  /// No description provided for @permissionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'OH Player scans only videos stored on your device. Zero ads, zero uploads, 100% private.'**
  String get permissionSubtitle;

  /// No description provided for @permissionGrantBtn.
  ///
  /// In en, this message translates to:
  /// **'Allow Video Access'**
  String get permissionGrantBtn;

  /// No description provided for @permissionPickFile.
  ///
  /// In en, this message translates to:
  /// **'Open a Single Video File'**
  String get permissionPickFile;

  /// No description provided for @iosImportFiles.
  ///
  /// In en, this message translates to:
  /// **'Import from Files'**
  String get iosImportFiles;

  /// No description provided for @iosFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Drop MKV, MP4, SRT or MP3 files into On My iPhone → OH Player in the Files app.'**
  String get iosFilesHint;

  /// No description provided for @sheetStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start Over'**
  String get sheetStartOver;

  /// No description provided for @sheetMarkWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark Watched'**
  String get sheetMarkWatched;

  /// No description provided for @sheetClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get sheetClose;

  /// No description provided for @foldersTitle.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get foldersTitle;

  /// No description provided for @hiddenFoldersTitle.
  ///
  /// In en, this message translates to:
  /// **'Hidden Folders ({count})'**
  String hiddenFoldersTitle(int count);

  /// No description provided for @folderHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get folderHide;

  /// No description provided for @folderRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get folderRestore;

  /// No description provided for @folderEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No folders visible'**
  String get folderEmptyTitle;

  /// No description provided for @folderEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check hidden folders below or grant video access.'**
  String get folderEmptySubtitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @libraryPrefsTitle.
  ///
  /// In en, this message translates to:
  /// **'Library Preferences'**
  String get libraryPrefsTitle;

  /// No description provided for @hideShortClipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide short clips (<5s)'**
  String get hideShortClipsTitle;

  /// No description provided for @hideShortClipsHint.
  ///
  /// In en, this message translates to:
  /// **'Keeps status fragments and tiny clips out of your library'**
  String get hideShortClipsHint;

  /// No description provided for @clearHistoryBtn.
  ///
  /// In en, this message translates to:
  /// **'Clear Watch History'**
  String get clearHistoryBtn;

  /// No description provided for @languageSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get languageSectionTitle;

  /// No description provided for @nextPhaseCta.
  ///
  /// In en, this message translates to:
  /// **'OH Player Version {version}'**
  String nextPhaseCta(String version);

  /// No description provided for @skipPickerBackwardTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Rewind Seconds'**
  String get skipPickerBackwardTitle;

  /// No description provided for @skipPickerForwardTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Forward Seconds'**
  String get skipPickerForwardTitle;

  /// No description provided for @skipPickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a preset or enter any custom value (1–300s). Double-tap uses this exact value.'**
  String get skipPickerSubtitle;

  /// No description provided for @skipPickerCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Custom seconds (1–300)'**
  String get skipPickerCustomHint;

  /// No description provided for @applyBtn.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyBtn;

  /// No description provided for @speedSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get speedSheetTitle;

  /// No description provided for @resumedFromLabel.
  ///
  /// In en, this message translates to:
  /// **'Resumed from {time}'**
  String resumedFromLabel(String time);

  /// No description provided for @holdSpeedBanner.
  ///
  /// In en, this message translates to:
  /// **'{speed} Fast Forward'**
  String holdSpeedBanner(String speed);

  /// No description provided for @hudExtraDim.
  ///
  /// In en, this message translates to:
  /// **'Extra Dim'**
  String get hudExtraDim;

  /// No description provided for @hudBoost.
  ///
  /// In en, this message translates to:
  /// **'Boost'**
  String get hudBoost;

  /// No description provided for @screenLockActive.
  ///
  /// In en, this message translates to:
  /// **'Screen Locked'**
  String get screenLockActive;

  /// No description provided for @kidsLockActive.
  ///
  /// In en, this message translates to:
  /// **'Kids Lock Active'**
  String get kidsLockActive;

  /// No description provided for @holdToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Long-press to unlock'**
  String get holdToUnlock;

  /// No description provided for @actionLock.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get actionLock;

  /// No description provided for @actionSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get actionSubtitles;

  /// No description provided for @actionAudioFx.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get actionAudioFx;

  /// No description provided for @actionResize.
  ///
  /// In en, this message translates to:
  /// **'Aspect'**
  String get actionResize;

  /// No description provided for @actionMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get actionMute;

  /// No description provided for @actionRotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get actionRotate;

  /// No description provided for @actionPip.
  ///
  /// In en, this message translates to:
  /// **'PiP'**
  String get actionPip;

  /// No description provided for @actionAudioBg.
  ///
  /// In en, this message translates to:
  /// **'BG Audio'**
  String get actionAudioBg;

  /// No description provided for @actionDecoder.
  ///
  /// In en, this message translates to:
  /// **'Decoder'**
  String get actionDecoder;

  /// No description provided for @actionBarCustomizerTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Action Bar'**
  String get actionBarCustomizerTitle;

  /// No description provided for @actionBarPreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'LIVE PLAYER BAR PREVIEW'**
  String get actionBarPreviewLabel;

  /// No description provided for @resetDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get resetDefault;

  /// No description provided for @customizeBarHint.
  ///
  /// In en, this message translates to:
  /// **'Show, hide & reorder buttons inside the player'**
  String get customizeBarHint;

  /// No description provided for @holdSpeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Hold-to-Fast-Forward Speed'**
  String get holdSpeedTitle;

  /// No description provided for @volumeBoostTitle.
  ///
  /// In en, this message translates to:
  /// **'Volume Boost (up to 200%)'**
  String get volumeBoostTitle;

  /// No description provided for @volumeBoostHint.
  ///
  /// In en, this message translates to:
  /// **'Amplify quiet audio up to 200%'**
  String get volumeBoostHint;

  /// No description provided for @subNoneLoaded.
  ///
  /// In en, this message translates to:
  /// **'No external subtitle loaded'**
  String get subNoneLoaded;

  /// No description provided for @subLoadExternal.
  ///
  /// In en, this message translates to:
  /// **'Load Subtitle (.srt/.vtt/.ass)'**
  String get subLoadExternal;

  /// No description provided for @subTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn Off'**
  String get subTurnOff;

  /// No description provided for @subSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Sync'**
  String get subSyncTitle;

  /// No description provided for @subFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font Size'**
  String get subFontSize;

  /// No description provided for @subColor.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Color'**
  String get subColor;

  /// No description provided for @subBgOpacity.
  ///
  /// In en, this message translates to:
  /// **'Background Opacity'**
  String get subBgOpacity;

  /// No description provided for @audioModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Sound Enhancement Mode'**
  String get audioModeTitle;

  /// No description provided for @audioModeStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get audioModeStandard;

  /// No description provided for @audioModeDialogue.
  ///
  /// In en, this message translates to:
  /// **'Dialogue Boost'**
  String get audioModeDialogue;

  /// No description provided for @audioModeNight.
  ///
  /// In en, this message translates to:
  /// **'Night Mode'**
  String get audioModeNight;

  /// No description provided for @skipSilenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip Silence'**
  String get skipSilenceTitle;

  /// No description provided for @skipSilenceHint.
  ///
  /// In en, this message translates to:
  /// **'Ideal for lectures, courses & podcasts'**
  String get skipSilenceHint;

  /// No description provided for @btSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth A/V Sync'**
  String get btSyncTitle;

  /// No description provided for @btSyncOffset.
  ///
  /// In en, this message translates to:
  /// **'Audio Delay'**
  String get btSyncOffset;

  /// No description provided for @skipIntroBtn.
  ///
  /// In en, this message translates to:
  /// **'Skip Intro'**
  String get skipIntroBtn;

  /// No description provided for @endsAtLabel.
  ///
  /// In en, this message translates to:
  /// **'Ends {time}'**
  String endsAtLabel(String time);

  /// No description provided for @skipIntroPresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip Intro'**
  String get skipIntroPresetTitle;

  /// No description provided for @skipIntroOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get skipIntroOff;

  /// No description provided for @actionNightFilter.
  ///
  /// In en, this message translates to:
  /// **'Night Filter'**
  String get actionNightFilter;

  /// No description provided for @actionStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get actionStats;

  /// No description provided for @statsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback Stats'**
  String get statsSheetTitle;

  /// No description provided for @statsResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get statsResolution;

  /// No description provided for @statsDecoder.
  ///
  /// In en, this message translates to:
  /// **'Decoder'**
  String get statsDecoder;

  /// No description provided for @statsVideoCodec.
  ///
  /// In en, this message translates to:
  /// **'Video Codec'**
  String get statsVideoCodec;

  /// No description provided for @statsAudioCodec.
  ///
  /// In en, this message translates to:
  /// **'Audio Codec'**
  String get statsAudioCodec;

  /// No description provided for @statsRefreshDropped.
  ///
  /// In en, this message translates to:
  /// **'Refresh & Drops'**
  String get statsRefreshDropped;

  /// No description provided for @statsHdrCache.
  ///
  /// In en, this message translates to:
  /// **'HDR & Cache'**
  String get statsHdrCache;

  /// No description provided for @forceSdrTitle.
  ///
  /// In en, this message translates to:
  /// **'Force SDR'**
  String get forceSdrTitle;

  /// No description provided for @forceSdrHint.
  ///
  /// In en, this message translates to:
  /// **'Disable HDR tone-mapping if a movie looks too dark or bright'**
  String get forceSdrHint;

  /// No description provided for @nightFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Night Visual Filter'**
  String get nightFilterTitle;

  /// No description provided for @nightFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Warm amber veil for comfortable OLED viewing in the dark'**
  String get nightFilterHint;

  /// No description provided for @autoPlayNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-play Next Episode'**
  String get autoPlayNextTitle;

  /// No description provided for @actionTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get actionTools;

  /// No description provided for @toolsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Power Tools'**
  String get toolsSheetTitle;

  /// No description provided for @toolsTabTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get toolsTabTools;

  /// No description provided for @toolsTabBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get toolsTabBookmarks;

  /// No description provided for @toolsTabChapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get toolsTabChapters;

  /// No description provided for @abRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'A-B Repeat Loop'**
  String get abRepeatTitle;

  /// No description provided for @abSetA.
  ///
  /// In en, this message translates to:
  /// **'Set A'**
  String get abSetA;

  /// No description provided for @abSetB.
  ///
  /// In en, this message translates to:
  /// **'Set B'**
  String get abSetB;

  /// No description provided for @abClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get abClear;

  /// No description provided for @sleepTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep Timer'**
  String get sleepTimerTitle;

  /// No description provided for @sleepOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sleepOff;

  /// No description provided for @sleepEndOfVideo.
  ///
  /// In en, this message translates to:
  /// **'End of Video'**
  String get sleepEndOfVideo;

  /// No description provided for @flipTitle.
  ///
  /// In en, this message translates to:
  /// **'Mirror / Flip'**
  String get flipTitle;

  /// No description provided for @flipNone.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get flipNone;

  /// No description provided for @flipH.
  ///
  /// In en, this message translates to:
  /// **'Flip H'**
  String get flipH;

  /// No description provided for @flipV.
  ///
  /// In en, this message translates to:
  /// **'Flip V'**
  String get flipV;

  /// No description provided for @flipBoth.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get flipBoth;

  /// No description provided for @screenshotCaptureBtn.
  ///
  /// In en, this message translates to:
  /// **'Capture Original Frame'**
  String get screenshotCaptureBtn;

  /// No description provided for @bookmarkAddBtn.
  ///
  /// In en, this message translates to:
  /// **'Add Bookmark Here'**
  String get bookmarkAddBtn;

  /// No description provided for @bookmarkEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Tap above to save the current scene.'**
  String get bookmarkEmpty;

  /// No description provided for @chaptersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No chapters found in this video.'**
  String get chaptersEmpty;

  /// No description provided for @vaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Private Vault'**
  String get vaultTitle;

  /// No description provided for @vaultSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protected with Biometrics or a salted 4-digit PIN (PBKDF2).'**
  String get vaultSubtitle;

  /// No description provided for @vaultConfirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm 4-digit PIN'**
  String get vaultConfirmPin;

  /// No description provided for @vaultPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs must match and be 4 digits.'**
  String get vaultPinMismatch;

  /// No description provided for @vaultSetupBtn.
  ///
  /// In en, this message translates to:
  /// **'Set Vault PIN'**
  String get vaultSetupBtn;

  /// No description provided for @vaultLockedOut.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds}s.'**
  String vaultLockedOut(int seconds);

  /// No description provided for @vaultUnlockBiometric.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Biometrics'**
  String get vaultUnlockBiometric;

  /// No description provided for @vaultUnlockFaceId.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Face ID'**
  String get vaultUnlockFaceId;

  /// No description provided for @vaultUnlockPin.
  ///
  /// In en, this message translates to:
  /// **'Enter 4-digit PIN'**
  String get vaultUnlockPin;

  /// No description provided for @vaultWrongPin.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN. Try again.'**
  String get vaultWrongPin;

  /// No description provided for @vaultEmpty.
  ///
  /// In en, this message translates to:
  /// **'Your Private Vault is empty.'**
  String get vaultEmpty;

  /// No description provided for @vaultLockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock Vault'**
  String get vaultLockNow;

  /// No description provided for @catAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get catAll;

  /// No description provided for @catMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get catMovies;

  /// No description provided for @catSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get catSeries;

  /// No description provided for @catMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get catMore;

  /// No description provided for @actionPlayNow.
  ///
  /// In en, this message translates to:
  /// **'Play Now'**
  String get actionPlayNow;

  /// No description provided for @actionResumeNow.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get actionResumeNow;

  /// No description provided for @moveToVault.
  ///
  /// In en, this message translates to:
  /// **'Move to Private Vault'**
  String get moveToVault;

  /// No description provided for @episodesCountPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 eps} =1{1 ep} other{{count} eps}}'**
  String episodesCountPlural(int count);

  /// No description provided for @audioSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Library'**
  String get audioSectionTitle;

  /// No description provided for @audioSectionToggle.
  ///
  /// In en, this message translates to:
  /// **'Audio Section (Optional)'**
  String get audioSectionToggle;

  /// No description provided for @audioSectionHint.
  ///
  /// In en, this message translates to:
  /// **'Show a dedicated Audio tab for local MP3, FLAC, M4A & podcasts'**
  String get audioSectionHint;

  /// No description provided for @audioPermissionGrantBtn.
  ///
  /// In en, this message translates to:
  /// **'Allow Audio Access'**
  String get audioPermissionGrantBtn;

  /// No description provided for @audioPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Access Local Audio'**
  String get audioPermissionTitle;

  /// No description provided for @audioPermissionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Grant audio access to browse and play music, lectures & podcasts offline.'**
  String get audioPermissionSubtitle;

  /// No description provided for @audioEmpty.
  ///
  /// In en, this message translates to:
  /// **'No local audio files found on this device.'**
  String get audioEmpty;

  /// No description provided for @subSecondaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Secondary Subtitle (Dual Sub)'**
  String get subSecondaryTitle;

  /// No description provided for @subLoadSecondary.
  ///
  /// In en, this message translates to:
  /// **'Add 2nd Sub (.srt/.vtt/.ass)'**
  String get subLoadSecondary;

  /// No description provided for @subTapToSync.
  ///
  /// In en, this message translates to:
  /// **'Sync Here'**
  String get subTapToSync;

  /// No description provided for @subEmbeddedTracks.
  ///
  /// In en, this message translates to:
  /// **'Embedded Subtitle Tracks'**
  String get subEmbeddedTracks;

  /// No description provided for @audioEmbeddedTracks.
  ///
  /// In en, this message translates to:
  /// **'Audio Tracks'**
  String get audioEmbeddedTracks;

  /// No description provided for @subOffTrack.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get subOffTrack;

  /// No description provided for @playbackErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not play video'**
  String get playbackErrorTitle;

  /// No description provided for @retryBtn.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryBtn;

  /// No description provided for @switchDecoderBtn.
  ///
  /// In en, this message translates to:
  /// **'Switch Decoder'**
  String get switchDecoderBtn;

  /// No description provided for @smartRewindTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Rewind on Resume'**
  String get smartRewindTitle;

  /// No description provided for @smartRewindHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically rewind 2s after pausing longer than 30s'**
  String get smartRewindHint;

  /// No description provided for @vaultChangePin.
  ///
  /// In en, this message translates to:
  /// **'Change Vault PIN'**
  String get vaultChangePin;

  /// No description provided for @clearHistoryConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear Watch History?'**
  String get clearHistoryConfirmTitle;

  /// No description provided for @clearHistoryConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'This removes saved playback positions for all videos. Your video files stay untouched.'**
  String get clearHistoryConfirmMsg;

  /// No description provided for @cancelBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelBtn;

  /// No description provided for @resizeFit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get resizeFit;

  /// No description provided for @resizeCrop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get resizeCrop;

  /// No description provided for @resizeStretch.
  ///
  /// In en, this message translates to:
  /// **'Stretch'**
  String get resizeStretch;

  /// No description provided for @a11yPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get a11yPlay;

  /// No description provided for @a11yPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get a11yPause;

  /// No description provided for @a11yRewindSeconds.
  ///
  /// In en, this message translates to:
  /// **'Rewind {seconds} seconds'**
  String a11yRewindSeconds(int seconds);

  /// No description provided for @a11yForwardSeconds.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds} seconds'**
  String a11yForwardSeconds(int seconds);

  /// No description provided for @actionMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get actionMore;

  /// No description provided for @quickOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Options'**
  String get quickOptionsTitle;

  /// No description provided for @customizerTipBanner.
  ///
  /// In en, this message translates to:
  /// **'Pick up to 5 buttons for the bottom bar (the rest stay inside ⋮ More). Long-press any item or tap ⓘ to see what it does.'**
  String get customizerTipBanner;

  /// No description provided for @customizerMaxHint.
  ///
  /// In en, this message translates to:
  /// **'Showing first 5 enabled buttons in the bottom bar'**
  String get customizerMaxHint;

  /// No description provided for @descBtnLock.
  ///
  /// In en, this message translates to:
  /// **'Lock touch controls so you never tap accidentally while watching.'**
  String get descBtnLock;

  /// No description provided for @descBtnSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Load SRT/VTT/ASS subtitles, Dual Sub, sync timing, and switch audio tracks.'**
  String get descBtnSubtitles;

  /// No description provided for @descBtnAudioFx.
  ///
  /// In en, this message translates to:
  /// **'Boost dialogue clarity, enable Night Mode audio, or skip silence.'**
  String get descBtnAudioFx;

  /// No description provided for @descBtnSpeed.
  ///
  /// In en, this message translates to:
  /// **'Change video playback speed from 0.25x up to 3.0x.'**
  String get descBtnSpeed;

  /// No description provided for @descBtnResize.
  ///
  /// In en, this message translates to:
  /// **'Cycle screen fit mode: Fit, Crop (full screen), or Stretch.'**
  String get descBtnResize;

  /// No description provided for @descBtnMute.
  ///
  /// In en, this message translates to:
  /// **'Instantly mute or unmute audio playback.'**
  String get descBtnMute;

  /// No description provided for @descBtnRotate.
  ///
  /// In en, this message translates to:
  /// **'Manually switch between landscape and portrait orientation.'**
  String get descBtnRotate;

  /// No description provided for @descBtnPip.
  ///
  /// In en, this message translates to:
  /// **'Shrink video into a floating Picture-in-Picture window.'**
  String get descBtnPip;

  /// No description provided for @descBtnBackgroundAudio.
  ///
  /// In en, this message translates to:
  /// **'Keep audio playing in the background when the screen is off.'**
  String get descBtnBackgroundAudio;

  /// No description provided for @descBtnDecoder.
  ///
  /// In en, this message translates to:
  /// **'Switch engine between HW+ (auto), HW (fast), and SW (FFmpeg).'**
  String get descBtnDecoder;

  /// No description provided for @descBtnNightFilter.
  ///
  /// In en, this message translates to:
  /// **'Add a warm amber veil for comfortable viewing in the dark.'**
  String get descBtnNightFilter;

  /// No description provided for @descBtnStats.
  ///
  /// In en, this message translates to:
  /// **'Show live resolution, codec, HDR mode, FPS, and dropped frames.'**
  String get descBtnStats;

  /// No description provided for @descBtnTools.
  ///
  /// In en, this message translates to:
  /// **'Open A–B Repeat, Sleep Timer, Mirror/Flip, Screenshot & Bookmarks.'**
  String get descBtnTools;

  /// No description provided for @tipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Guide to OH Player'**
  String get tipsTitle;

  /// No description provided for @tips1.
  ///
  /// In en, this message translates to:
  /// **'Long-press any player button or customizer item to see what it does.'**
  String get tips1;

  /// No description provided for @tips2.
  ///
  /// In en, this message translates to:
  /// **'Long-press the 10s skip buttons to change jump seconds (1–300s).'**
  String get tips2;

  /// No description provided for @tips3.
  ///
  /// In en, this message translates to:
  /// **'Swipe right for brightness, left for volume, double-tap right/left for ±10s, or hold video for 2x speed.'**
  String get tips3;

  /// No description provided for @tips4.
  ///
  /// In en, this message translates to:
  /// **'Tap ⋮ More inside the player for Decoder (HW+/SW), Night Filter, A–B Repeat & Sleep Timer.'**
  String get tips4;

  /// No description provided for @tipsGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get tipsGotIt;

  /// No description provided for @openQuickGuideBtn.
  ///
  /// In en, this message translates to:
  /// **'Quick Tips & Help'**
  String get openQuickGuideBtn;

  /// No description provided for @bookmarkNameHint.
  ///
  /// In en, this message translates to:
  /// **'Custom marker name'**
  String get bookmarkNameHint;

  /// No description provided for @bookmarkSaveBtn.
  ///
  /// In en, this message translates to:
  /// **'Save Marker'**
  String get bookmarkSaveBtn;

  /// No description provided for @bookmarkRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Marker'**
  String get bookmarkRenameTitle;

  /// No description provided for @audioDescStandard.
  ///
  /// In en, this message translates to:
  /// **'Original unmodified audio output.'**
  String get audioDescStandard;

  /// No description provided for @audioDescDialogue.
  ///
  /// In en, this message translates to:
  /// **'Boosts human voice clarity and cuts low rumble.'**
  String get audioDescDialogue;

  /// No description provided for @audioDescNight.
  ///
  /// In en, this message translates to:
  /// **'Compresses loud explosions and lifts quiet whispers.'**
  String get audioDescNight;

  /// No description provided for @fileOpSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String fileOpSelectedCount(int count);

  /// No description provided for @fileOpSelectAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get fileOpSelectAll;

  /// No description provided for @fileOpMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get fileOpMove;

  /// No description provided for @fileOpVault.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get fileOpVault;

  /// No description provided for @fileOpDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get fileOpDelete;

  /// No description provided for @fileOpMoveToFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to Folder'**
  String get fileOpMoveToFolderTitle;

  /// No description provided for @fileOpCreateFolder.
  ///
  /// In en, this message translates to:
  /// **'Create New Folder'**
  String get fileOpCreateFolder;

  /// No description provided for @fileOpFolderNameHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get fileOpFolderNameHint;

  /// No description provided for @fileOpCreateAndMove.
  ///
  /// In en, this message translates to:
  /// **'Create & Move'**
  String get fileOpCreateAndMove;

  /// No description provided for @fileOpDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Videos?'**
  String get fileOpDeleteConfirmTitle;

  /// No description provided for @fileOpDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove {count} selected item(s) from this device?'**
  String fileOpDeleteConfirmBody(int count);

  /// No description provided for @fileOpCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get fileOpCancel;

  /// No description provided for @fileOpMovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} video(s)'**
  String fileOpMovedSuccess(int count);

  /// No description provided for @fileOpDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Deleted {count} video(s)'**
  String fileOpDeletedSuccess(int count);

  /// No description provided for @fileOpPartialFailure.
  ///
  /// In en, this message translates to:
  /// **'Completed with {failed} failed item(s)'**
  String fileOpPartialFailure(int failed);

  /// No description provided for @fileOpNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders available yet'**
  String get fileOpNoFolders;

  /// No description provided for @zoomResetLabel.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get zoomResetLabel;

  /// No description provided for @statsDroppedShort.
  ///
  /// In en, this message translates to:
  /// **'{count} drop'**
  String statsDroppedShort(int count);

  /// No description provided for @bookmarkDefaultScene.
  ///
  /// In en, this message translates to:
  /// **'Scene'**
  String get bookmarkDefaultScene;

  /// No description provided for @screenshotSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to OH Player album'**
  String get screenshotSaved;

  /// No description provided for @screenshotCaptured.
  ///
  /// In en, this message translates to:
  /// **'Screenshot captured'**
  String get screenshotCaptured;

  /// No description provided for @screenshotUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Frame capture unavailable'**
  String get screenshotUnavailable;

  /// No description provided for @screenshotPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Gallery permission denied'**
  String get screenshotPermissionDenied;

  /// No description provided for @screenshotFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save frame'**
  String get screenshotFailed;

  /// No description provided for @subtitleLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load subtitle file'**
  String get subtitleLoadFailed;

  /// No description provided for @defaultSpeakerName.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get defaultSpeakerName;

  /// No description provided for @unknownArtistLabel.
  ///
  /// In en, this message translates to:
  /// **'Unknown Artist'**
  String get unknownArtistLabel;

  /// No description provided for @vaultPinChanged.
  ///
  /// In en, this message translates to:
  /// **'Vault PIN updated'**
  String get vaultPinChanged;

  /// No description provided for @fileOpCreateFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create folder'**
  String get fileOpCreateFolderFailed;

  /// No description provided for @fileOpFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed'**
  String get fileOpFailed;

  /// No description provided for @bgAudioEnabledNotice.
  ///
  /// In en, this message translates to:
  /// **'Background audio enabled'**
  String get bgAudioEnabledNotice;

  /// No description provided for @bgAudioDisabledNotice.
  ///
  /// In en, this message translates to:
  /// **'Background audio stopped'**
  String get bgAudioDisabledNotice;

  /// No description provided for @audioSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search audio, artist, album...'**
  String get audioSearchHint;

  /// No description provided for @iosAudioEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Import MP3, FLAC, M4A, or WAV files from the Files app.'**
  String get iosAudioEmptyHint;

  /// No description provided for @sleepEndShort.
  ///
  /// In en, this message translates to:
  /// **'END'**
  String get sleepEndShort;

  /// No description provided for @clockAm.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get clockAm;

  /// No description provided for @clockPm.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get clockPm;

  /// No description provided for @chapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {index}'**
  String chapterNumber(int index);

  /// No description provided for @audioChannelStereo.
  ///
  /// In en, this message translates to:
  /// **'Stereo'**
  String get audioChannelStereo;

  /// No description provided for @audioChannelMono.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get audioChannelMono;

  /// No description provided for @actionKidsLock.
  ///
  /// In en, this message translates to:
  /// **'Kids Lock'**
  String get actionKidsLock;

  /// No description provided for @vaultUnlockTouchId.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Touch ID'**
  String get vaultUnlockTouchId;

  /// No description provided for @vaultRestoreToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Restore to Library'**
  String get vaultRestoreToLibrary;

  /// No description provided for @iosPhotosDeniedBanner.
  ///
  /// In en, this message translates to:
  /// **'Photos library access is off. Enable it in Settings to see Photos videos.'**
  String get iosPhotosDeniedBanner;

  /// No description provided for @openSettingsBtn.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get openSettingsBtn;

  /// No description provided for @skipPickerInvalidRange.
  ///
  /// In en, this message translates to:
  /// **'Enter 1-300 seconds'**
  String get skipPickerInvalidRange;

  /// No description provided for @filterFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get filterFavorites;

  /// No description provided for @playlistsTitle.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get playlistsTitle;

  /// No description provided for @playlistFavoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get playlistFavoritesTitle;

  /// No description provided for @playlistCreateNew.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get playlistCreateNew;

  /// No description provided for @playlistNameHint.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistNameHint;

  /// No description provided for @playlistRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get playlistRename;

  /// No description provided for @playlistDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get playlistDelete;

  /// No description provided for @playlistPlayAll.
  ///
  /// In en, this message translates to:
  /// **'Play All'**
  String get playlistPlayAll;

  /// No description provided for @playlistAddBtn.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get playlistAddBtn;

  /// No description provided for @playlistAddedNotice.
  ///
  /// In en, this message translates to:
  /// **'Added to playlist'**
  String get playlistAddedNotice;

  /// No description provided for @playlistEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet'**
  String get playlistEmptyTitle;

  /// No description provided for @playlistEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create a playlist to group videos and play them in order.'**
  String get playlistEmptySubtitle;

  /// No description provided for @playlistItemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No videos in this playlist yet.'**
  String get playlistItemsEmpty;

  /// No description provided for @favoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favoriteAdd;

  /// No description provided for @favoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get favoriteRemove;

  /// No description provided for @sleepFadeOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Fade out audio (last 10s)'**
  String get sleepFadeOutTitle;

  /// No description provided for @clipExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Clip'**
  String get clipExportTitle;

  /// No description provided for @clipExportMp4Btn.
  ///
  /// In en, this message translates to:
  /// **'Export MP4'**
  String get clipExportMp4Btn;

  /// No description provided for @clipExportGifBtn.
  ///
  /// In en, this message translates to:
  /// **'Export GIF'**
  String get clipExportGifBtn;

  /// No description provided for @clipExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting...'**
  String get clipExporting;

  /// No description provided for @clipExportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to OH Player album'**
  String get clipExportSaved;

  /// No description provided for @clipExportDenied.
  ///
  /// In en, this message translates to:
  /// **'Gallery permission denied'**
  String get clipExportDenied;

  /// No description provided for @clipExportUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Clip export unavailable for this format'**
  String get clipExportUnsupported;

  /// No description provided for @clipExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export clip'**
  String get clipExportFailed;

  /// No description provided for @clipDurationSecLabel.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String clipDurationSecLabel(int seconds);

  /// No description provided for @libraryFilterSortBtn.
  ///
  /// In en, this message translates to:
  /// **'Filter & Sort'**
  String get libraryFilterSortBtn;

  /// No description provided for @librarySortTitle.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get librarySortTitle;

  /// No description provided for @libraryFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get libraryFilterTitle;

  /// No description provided for @libraryRescanTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescan Device Videos'**
  String get libraryRescanTitle;

  /// No description provided for @libraryRescanHint.
  ///
  /// In en, this message translates to:
  /// **'Scan storage for newly added videos'**
  String get libraryRescanHint;

  /// No description provided for @libraryRescanDone.
  ///
  /// In en, this message translates to:
  /// **'Library updated'**
  String get libraryRescanDone;

  /// No description provided for @videoMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get videoMoreOptions;

  /// No description provided for @videoLessOptions.
  ///
  /// In en, this message translates to:
  /// **'Less options'**
  String get videoLessOptions;

  /// No description provided for @foldersQuickSpaces.
  ///
  /// In en, this message translates to:
  /// **'Collections & Privacy'**
  String get foldersQuickSpaces;

  /// No description provided for @foldersDeviceSection.
  ///
  /// In en, this message translates to:
  /// **'Device Folders'**
  String get foldersDeviceSection;

  /// No description provided for @playlistsCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 playlists} =1{1 playlist} other{{count} playlists}}'**
  String playlistsCountBadge(int count);

  /// No description provided for @favoritesCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 favorites} =1{1 favorite} other{{count} favorites}}'**
  String favoritesCountBadge(int count);

  /// No description provided for @vaultSubtitleCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{PIN & Biometrics · 0 videos} =1{PIN & Biometrics · 1 video} other{PIN & Biometrics · {count} videos}}'**
  String vaultSubtitleCount(int count);

  /// No description provided for @playlistsYourSection.
  ///
  /// In en, this message translates to:
  /// **'Your Playlists'**
  String get playlistsYourSection;

  /// No description provided for @favoritesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap Favorite on any video in your library to save it here for quick access.'**
  String get favoritesEmptyHint;

  /// No description provided for @playlistEmptyAddHint.
  ///
  /// In en, this message translates to:
  /// **'Open any video menu in your library and choose Add to Playlist.'**
  String get playlistEmptyAddHint;

  /// No description provided for @descBtnKidsLock.
  ///
  /// In en, this message translates to:
  /// **'Lock screen and require long-press unlock for kids.'**
  String get descBtnKidsLock;

  /// No description provided for @descBtnZoomReset.
  ///
  /// In en, this message translates to:
  /// **'Return video zoom and pan back to 100%.'**
  String get descBtnZoomReset;

  /// No description provided for @folderCreateNew.
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get folderCreateNew;

  /// No description provided for @folderAddVideos.
  ///
  /// In en, this message translates to:
  /// **'Add Videos'**
  String get folderAddVideos;

  /// No description provided for @folderAddVideosTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Videos to Folder'**
  String get folderAddVideosTitle;

  /// No description provided for @folderAddSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Add ({count})'**
  String folderAddSelectedCount(int count);

  /// No description provided for @folderCreatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Folder created'**
  String get folderCreatedSuccess;

  /// No description provided for @folderEmptyAddHint.
  ///
  /// In en, this message translates to:
  /// **'Add videos from your device library to organize them here.'**
  String get folderEmptyAddHint;

  /// No description provided for @folderNoMovableVideos.
  ///
  /// In en, this message translates to:
  /// **'No other movable videos available on this device.'**
  String get folderNoMovableVideos;

  /// No description provided for @toolsDescQuickOptions.
  ///
  /// In en, this message translates to:
  /// **'Extra playback controls not pinned to the bottom bar.'**
  String get toolsDescQuickOptions;

  /// No description provided for @toolsDescAbRepeat.
  ///
  /// In en, this message translates to:
  /// **'Loop any scene continuously between point A and point B.'**
  String get toolsDescAbRepeat;

  /// No description provided for @toolsDescSleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Pause playback automatically after a set time or at video end.'**
  String get toolsDescSleepTimer;

  /// No description provided for @toolsDescClipExport.
  ///
  /// In en, this message translates to:
  /// **'Save a short MP4 video clip or animated GIF straight to your gallery.'**
  String get toolsDescClipExport;

  /// No description provided for @toolsDescFlip.
  ///
  /// In en, this message translates to:
  /// **'Mirror the video horizontally or vertically for dances & tutorials.'**
  String get toolsDescFlip;

  /// No description provided for @toolsDescScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Save the current raw video frame at full original resolution.'**
  String get toolsDescScreenshot;

  /// No description provided for @toolsDescStats.
  ///
  /// In en, this message translates to:
  /// **'Inspect live resolution, codec, HDR, FPS & dropped frames.'**
  String get toolsDescStats;

  /// No description provided for @folderViewFlat.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get folderViewFlat;

  /// No description provided for @folderViewTree.
  ///
  /// In en, this message translates to:
  /// **'Tree'**
  String get folderViewTree;

  /// No description provided for @folderPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get folderPinned;

  /// No description provided for @folderPin.
  ///
  /// In en, this message translates to:
  /// **'Pin to top'**
  String get folderPin;

  /// No description provided for @folderUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get folderUnpin;

  /// No description provided for @folderSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Folder Settings & Presets'**
  String get folderSettingsTitle;

  /// No description provided for @folderTagLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder Tag'**
  String get folderTagLabel;

  /// No description provided for @folderTagGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get folderTagGeneral;

  /// No description provided for @folderTagSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get folderTagSeries;

  /// No description provided for @folderTagCourse.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get folderTagCourse;

  /// No description provided for @folderTagMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get folderTagMovies;

  /// No description provided for @folderTagFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get folderTagFamily;

  /// No description provided for @folderTagClips.
  ///
  /// In en, this message translates to:
  /// **'Clips'**
  String get folderTagClips;

  /// No description provided for @folderRename.
  ///
  /// In en, this message translates to:
  /// **'Rename Folder'**
  String get folderRename;

  /// No description provided for @folderRenamedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Folder renamed'**
  String get folderRenamedSuccess;

  /// No description provided for @folderRenamedAlias.
  ///
  /// In en, this message translates to:
  /// **'Display name updated'**
  String get folderRenamedAlias;

  /// No description provided for @folderDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete Folder'**
  String get folderDelete;

  /// No description provided for @folderDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Folder?'**
  String get folderDeleteTitle;

  /// No description provided for @folderDeleteSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 video} other{{count} videos}} · {size} will be removed.'**
  String folderDeleteSummary(int count, String size);

  /// No description provided for @folderDeleteEmptyOnly.
  ///
  /// In en, this message translates to:
  /// **'Empty videos only'**
  String get folderDeleteEmptyOnly;

  /// No description provided for @folderDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete folder & all videos'**
  String get folderDeleteAll;

  /// No description provided for @folderDeleteAck.
  ///
  /// In en, this message translates to:
  /// **'I understand these videos will be removed'**
  String get folderDeleteAck;

  /// No description provided for @folderDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Folder deleted'**
  String get folderDeletedSuccess;

  /// No description provided for @folderLockVault.
  ///
  /// In en, this message translates to:
  /// **'Lock entire folder in Vault'**
  String get folderLockVault;

  /// No description provided for @folderLockVaultHint.
  ///
  /// In en, this message translates to:
  /// **'Hide this folder & all its videos behind your PIN'**
  String get folderLockVaultHint;

  /// No description provided for @folderVaultLockedNotice.
  ///
  /// In en, this message translates to:
  /// **'Folder locked in Private Vault'**
  String get folderVaultLockedNotice;

  /// No description provided for @folderVaultUnlockedNotice.
  ///
  /// In en, this message translates to:
  /// **'Folder unlocked from Private Vault'**
  String get folderVaultUnlockedNotice;

  /// No description provided for @folderVaultPinRequired.
  ///
  /// In en, this message translates to:
  /// **'Set up a Private Vault PIN first'**
  String get folderVaultPinRequired;

  /// No description provided for @folderPresetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback Presets'**
  String get folderPresetsTitle;

  /// No description provided for @folderPresetDefaultSpeed.
  ///
  /// In en, this message translates to:
  /// **'Default Speed'**
  String get folderPresetDefaultSpeed;

  /// No description provided for @folderPresetAppDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get folderPresetAppDefault;

  /// No description provided for @folderPresetAutoSilence.
  ///
  /// In en, this message translates to:
  /// **'Auto Skip Silence'**
  String get folderPresetAutoSilence;

  /// No description provided for @folderPresetAudioLang.
  ///
  /// In en, this message translates to:
  /// **'Preferred Audio'**
  String get folderPresetAudioLang;

  /// No description provided for @folderPresetSubLang.
  ///
  /// In en, this message translates to:
  /// **'Preferred Subtitle'**
  String get folderPresetSubLang;

  /// No description provided for @folderPresetLangAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get folderPresetLangAuto;

  /// No description provided for @folderPresetLangArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get folderPresetLangArabic;

  /// No description provided for @folderPresetLangEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get folderPresetLangEnglish;

  /// No description provided for @folderPresetLangOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get folderPresetLangOff;

  /// No description provided for @folderTreeAll.
  ///
  /// In en, this message translates to:
  /// **'All Folders'**
  String get folderTreeAll;

  /// No description provided for @folderDangerZone.
  ///
  /// In en, this message translates to:
  /// **'Folder Management'**
  String get folderDangerZone;

  /// No description provided for @videoRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get videoRename;

  /// No description provided for @videoRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Video'**
  String get videoRenameTitle;

  /// No description provided for @videoRenamedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Video renamed'**
  String get videoRenamedSuccess;

  /// No description provided for @videoRenamedAlias.
  ///
  /// In en, this message translates to:
  /// **'Display name saved (original file protected)'**
  String get videoRenamedAlias;

  /// No description provided for @videoResetAlias.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get videoResetAlias;

  /// No description provided for @storageCleanerTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage Cleaner'**
  String get storageCleanerTitle;

  /// No description provided for @storageCleanerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find duplicates, large files & watched videos'**
  String get storageCleanerSubtitle;

  /// No description provided for @storageCleanerTotalLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library Size'**
  String get storageCleanerTotalLibrary;

  /// No description provided for @storageCleanerReclaimable.
  ///
  /// In en, this message translates to:
  /// **'Reclaimable'**
  String get storageCleanerReclaimable;

  /// No description provided for @storageCleanerTabDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Duplicates'**
  String get storageCleanerTabDuplicates;

  /// No description provided for @storageCleanerTabLargest.
  ///
  /// In en, this message translates to:
  /// **'Largest'**
  String get storageCleanerTabLargest;

  /// No description provided for @storageCleanerTabWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get storageCleanerTabWatched;

  /// No description provided for @storageCleanerKeepBadge.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get storageCleanerKeepBadge;

  /// No description provided for @storageCleanerFreeCta.
  ///
  /// In en, this message translates to:
  /// **'Free {size} ({count})'**
  String storageCleanerFreeCta(String size, int count);

  /// No description provided for @storageCleanerNoDuplicates.
  ///
  /// In en, this message translates to:
  /// **'No duplicate videos found — your storage is clean.'**
  String get storageCleanerNoDuplicates;

  /// No description provided for @storageCleanerNoWatched.
  ///
  /// In en, this message translates to:
  /// **'No completed videos to clean yet.'**
  String get storageCleanerNoWatched;

  /// No description provided for @storageCleanerNoVideos.
  ///
  /// In en, this message translates to:
  /// **'No videos in library yet.'**
  String get storageCleanerNoVideos;

  /// No description provided for @storageCleanerConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean selected videos?'**
  String get storageCleanerConfirmTitle;

  /// No description provided for @storageCleanerConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove {count} selected videos ({size}) to free up space?'**
  String storageCleanerConfirmMessage(int count, String size);

  /// No description provided for @storageCleanerDone.
  ///
  /// In en, this message translates to:
  /// **'Freed {size} ({count} videos)'**
  String storageCleanerDone(String size, int count);

  /// No description provided for @vaultLockedFoldersSection.
  ///
  /// In en, this message translates to:
  /// **'Locked Folders'**
  String get vaultLockedFoldersSection;

  /// No description provided for @vaultUnlockFolder.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get vaultUnlockFolder;

  /// No description provided for @vaultCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Current 4-digit PIN'**
  String get vaultCurrentPin;

  /// No description provided for @vaultNewPin.
  ///
  /// In en, this message translates to:
  /// **'New 4-digit PIN'**
  String get vaultNewPin;

  /// No description provided for @vaultUnhideConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore to Library?'**
  String get vaultUnhideConfirmTitle;

  /// No description provided for @vaultUnhideConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Move \"{title}\" back to your public library?'**
  String vaultUnhideConfirmBody(String title);

  /// No description provided for @vaultUnlockFolderConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Unlock folder \"{name}\" and make its videos visible in the library?'**
  String vaultUnlockFolderConfirmBody(String name);

  /// No description provided for @actionPlayAsAudio.
  ///
  /// In en, this message translates to:
  /// **'Play as Audio-Only'**
  String get actionPlayAsAudio;

  /// No description provided for @actionExtractAudio.
  ///
  /// In en, this message translates to:
  /// **'Extract Audio (.m4a)'**
  String get actionExtractAudio;

  /// No description provided for @audioExtractingNotice.
  ///
  /// In en, this message translates to:
  /// **'Extracting audio track...'**
  String get audioExtractingNotice;

  /// No description provided for @audioExtractedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Audio saved to your library'**
  String get audioExtractedSuccess;

  /// No description provided for @audioExtractFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not extract audio track'**
  String get audioExtractFailed;

  /// No description provided for @audioQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Up Next Queue'**
  String get audioQueueTitle;

  /// No description provided for @audioQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get audioQueueEmpty;

  /// No description provided for @audioPlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get audioPlayNext;

  /// No description provided for @audioAddToQueue.
  ///
  /// In en, this message translates to:
  /// **'Add to Queue'**
  String get audioAddToQueue;

  /// No description provided for @audioAddedToQueue.
  ///
  /// In en, this message translates to:
  /// **'Added to audio queue'**
  String get audioAddedToQueue;

  /// No description provided for @audioClearUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Clear Upcoming'**
  String get audioClearUpcoming;

  /// No description provided for @audioRepeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat Off'**
  String get audioRepeatOff;

  /// No description provided for @audioRepeatAll.
  ///
  /// In en, this message translates to:
  /// **'Repeat All'**
  String get audioRepeatAll;

  /// No description provided for @audioRepeatOne.
  ///
  /// In en, this message translates to:
  /// **'Repeat One'**
  String get audioRepeatOne;

  /// No description provided for @audioShuffleOn.
  ///
  /// In en, this message translates to:
  /// **'Shuffle On'**
  String get audioShuffleOn;

  /// No description provided for @audioShuffleOff.
  ///
  /// In en, this message translates to:
  /// **'Shuffle Off'**
  String get audioShuffleOff;

  /// No description provided for @audioSleepTimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Sleep Timer'**
  String get audioSleepTimerTitle;

  /// No description provided for @audioSleepOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get audioSleepOff;

  /// No description provided for @audioSleepEndOfTrack.
  ///
  /// In en, this message translates to:
  /// **'End of track'**
  String get audioSleepEndOfTrack;

  /// No description provided for @audioBookmarksTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Bookmarks'**
  String get audioBookmarksTitle;

  /// No description provided for @audioBookmarkAdd.
  ///
  /// In en, this message translates to:
  /// **'Save Current Moment'**
  String get audioBookmarkAdd;

  /// No description provided for @audioBookmarksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks for this audio yet'**
  String get audioBookmarksEmpty;

  /// No description provided for @audioSkipSilence.
  ///
  /// In en, this message translates to:
  /// **'Skip Silence'**
  String get audioSkipSilence;

  /// No description provided for @audioPlayingVideoNotice.
  ///
  /// In en, this message translates to:
  /// **'Playing video as audio-only'**
  String get audioPlayingVideoNotice;

  /// No description provided for @externalStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'USB OTG & SD Card'**
  String get externalStorageTitle;

  /// No description provided for @externalStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse & play directly without copying'**
  String get externalStorageSubtitle;

  /// No description provided for @externalStoragePickFiles.
  ///
  /// In en, this message translates to:
  /// **'Open from System Files / USB'**
  String get externalStoragePickFiles;

  /// No description provided for @externalStorageEmpty.
  ///
  /// In en, this message translates to:
  /// **'No media files found in this folder'**
  String get externalStorageEmpty;

  /// No description provided for @externalStorageNoVolumes.
  ///
  /// In en, this message translates to:
  /// **'No external USB or SD storage detected'**
  String get externalStorageNoVolumes;

  /// No description provided for @externalStorageDirectBadge.
  ///
  /// In en, this message translates to:
  /// **'Direct Play'**
  String get externalStorageDirectBadge;

  /// No description provided for @widgetPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching Widget'**
  String get widgetPreviewTitle;

  /// No description provided for @widgetPreviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add OH Player widget from your home screen'**
  String get widgetPreviewSubtitle;

  /// No description provided for @widgetPreviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Play any video to populate your OLED widget'**
  String get widgetPreviewEmpty;

  /// No description provided for @widgetSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Widget'**
  String get widgetSyncNow;

  /// No description provided for @widgetSyncedNotice.
  ///
  /// In en, this message translates to:
  /// **'Home screen widget updated'**
  String get widgetSyncedNotice;

  /// No description provided for @watchStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch Stats & Insights'**
  String get watchStatsTitle;

  /// No description provided for @watchStatsTotalTime.
  ///
  /// In en, this message translates to:
  /// **'Actual Watch Time'**
  String get watchStatsTotalTime;

  /// No description provided for @watchStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Real playback time spent watching (excludes skips & pauses)'**
  String get watchStatsSubtitle;

  /// No description provided for @watchStatsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get watchStatsCompleted;

  /// No description provided for @watchStatsTimeSaved.
  ///
  /// In en, this message translates to:
  /// **'Time Saved'**
  String get watchStatsTimeSaved;

  /// No description provided for @watchStatsLibraryCount.
  ///
  /// In en, this message translates to:
  /// **'In Library'**
  String get watchStatsLibraryCount;

  /// No description provided for @watchStatsBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Library Breakdown'**
  String get watchStatsBreakdown;

  /// No description provided for @watchStatsTopFolders.
  ///
  /// In en, this message translates to:
  /// **'Top Folders'**
  String get watchStatsTopFolders;

  /// No description provided for @watchStatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start watching videos to build your local stats'**
  String get watchStatsEmpty;

  /// No description provided for @gestureMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Visual Gesture Guide'**
  String get gestureMapTitle;

  /// No description provided for @gestureMapSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap any screen zone to learn its gesture'**
  String get gestureMapSubtitle;

  /// No description provided for @gestureZoneBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get gestureZoneBrightness;

  /// No description provided for @gestureZoneBrightnessDesc.
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down on the left side to adjust screen brightness & Extra-Dim.'**
  String get gestureZoneBrightnessDesc;

  /// No description provided for @gestureZoneVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume & Boost'**
  String get gestureZoneVolume;

  /// No description provided for @gestureZoneVolumeDesc.
  ///
  /// In en, this message translates to:
  /// **'Swipe up or down on the right side to adjust volume and up to 200% boost.'**
  String get gestureZoneVolumeDesc;

  /// No description provided for @gestureZoneSeek.
  ///
  /// In en, this message translates to:
  /// **'Precision Scrub'**
  String get gestureZoneSeek;

  /// No description provided for @gestureZoneSeekDesc.
  ///
  /// In en, this message translates to:
  /// **'Drag horizontally anywhere in the center to scrub with live time preview.'**
  String get gestureZoneSeekDesc;

  /// No description provided for @gestureZoneDoubleTap.
  ///
  /// In en, this message translates to:
  /// **'Double-Tap Skip'**
  String get gestureZoneDoubleTap;

  /// No description provided for @gestureZoneDoubleTapDesc.
  ///
  /// In en, this message translates to:
  /// **'Double-tap the right side to skip forward 10s, or the left side to rewind 10s.'**
  String get gestureZoneDoubleTapDesc;

  /// No description provided for @gestureZoneHoldSpeed.
  ///
  /// In en, this message translates to:
  /// **'Hold 2x & Pinch Zoom'**
  String get gestureZoneHoldSpeed;

  /// No description provided for @gestureZoneHoldSpeedDesc.
  ///
  /// In en, this message translates to:
  /// **'Press and hold for temporary 2x speed, or pinch with two fingers to zoom.'**
  String get gestureZoneHoldSpeedDesc;

  /// No description provided for @mediaInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Media Info'**
  String get mediaInfoTitle;

  /// No description provided for @mediaInfoResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get mediaInfoResolution;

  /// No description provided for @mediaInfoAspectRatio.
  ///
  /// In en, this message translates to:
  /// **'Aspect Ratio'**
  String get mediaInfoAspectRatio;

  /// No description provided for @mediaInfoDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get mediaInfoDuration;

  /// No description provided for @mediaInfoFileSize.
  ///
  /// In en, this message translates to:
  /// **'File Size'**
  String get mediaInfoFileSize;

  /// No description provided for @mediaInfoBitrate.
  ///
  /// In en, this message translates to:
  /// **'Est. Bitrate'**
  String get mediaInfoBitrate;

  /// No description provided for @mediaInfoContainer.
  ///
  /// In en, this message translates to:
  /// **'Format / MIME'**
  String get mediaInfoContainer;

  /// No description provided for @mediaInfoFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get mediaInfoFolder;

  /// No description provided for @mediaInfoProgress.
  ///
  /// In en, this message translates to:
  /// **'Watch Progress'**
  String get mediaInfoProgress;

  /// No description provided for @mediaInfoSavedSpeed.
  ///
  /// In en, this message translates to:
  /// **'Saved Speed'**
  String get mediaInfoSavedSpeed;

  /// No description provided for @mediaInfoPath.
  ///
  /// In en, this message translates to:
  /// **'File Path'**
  String get mediaInfoPath;

  /// No description provided for @mediaInfoCopyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy Path'**
  String get mediaInfoCopyPath;

  /// No description provided for @mediaInfoPathCopied.
  ///
  /// In en, this message translates to:
  /// **'Path copied to clipboard'**
  String get mediaInfoPathCopied;

  /// No description provided for @smartHintDuplicatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Reclaim {size} from duplicates'**
  String smartHintDuplicatesTitle(String size);

  /// No description provided for @smartHintWatchedTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean {count} watched videos ({size})'**
  String smartHintWatchedTitle(int count, String size);

  /// No description provided for @smartHintPresetTitle.
  ///
  /// In en, this message translates to:
  /// **'Set speed preset for {folder}'**
  String smartHintPresetTitle(String folder);

  /// No description provided for @smartHintOpenCleaner.
  ///
  /// In en, this message translates to:
  /// **'Open Cleaner'**
  String get smartHintOpenCleaner;

  /// No description provided for @smartHintConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get smartHintConfigure;

  /// No description provided for @whatsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s New in OH Player'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewVersionBadge.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String whatsNewVersionBadge(Object version);

  /// No description provided for @layoutTwoColumns.
  ///
  /// In en, this message translates to:
  /// **'2 Columns'**
  String get layoutTwoColumns;

  /// No description provided for @layoutThreeColumns.
  ///
  /// In en, this message translates to:
  /// **'3 Columns'**
  String get layoutThreeColumns;

  /// No description provided for @layoutLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get layoutLibrary;

  /// No description provided for @whatsNewBtn.
  ///
  /// In en, this message translates to:
  /// **'What\'s New'**
  String get whatsNewBtn;

  /// No description provided for @whatsNewClose.
  ///
  /// In en, this message translates to:
  /// **'Awesome'**
  String get whatsNewClose;

  /// No description provided for @folderActionAddToPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist'**
  String get folderActionAddToPlaylist;

  /// No description provided for @folderActionAddToPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 video to a playlist} other{Add all {count} videos to a playlist}}'**
  String folderActionAddToPlaylistHint(int count);

  /// No description provided for @folderEmptyNoVideosHint.
  ///
  /// In en, this message translates to:
  /// **'This folder has no videos yet'**
  String get folderEmptyNoVideosHint;

  /// No description provided for @folderActionMove.
  ///
  /// In en, this message translates to:
  /// **'Move Folder'**
  String get folderActionMove;

  /// No description provided for @folderActionMoveHint.
  ///
  /// In en, this message translates to:
  /// **'Move folder and its videos to another location'**
  String get folderActionMoveHint;

  /// No description provided for @folderMoveToTitle.
  ///
  /// In en, this message translates to:
  /// **'Move Folder To'**
  String get folderMoveToTitle;

  /// No description provided for @folderMovedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Folder moved'**
  String get folderMovedSuccess;

  /// No description provided for @folderMoveInvalidDest.
  ///
  /// In en, this message translates to:
  /// **'Cannot move a folder into itself'**
  String get folderMoveInvalidDest;

  /// No description provided for @folderActionMoveToVault.
  ///
  /// In en, this message translates to:
  /// **'Move to Private Vault'**
  String get folderActionMoveToVault;

  /// No description provided for @folderActionQuickPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get folderActionQuickPin;

  /// No description provided for @folderActionQuickUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get folderActionQuickUnpin;

  /// No description provided for @folderActionQuickRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get folderActionQuickRename;

  /// No description provided for @folderActionQuickSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get folderActionQuickSettings;

  /// No description provided for @gestureCustomizerTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Player Gestures'**
  String get gestureCustomizerTitle;

  /// No description provided for @gestureCustomizerHint.
  ///
  /// In en, this message translates to:
  /// **'Swap sides or assign Zoom, Speed, Brightness, Volume & more'**
  String get gestureCustomizerHint;

  /// No description provided for @gestureSideLeft.
  ///
  /// In en, this message translates to:
  /// **'Left Side'**
  String get gestureSideLeft;

  /// No description provided for @gestureSideRight.
  ///
  /// In en, this message translates to:
  /// **'Right Side'**
  String get gestureSideRight;

  /// No description provided for @gestureSwapSidesBtn.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get gestureSwapSidesBtn;

  /// No description provided for @gestureResetDefaultsBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset Defaults'**
  String get gestureResetDefaultsBtn;

  /// No description provided for @gestureActionZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom In / Out'**
  String get gestureActionZoom;

  /// No description provided for @gestureActionZoomDesc.
  ///
  /// In en, this message translates to:
  /// **'Swipe to smoothly zoom the video between 100% and 400%.'**
  String get gestureActionZoomDesc;

  /// No description provided for @gestureActionSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get gestureActionSpeed;

  /// No description provided for @gestureActionSpeedDesc.
  ///
  /// In en, this message translates to:
  /// **'Swipe to adjust playback speed smoothly from 0.25x to 3.0x.'**
  String get gestureActionSpeedDesc;

  /// No description provided for @gestureActionOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get gestureActionOff;

  /// No description provided for @gestureActionOffDesc.
  ///
  /// In en, this message translates to:
  /// **'Ignore swipes on this zone to prevent accidental touches.'**
  String get gestureActionOffDesc;

  /// No description provided for @gestureToggleDoubleTap.
  ///
  /// In en, this message translates to:
  /// **'Double-Tap Skip'**
  String get gestureToggleDoubleTap;

  /// No description provided for @gestureToggleLongPress.
  ///
  /// In en, this message translates to:
  /// **'Long-Press Fast Speed'**
  String get gestureToggleLongPress;

  /// No description provided for @gestureTogglePinchZoom.
  ///
  /// In en, this message translates to:
  /// **'Pinch to Zoom'**
  String get gestureTogglePinchZoom;

  /// No description provided for @gestureChooseActionHint.
  ///
  /// In en, this message translates to:
  /// **'Choose action for this zone:'**
  String get gestureChooseActionHint;

  /// No description provided for @folderHiddenBadge.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get folderHiddenBadge;

  /// No description provided for @folderDeleteEmptyFolderHint.
  ///
  /// In en, this message translates to:
  /// **'Remove this empty folder'**
  String get folderDeleteEmptyFolderHint;

  /// No description provided for @folderDeleteEmptyConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'Delete empty folder \"{name}\"?'**
  String folderDeleteEmptyConfirmMsg(String name);

  /// No description provided for @widgetAddToHome.
  ///
  /// In en, this message translates to:
  /// **'Add to Home Screen'**
  String get widgetAddToHome;

  /// No description provided for @widgetPinnedNotice.
  ///
  /// In en, this message translates to:
  /// **'Widget pin dialog opened'**
  String get widgetPinnedNotice;

  /// No description provided for @widgetPinFallbackNotice.
  ///
  /// In en, this message translates to:
  /// **'Long-press your home screen → Widgets → OH Player'**
  String get widgetPinFallbackNotice;

  /// No description provided for @widgetResumeCta.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get widgetResumeCta;

  /// No description provided for @widgetOpenLibraryCta.
  ///
  /// In en, this message translates to:
  /// **'Open Library'**
  String get widgetOpenLibraryCta;

  /// No description provided for @widgetEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready for Cinema'**
  String get widgetEmptyTitle;

  /// No description provided for @widgetRemainingHours.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {mins}m left'**
  String widgetRemainingHours(int hours, int mins);

  /// No description provided for @widgetRemainingMins.
  ///
  /// In en, this message translates to:
  /// **'{mins}m left'**
  String widgetRemainingMins(int mins);

  /// No description provided for @widgetRemainingSecs.
  ///
  /// In en, this message translates to:
  /// **'{secs}s left'**
  String widgetRemainingSecs(int secs);

  /// No description provided for @widgetAlmostDone.
  ///
  /// In en, this message translates to:
  /// **'Almost done'**
  String get widgetAlmostDone;

  /// No description provided for @pipRewindTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rewind {seconds}s'**
  String pipRewindTooltip(int seconds);

  /// No description provided for @pipForwardTooltip.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds}s'**
  String pipForwardTooltip(int seconds);

  /// No description provided for @pipSpeedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Cycle speed'**
  String get pipSpeedTooltip;

  /// No description provided for @pipExpandTooltip.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get pipExpandTooltip;

  /// No description provided for @pipCloseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Close mini-player'**
  String get pipCloseTooltip;

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressBackAgainToExit;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update Available'**
  String get updateAvailableTitle;

  /// No description provided for @updateUrgentBadge.
  ///
  /// In en, this message translates to:
  /// **'Important Update'**
  String get updateUrgentBadge;

  /// No description provided for @updateRoutineBadge.
  ///
  /// In en, this message translates to:
  /// **'New Features'**
  String get updateRoutineBadge;

  /// No description provided for @updateNowBtn.
  ///
  /// In en, this message translates to:
  /// **'Update Now'**
  String get updateNowBtn;

  /// No description provided for @updateLaterBtn.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateLaterBtn;

  /// No description provided for @updateDownloadInstallBtn.
  ///
  /// In en, this message translates to:
  /// **'Download & Install'**
  String get updateDownloadInstallBtn;

  /// No description provided for @updateDownloadingLabel.
  ///
  /// In en, this message translates to:
  /// **'Downloading update...'**
  String get updateDownloadingLabel;

  /// No description provided for @updateCancelDownloadBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel Download'**
  String get updateCancelDownloadBtn;

  /// No description provided for @updateInstallNowBtn.
  ///
  /// In en, this message translates to:
  /// **'Install Update'**
  String get updateInstallNowBtn;

  /// No description provided for @updatePermissionNeededTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow App Installs'**
  String get updatePermissionNeededTitle;

  /// No description provided for @updatePermissionNeededMsg.
  ///
  /// In en, this message translates to:
  /// **'Enable \"Install unknown apps\" for OH Player so the downloaded update can be installed.'**
  String get updatePermissionNeededMsg;

  /// No description provided for @updateOpenPermissionSettingsBtn.
  ///
  /// In en, this message translates to:
  /// **'Open Install Permission'**
  String get updateOpenPermissionSettingsBtn;

  /// No description provided for @updateCheckBtn.
  ///
  /// In en, this message translates to:
  /// **'Check for Updates'**
  String get updateCheckBtn;

  /// No description provided for @updateCheckingLabel.
  ///
  /// In en, this message translates to:
  /// **'Checking GitHub releases...'**
  String get updateCheckingLabel;

  /// No description provided for @updateUpToDateNotice.
  ///
  /// In en, this message translates to:
  /// **'You are on the latest version (v{version})'**
  String updateUpToDateNotice(String version);

  /// No description provided for @updateCheckFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates. Check your connection and try again.'**
  String get updateCheckFailedNotice;

  /// No description provided for @updateDownloadFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Please try again.'**
  String get updateDownloadFailedNotice;

  /// No description provided for @updateVersionTransition.
  ///
  /// In en, this message translates to:
  /// **'v{current} → v{latest}'**
  String updateVersionTransition(String current, String latest);

  /// No description provided for @updateApkVariantLabel.
  ///
  /// In en, this message translates to:
  /// **'Package: {variant}'**
  String updateApkVariantLabel(String variant);

  /// No description provided for @updatePrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Downloads directly from GitHub (Elhendawy-1/OHPlayer). No personal data or media is ever shared.'**
  String get updatePrivacyNote;

  /// No description provided for @audioPreviousTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous track'**
  String get audioPreviousTooltip;

  /// No description provided for @audioNextTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next track'**
  String get audioNextTooltip;

  /// No description provided for @audioCloseTooltip.
  ///
  /// In en, this message translates to:
  /// **'Close audio player'**
  String get audioCloseTooltip;

  /// No description provided for @recycleBinTitle.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin'**
  String get recycleBinTitle;

  /// No description provided for @recycleBinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items stay here for 30 days before automatic permanent deletion'**
  String get recycleBinSubtitle;

  /// No description provided for @recycleBinEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin is empty'**
  String get recycleBinEmptyTitle;

  /// No description provided for @recycleBinEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted videos, audio files, and folders are kept safely for 30 days.'**
  String get recycleBinEmptySubtitle;

  /// No description provided for @recycleBinRetentionDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Expires today} =1{1 day left} other{{days} days left}}'**
  String recycleBinRetentionDaysLeft(int days);

  /// No description provided for @recycleBinRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get recycleBinRestore;

  /// No description provided for @recycleBinRestoreSelected.
  ///
  /// In en, this message translates to:
  /// **'Restore Selected'**
  String get recycleBinRestoreSelected;

  /// No description provided for @recycleBinRestoreAll.
  ///
  /// In en, this message translates to:
  /// **'Restore All'**
  String get recycleBinRestoreAll;

  /// No description provided for @recycleBinDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete Forever'**
  String get recycleBinDeleteForever;

  /// No description provided for @recycleBinEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Empty Bin'**
  String get recycleBinEmptyAction;

  /// No description provided for @recycleBinDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Forever?'**
  String get recycleBinDeleteConfirmTitle;

  /// No description provided for @recycleBinDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete {count} item(s)? This cannot be undone.'**
  String recycleBinDeleteConfirmBody(int count);

  /// No description provided for @recycleBinEmptyConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty Recycle Bin?'**
  String get recycleBinEmptyConfirmTitle;

  /// No description provided for @recycleBinEmptyConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Permanently erase all {count} item(s) ({size})? This cannot be undone.'**
  String recycleBinEmptyConfirmBody(int count, String size);

  /// No description provided for @recycleBinMovedNotice.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} item(s) to Recycle Bin'**
  String recycleBinMovedNotice(int count);

  /// No description provided for @recycleBinRestoredNotice.
  ///
  /// In en, this message translates to:
  /// **'Restored {count} item(s)'**
  String recycleBinRestoredNotice(int count);

  /// No description provided for @recycleBinDeletedNotice.
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted {count} item(s)'**
  String recycleBinDeletedNotice(int count);

  /// No description provided for @recycleBinOriginalLocation.
  ///
  /// In en, this message translates to:
  /// **'Original: {path}'**
  String recycleBinOriginalLocation(String path);

  /// No description provided for @recycleBinTypeVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get recycleBinTypeVideo;

  /// No description provided for @recycleBinTypeAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get recycleBinTypeAudio;

  /// No description provided for @recycleBinTypeFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get recycleBinTypeFolder;

  /// No description provided for @recycleBinParentRecreated.
  ///
  /// In en, this message translates to:
  /// **'Original folder was recreated'**
  String get recycleBinParentRecreated;

  /// No description provided for @recycleBinExternalDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Original external storage is disconnected. Reconnect it or choose another location.'**
  String get recycleBinExternalDisconnected;

  /// No description provided for @recycleBinPermissionExpired.
  ///
  /// In en, this message translates to:
  /// **'Folder access permission expired. Re-grant access to restore here.'**
  String get recycleBinPermissionExpired;

  /// No description provided for @recycleBinRestoreToFallback.
  ///
  /// In en, this message translates to:
  /// **'Choose Another Folder'**
  String get recycleBinRestoreToFallback;

  /// No description provided for @recycleBinItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Empty} =1{1 item} other{{count} items}}'**
  String recycleBinItemsCount(int count);

  /// No description provided for @extStorageTypeUsbFlash.
  ///
  /// In en, this message translates to:
  /// **'USB Flash Drive'**
  String get extStorageTypeUsbFlash;

  /// No description provided for @extStorageTypeUsbOtg.
  ///
  /// In en, this message translates to:
  /// **'USB OTG'**
  String get extStorageTypeUsbOtg;

  /// No description provided for @extStorageTypeSdCard.
  ///
  /// In en, this message translates to:
  /// **'SD Card'**
  String get extStorageTypeSdCard;

  /// No description provided for @extStorageTypeExternalDrive.
  ///
  /// In en, this message translates to:
  /// **'External Drive'**
  String get extStorageTypeExternalDrive;

  /// No description provided for @extStorageTypeMtpPhone.
  ///
  /// In en, this message translates to:
  /// **'Connected Phone (MTP)'**
  String get extStorageTypeMtpPhone;

  /// No description provided for @extStorageSpaceSummary.
  ///
  /// In en, this message translates to:
  /// **'{free} free of {total}'**
  String extStorageSpaceSummary(String free, String total);

  /// No description provided for @extStorageConnectBtn.
  ///
  /// In en, this message translates to:
  /// **'Connect Storage / Grant Folder Access'**
  String get extStorageConnectBtn;

  /// No description provided for @extStorageGrantedFolders.
  ///
  /// In en, this message translates to:
  /// **'Connected Folders'**
  String get extStorageGrantedFolders;

  /// No description provided for @extStorageRemoveGrant.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Folder'**
  String get extStorageRemoveGrant;

  /// No description provided for @extStorageMtpBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'MTP Device Detected'**
  String get extStorageMtpBannerTitle;

  /// No description provided for @extStorageMtpBannerBody.
  ///
  /// In en, this message translates to:
  /// **'Use Android\'s system file picker to grant folder access or stream files directly from this connected phone.'**
  String get extStorageMtpBannerBody;

  /// No description provided for @extStorageDisconnectedBanner.
  ///
  /// In en, this message translates to:
  /// **'External storage disconnected'**
  String get extStorageDisconnectedBanner;

  /// No description provided for @extStorageReconnectedBanner.
  ///
  /// In en, this message translates to:
  /// **'External storage connected'**
  String get extStorageReconnectedBanner;

  /// No description provided for @extStoragePlaybackInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Playback paused — external storage was disconnected.'**
  String get extStoragePlaybackInterrupted;

  /// No description provided for @extStorageRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh Drives'**
  String get extStorageRefresh;

  /// No description provided for @extStorageStreamingHint.
  ///
  /// In en, this message translates to:
  /// **'Direct zero-copy streaming playback'**
  String get extStorageStreamingHint;

  /// No description provided for @fileOpCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get fileOpCopy;

  /// No description provided for @fileOpCopyToFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy to Folder'**
  String get fileOpCopyToFolderTitle;

  /// No description provided for @fileOpCopiedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Copied {count} item(s)'**
  String fileOpCopiedSuccess(int count);

  /// No description provided for @fileOpCreateHere.
  ///
  /// In en, this message translates to:
  /// **'New Folder Here'**
  String get fileOpCreateHere;

  /// No description provided for @fileOpDeselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get fileOpDeselectAll;

  /// No description provided for @fileOpDoneSelection.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get fileOpDoneSelection;

  /// No description provided for @conflictDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Name Conflict'**
  String get conflictDialogTitle;

  /// No description provided for @conflictDialogBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" already exists in the destination folder.'**
  String conflictDialogBody(String name);

  /// No description provided for @conflictDialogBatchBody.
  ///
  /// In en, this message translates to:
  /// **'{count} item(s) already exist in the destination folder.'**
  String conflictDialogBatchBody(int count);

  /// No description provided for @conflictActionReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get conflictActionReplace;

  /// No description provided for @conflictActionKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep Both'**
  String get conflictActionKeepBoth;

  /// No description provided for @conflictActionSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get conflictActionSkip;

  /// No description provided for @conflictApplyToAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all conflicts'**
  String get conflictApplyToAll;

  /// No description provided for @sortFieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortFieldName;

  /// No description provided for @sortFieldDateCreated.
  ///
  /// In en, this message translates to:
  /// **'Date Created'**
  String get sortFieldDateCreated;

  /// No description provided for @sortFieldDateModified.
  ///
  /// In en, this message translates to:
  /// **'Date Modified'**
  String get sortFieldDateModified;

  /// No description provided for @sortFieldDateAdded.
  ///
  /// In en, this message translates to:
  /// **'Date Added'**
  String get sortFieldDateAdded;

  /// No description provided for @sortFieldSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get sortFieldSize;

  /// No description provided for @sortFieldMediaType.
  ///
  /// In en, this message translates to:
  /// **'File Type'**
  String get sortFieldMediaType;

  /// No description provided for @sortFieldDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sortFieldDuration;

  /// No description provided for @sortFieldRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get sortFieldRecentlyPlayed;

  /// No description provided for @sortDirectionAsc.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get sortDirectionAsc;

  /// No description provided for @sortDirectionDesc.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get sortDirectionDesc;

  /// No description provided for @folderInfoMediaSummary.
  ///
  /// In en, this message translates to:
  /// **'{videos, plural, =1{1 video} other{{videos} videos}} · {audios} audio · {size}'**
  String folderInfoMediaSummary(int videos, int audios, String size);

  /// No description provided for @folderInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Folder Info'**
  String get folderInfoTitle;

  /// No description provided for @foldersRecycleBinTile.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin'**
  String get foldersRecycleBinTile;

  /// No description provided for @actionShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get actionShare;

  /// No description provided for @actionShareSelected.
  ///
  /// In en, this message translates to:
  /// **'Share ({count})'**
  String actionShareSelected(int count);

  /// No description provided for @shareFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Share Folder'**
  String get shareFolderTitle;

  /// No description provided for @shareFolderMediaFiles.
  ///
  /// In en, this message translates to:
  /// **'Share Media Files'**
  String get shareFolderMediaFiles;

  /// No description provided for @shareFolderAsZip.
  ///
  /// In en, this message translates to:
  /// **'Share as ZIP Archive'**
  String get shareFolderAsZip;

  /// No description provided for @shareCreatingZip.
  ///
  /// In en, this message translates to:
  /// **'Creating ZIP archive...'**
  String get shareCreatingZip;

  /// No description provided for @shareZipFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create ZIP archive'**
  String get shareZipFailed;

  /// No description provided for @shareEmptyFolderNotice.
  ///
  /// In en, this message translates to:
  /// **'No media files in this folder to share'**
  String get shareEmptyFolderNotice;

  /// No description provided for @shareFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Could not share selected item(s)'**
  String get shareFailedNotice;

  /// No description provided for @incomingSharedMediaNotice.
  ///
  /// In en, this message translates to:
  /// **'Opened {count} shared item(s)'**
  String incomingSharedMediaNotice(int count);

  /// No description provided for @audioTabTracks.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get audioTabTracks;

  /// No description provided for @audioTabFolders.
  ///
  /// In en, this message translates to:
  /// **'Audio Folders'**
  String get audioTabFolders;

  /// No description provided for @audioTabPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Audio Playlists'**
  String get audioTabPlaylists;

  /// No description provided for @audioManageFolders.
  ///
  /// In en, this message translates to:
  /// **'Manage Audio Folders'**
  String get audioManageFolders;

  /// No description provided for @audioFolderInclude.
  ///
  /// In en, this message translates to:
  /// **'Include Folder'**
  String get audioFolderInclude;

  /// No description provided for @audioFolderExclude.
  ///
  /// In en, this message translates to:
  /// **'Exclude Folder'**
  String get audioFolderExclude;

  /// No description provided for @audioFolderIncludedBadge.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get audioFolderIncludedBadge;

  /// No description provided for @audioFolderExcludedBadge.
  ///
  /// In en, this message translates to:
  /// **'Excluded'**
  String get audioFolderExcludedBadge;

  /// No description provided for @audioPlaylistCreate.
  ///
  /// In en, this message translates to:
  /// **'New Audio Playlist'**
  String get audioPlaylistCreate;

  /// No description provided for @audioPlaylistRename.
  ///
  /// In en, this message translates to:
  /// **'Rename Audio Playlist'**
  String get audioPlaylistRename;

  /// No description provided for @audioPlaylistDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete Audio Playlist'**
  String get audioPlaylistDelete;

  /// No description provided for @audioPlaylistAddBtn.
  ///
  /// In en, this message translates to:
  /// **'Add to Audio Playlist'**
  String get audioPlaylistAddBtn;

  /// No description provided for @audioPlaylistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No audio playlists yet'**
  String get audioPlaylistEmpty;

  /// No description provided for @audioMinDurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide short audio clips'**
  String get audioMinDurationTitle;

  /// No description provided for @audioMinDurationValue.
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, =0{Off (show all)} other{Under {seconds}s}}'**
  String audioMinDurationValue(int seconds);

  /// No description provided for @audioLocalAlbumDefault.
  ///
  /// In en, this message translates to:
  /// **'Local Audio'**
  String get audioLocalAlbumDefault;

  /// No description provided for @audioVideoSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Video Audio'**
  String get audioVideoSourceLabel;

  /// No description provided for @audioOpenContainingFolder.
  ///
  /// In en, this message translates to:
  /// **'Open Containing Folder'**
  String get audioOpenContainingFolder;

  /// No description provided for @audioTracksCountPlural.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 tracks} =1{1 track} other{{count} tracks}}'**
  String audioTracksCountPlural(int count);

  /// No description provided for @collectionsTabFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get collectionsTabFolders;

  /// No description provided for @collectionsTabPlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get collectionsTabPlaylists;

  /// No description provided for @collectionsTabSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart Playlists'**
  String get collectionsTabSmart;

  /// No description provided for @smartPlaylistRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get smartPlaylistRecentlyAdded;

  /// No description provided for @smartPlaylistUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Unwatched'**
  String get smartPlaylistUnwatched;

  /// No description provided for @smartPlaylistContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get smartPlaylistContinueWatching;

  /// No description provided for @smartPlaylistUltraHd4k.
  ///
  /// In en, this message translates to:
  /// **'4K Ultra HD'**
  String get smartPlaylistUltraHd4k;

  /// No description provided for @smartPlaylistLongVideos.
  ///
  /// In en, this message translates to:
  /// **'Long Videos (30m+)'**
  String get smartPlaylistLongVideos;

  /// No description provided for @playlistShuffleAll.
  ///
  /// In en, this message translates to:
  /// **'Shuffle All'**
  String get playlistShuffleAll;

  /// No description provided for @playlistDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Playlist?'**
  String get playlistDeleteConfirmTitle;

  /// No description provided for @playlistDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"? Your video and audio files stay untouched.'**
  String playlistDeleteConfirmBody(String name);

  /// No description provided for @playlistItemRemovedNotice.
  ///
  /// In en, this message translates to:
  /// **'Removed from playlist'**
  String get playlistItemRemovedNotice;

  /// No description provided for @actionUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get actionUndo;

  /// No description provided for @clipExportSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Settings'**
  String get clipExportSettingsTitle;

  /// No description provided for @clipExportFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get clipExportFormatLabel;

  /// No description provided for @clipExportResolutionLabel.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get clipExportResolutionLabel;

  /// No description provided for @clipExportResolutionOriginal.
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get clipExportResolutionOriginal;

  /// No description provided for @clipExportFpsLabel.
  ///
  /// In en, this message translates to:
  /// **'Frame Rate'**
  String get clipExportFpsLabel;

  /// No description provided for @clipExportQualityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get clipExportQualityLabel;

  /// No description provided for @clipExportQualityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get clipExportQualityLow;

  /// No description provided for @clipExportQualityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get clipExportQualityMedium;

  /// No description provided for @clipExportQualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get clipExportQualityHigh;

  /// No description provided for @clipExportBitrateLabel.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get clipExportBitrateLabel;

  /// No description provided for @clipExportModeFastRemux.
  ///
  /// In en, this message translates to:
  /// **'Fast Remux (Lossless)'**
  String get clipExportModeFastRemux;

  /// No description provided for @clipExportModeTranscode.
  ///
  /// In en, this message translates to:
  /// **'Compatibility Transcode'**
  String get clipExportModeTranscode;

  /// No description provided for @clipExportProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'Exporting {percent}%'**
  String clipExportProgressPercent(int percent);

  /// No description provided for @clipExportEtaRemaining.
  ///
  /// In en, this message translates to:
  /// **'~{time} remaining'**
  String clipExportEtaRemaining(String time);

  /// No description provided for @clipExportCancelBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel Export'**
  String get clipExportCancelBtn;

  /// No description provided for @clipExportCancelledNotice.
  ///
  /// In en, this message translates to:
  /// **'Export cancelled'**
  String get clipExportCancelledNotice;

  /// No description provided for @clipExportBackgroundNotice.
  ///
  /// In en, this message translates to:
  /// **'Export continues safely in the background'**
  String get clipExportBackgroundNotice;

  /// No description provided for @clipExportShareOutput.
  ///
  /// In en, this message translates to:
  /// **'Share Output'**
  String get clipExportShareOutput;

  /// No description provided for @widgetMaxItemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Widget History Items'**
  String get widgetMaxItemsTitle;

  /// No description provided for @widgetMaxItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Show up to {count} recent videos & audio tracks'**
  String widgetMaxItemsHint(int count);

  /// No description provided for @widgetMediaHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse recent video & audio history from your home screen'**
  String get widgetMediaHistorySubtitle;

  /// No description provided for @widgetPrevItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous item'**
  String get widgetPrevItemTooltip;

  /// No description provided for @widgetNextItemTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next item'**
  String get widgetNextItemTooltip;

  /// No description provided for @widgetAudioBadge.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get widgetAudioBadge;

  /// No description provided for @widgetVideoBadge.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get widgetVideoBadge;

  /// No description provided for @autoCheckUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-Check Updates on Startup'**
  String get autoCheckUpdatesTitle;

  /// No description provided for @autoCheckUpdatesHint.
  ///
  /// In en, this message translates to:
  /// **'Turn off for strict 100% offline startup (manual check stays available)'**
  String get autoCheckUpdatesHint;

  /// No description provided for @watchStatsUnitHours.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String watchStatsUnitHours(int hours);

  /// No description provided for @watchStatsUnitMins.
  ///
  /// In en, this message translates to:
  /// **'{mins}m'**
  String watchStatsUnitMins(int mins);

  /// No description provided for @watchStatsUnitSecs.
  ///
  /// In en, this message translates to:
  /// **'{secs}s'**
  String watchStatsUnitSecs(int secs);

  /// No description provided for @quickProfilesTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Profiles'**
  String get quickProfilesTitle;

  /// No description provided for @quickProfilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Apply curated playback presets in one tap'**
  String get quickProfilesSubtitle;

  /// No description provided for @quickProfileDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get quickProfileDefault;

  /// No description provided for @quickProfileStudy.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get quickProfileStudy;

  /// No description provided for @quickProfileNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get quickProfileNight;

  /// No description provided for @quickProfileAppliedNotice.
  ///
  /// In en, this message translates to:
  /// **'Applied {profile} profile'**
  String quickProfileAppliedNotice(String profile);

  /// No description provided for @courseProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Course Progress'**
  String get courseProgressTitle;

  /// No description provided for @courseProgressRemainingAtSpeed.
  ///
  /// In en, this message translates to:
  /// **'{time} left at {speed}'**
  String courseProgressRemainingAtSpeed(String time, String speed);

  /// No description provided for @universalSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search videos, audio, folders, playlists, subtitles...'**
  String get universalSearchHint;

  /// No description provided for @universalSearchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Instant offline search across your library, including audio, bookmarks & subtitle text'**
  String get universalSearchPrompt;

  /// No description provided for @universalSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching results'**
  String get universalSearchNoResults;

  /// No description provided for @universalSearchAudioBadge.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get universalSearchAudioBadge;

  /// No description provided for @skipSilenceSensitivityLabel.
  ///
  /// In en, this message translates to:
  /// **'Sensitivity'**
  String get skipSilenceSensitivityLabel;

  /// No description provided for @skipSilenceSensitivityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get skipSilenceSensitivityLow;

  /// No description provided for @skipSilenceSensitivityBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get skipSilenceSensitivityBalanced;

  /// No description provided for @skipSilenceSensitivityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get skipSilenceSensitivityHigh;

  /// No description provided for @skipSilenceMinDurationLabel.
  ///
  /// In en, this message translates to:
  /// **'Minimum Silence Duration'**
  String get skipSilenceMinDurationLabel;

  /// No description provided for @skipSilenceRetainedPauseLabel.
  ///
  /// In en, this message translates to:
  /// **'Natural Pause Retained'**
  String get skipSilenceRetainedPauseLabel;

  /// No description provided for @skipSilenceSpeechPaddingLabel.
  ///
  /// In en, this message translates to:
  /// **'Speech Padding'**
  String get skipSilenceSpeechPaddingLabel;

  /// No description provided for @skipSilenceMusicAwareTitle.
  ///
  /// In en, this message translates to:
  /// **'Music-Aware Protection'**
  String get skipSilenceMusicAwareTitle;

  /// No description provided for @skipSilenceMusicAwareHint.
  ///
  /// In en, this message translates to:
  /// **'Prevents skipping quiet music or ambient passages'**
  String get skipSilenceMusicAwareHint;

  /// No description provided for @skipSilenceResetBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset Skip Silence Defaults'**
  String get skipSilenceResetBtn;

  /// No description provided for @tasksCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get tasksCenterTitle;

  /// No description provided for @tasksActiveTab.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get tasksActiveTab;

  /// No description provided for @tasksCompletedTab.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get tasksCompletedTab;

  /// No description provided for @tasksClearCompleted.
  ///
  /// In en, this message translates to:
  /// **'Clear Completed'**
  String get tasksClearCompleted;

  /// No description provided for @tasksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No background tasks'**
  String get tasksEmptyTitle;

  /// No description provided for @tasksEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Exports, conversions, and downloads will appear here.'**
  String get tasksEmptySubtitle;

  /// No description provided for @taskStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get taskStatusQueued;

  /// No description provided for @taskStatusPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get taskStatusPreparing;

  /// No description provided for @taskStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get taskStatusRunning;

  /// No description provided for @taskStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get taskStatusPaused;

  /// No description provided for @taskStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get taskStatusCompleted;

  /// No description provided for @taskStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get taskStatusFailed;

  /// No description provided for @taskStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get taskStatusCancelled;

  /// No description provided for @taskActionPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get taskActionPause;

  /// No description provided for @taskActionResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get taskActionResume;

  /// No description provided for @taskActionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get taskActionCancel;

  /// No description provided for @taskActionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get taskActionRetry;

  /// No description provided for @taskActionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get taskActionDismiss;

  /// No description provided for @updateDownloadPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get updateDownloadPause;

  /// No description provided for @updateDownloadResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get updateDownloadResume;

  /// No description provided for @updateDownloadSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get updateDownloadSpeed;

  /// No description provided for @updateDownloadEta.
  ///
  /// In en, this message translates to:
  /// **'ETA'**
  String get updateDownloadEta;

  /// No description provided for @updateStorageRequired.
  ///
  /// In en, this message translates to:
  /// **'Storage required'**
  String get updateStorageRequired;

  /// No description provided for @updateDownloadBackgroundHint.
  ///
  /// In en, this message translates to:
  /// **'Download continues safely in the background'**
  String get updateDownloadBackgroundHint;

  /// No description provided for @updateDownloadInBrowserBtn.
  ///
  /// In en, this message translates to:
  /// **'Download in Browser'**
  String get updateDownloadInBrowserBtn;

  /// No description provided for @updateDownloadInBrowserHint.
  ///
  /// In en, this message translates to:
  /// **'Opens official GitHub release in your browser'**
  String get updateDownloadInBrowserHint;

  /// No description provided for @updateBrowserOpenFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Could not open browser. Try downloading in-app.'**
  String get updateBrowserOpenFailedNotice;

  /// No description provided for @updateInsufficientStorageNotice.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage space to download this update.'**
  String get updateInsufficientStorageNotice;

  /// No description provided for @updateVerificationFailedNotice.
  ///
  /// In en, this message translates to:
  /// **'Update verification failed. Please retry or download in browser.'**
  String get updateVerificationFailedNotice;

  /// No description provided for @themeModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme Mode'**
  String get themeModeTitle;

  /// No description provided for @themeModeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeModeSystem;

  /// No description provided for @themeModeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In en, this message translates to:
  /// **'Studio Dark'**
  String get themeModeDark;

  /// No description provided for @themeModeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED Black'**
  String get themeModeAmoled;

  /// No description provided for @themeCustomAccent.
  ///
  /// In en, this message translates to:
  /// **'Custom Accent'**
  String get themeCustomAccent;

  /// No description provided for @themeDynamicColor.
  ///
  /// In en, this message translates to:
  /// **'Dynamic Color'**
  String get themeDynamicColor;

  /// No description provided for @themeHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High Contrast'**
  String get themeHighContrast;

  /// No description provided for @themeResetBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset Appearance Defaults'**
  String get themeResetBtn;

  /// No description provided for @layoutCustomizationTitle.
  ///
  /// In en, this message translates to:
  /// **'Layout & Library'**
  String get layoutCustomizationTitle;

  /// No description provided for @layoutViewModeGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid View'**
  String get layoutViewModeGrid;

  /// No description provided for @layoutViewModeList.
  ///
  /// In en, this message translates to:
  /// **'List View'**
  String get layoutViewModeList;

  /// No description provided for @layoutGridColumns.
  ///
  /// In en, this message translates to:
  /// **'Grid Columns'**
  String get layoutGridColumns;

  /// No description provided for @layoutDensityTitle.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get layoutDensityTitle;

  /// No description provided for @layoutDensityComfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get layoutDensityComfortable;

  /// No description provided for @layoutDensityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get layoutDensityCompact;

  /// No description provided for @layoutThumbnailSize.
  ///
  /// In en, this message translates to:
  /// **'Thumbnail Size'**
  String get layoutThumbnailSize;

  /// No description provided for @layoutThumbSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get layoutThumbSmall;

  /// No description provided for @layoutThumbMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get layoutThumbMedium;

  /// No description provided for @layoutThumbLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get layoutThumbLarge;

  /// No description provided for @layoutMetadataTitle.
  ///
  /// In en, this message translates to:
  /// **'Card Metadata'**
  String get layoutMetadataTitle;

  /// No description provided for @layoutDefaultTab.
  ///
  /// In en, this message translates to:
  /// **'Default Landing Tab'**
  String get layoutDefaultTab;

  /// No description provided for @layoutNavBarStyle.
  ///
  /// In en, this message translates to:
  /// **'Navigation Bar Style'**
  String get layoutNavBarStyle;

  /// No description provided for @layoutNavFloating.
  ///
  /// In en, this message translates to:
  /// **'Floating Pill'**
  String get layoutNavFloating;

  /// No description provided for @layoutNavDocked.
  ///
  /// In en, this message translates to:
  /// **'Docked Bar'**
  String get layoutNavDocked;

  /// No description provided for @layoutResetBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset Layout Defaults'**
  String get layoutResetBtn;

  /// No description provided for @audioPlayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get audioPlayerTitle;

  /// No description provided for @audioPlayerLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get audioPlayerLyrics;

  /// No description provided for @audioPlayerQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get audioPlayerQueue;

  /// No description provided for @audioPlayerShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get audioPlayerShuffle;

  /// No description provided for @audioPlayerRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get audioPlayerRepeat;

  /// No description provided for @trashModeNative.
  ///
  /// In en, this message translates to:
  /// **'System Trash'**
  String get trashModeNative;

  /// No description provided for @trashModeAppStaged.
  ///
  /// In en, this message translates to:
  /// **'App Recycle Bin'**
  String get trashModeAppStaged;

  /// No description provided for @trashModePermanent.
  ///
  /// In en, this message translates to:
  /// **'Permanent Delete'**
  String get trashModePermanent;

  /// No description provided for @settingsCatAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Layout'**
  String get settingsCatAppearance;

  /// No description provided for @settingsCatPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback & Controls'**
  String get settingsCatPlayback;

  /// No description provided for @settingsCatAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio & Silence'**
  String get settingsCatAudio;

  /// No description provided for @settingsCatLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library & Storage'**
  String get settingsCatLibrary;

  /// No description provided for @settingsCatIntelligence.
  ///
  /// In en, this message translates to:
  /// **'Subtitles & Speech'**
  String get settingsCatIntelligence;

  /// No description provided for @settingsCatSystem.
  ///
  /// In en, this message translates to:
  /// **'Tasks, Privacy & Updates'**
  String get settingsCatSystem;

  /// No description provided for @clipExportFormatGif.
  ///
  /// In en, this message translates to:
  /// **'Animated GIF'**
  String get clipExportFormatGif;

  /// No description provided for @clipExportFormatMp4.
  ///
  /// In en, this message translates to:
  /// **'MP4 Video'**
  String get clipExportFormatMp4;

  /// No description provided for @clipExportQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get clipExportQuality;

  /// No description provided for @clipExportFps.
  ///
  /// In en, this message translates to:
  /// **'Frame Rate'**
  String get clipExportFps;

  /// No description provided for @clipExportStartBtn.
  ///
  /// In en, this message translates to:
  /// **'Start Export'**
  String get clipExportStartBtn;

  /// No description provided for @clipExportBurnSubs.
  ///
  /// In en, this message translates to:
  /// **'Burn Subtitles'**
  String get clipExportBurnSubs;

  /// No description provided for @settingsSectionAppearanceLayout.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Layout'**
  String get settingsSectionAppearanceLayout;

  /// No description provided for @settingsSectionPlaybackVideo.
  ///
  /// In en, this message translates to:
  /// **'Playback & Video'**
  String get settingsSectionPlaybackVideo;

  /// No description provided for @settingsSectionAudioSkipSilence.
  ///
  /// In en, this message translates to:
  /// **'Audio & Skip Silence'**
  String get settingsSectionAudioSkipSilence;

  /// No description provided for @settingsSectionMediaLibraryStorage.
  ///
  /// In en, this message translates to:
  /// **'Media Library & Storage'**
  String get settingsSectionMediaLibraryStorage;

  /// No description provided for @settingsSectionSystemUpdates.
  ///
  /// In en, this message translates to:
  /// **'System & Updates'**
  String get settingsSectionSystemUpdates;

  /// No description provided for @settingsSectionStatsDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Stats & Diagnostics'**
  String get settingsSectionStatsDiagnostics;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @skipSilenceSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip Silence Settings'**
  String get skipSilenceSettingsTitle;

  /// No description provided for @tasksRecentTab.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get tasksRecentTab;

  /// No description provided for @tasksOpenOutput.
  ///
  /// In en, this message translates to:
  /// **'Open Output'**
  String get tasksOpenOutput;

  /// No description provided for @appearanceDynamicColorHint.
  ///
  /// In en, this message translates to:
  /// **'Adapt accent palette to your system wallpaper'**
  String get appearanceDynamicColorHint;

  /// No description provided for @appearanceHighContrastHint.
  ///
  /// In en, this message translates to:
  /// **'Increase border and text contrast across all screens'**
  String get appearanceHighContrastHint;

  /// No description provided for @wcagContrastBadge.
  ///
  /// In en, this message translates to:
  /// **'WCAG {ratio}:1'**
  String wcagContrastBadge(String ratio);

  /// No description provided for @colorHueLabel.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get colorHueLabel;

  /// No description provided for @colorSaturationLabel.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get colorSaturationLabel;

  /// No description provided for @colorLightnessLabel.
  ///
  /// In en, this message translates to:
  /// **'Lightness'**
  String get colorLightnessLabel;

  /// No description provided for @colorHexLabel.
  ///
  /// In en, this message translates to:
  /// **'Hex'**
  String get colorHexLabel;

  /// No description provided for @layoutDensitySpacious.
  ///
  /// In en, this message translates to:
  /// **'Spacious'**
  String get layoutDensitySpacious;

  /// No description provided for @layoutDefaultLibraryView.
  ///
  /// In en, this message translates to:
  /// **'Default Library View'**
  String get layoutDefaultLibraryView;

  /// No description provided for @layoutMetaDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get layoutMetaDuration;

  /// No description provided for @layoutMetaSize.
  ///
  /// In en, this message translates to:
  /// **'File Size'**
  String get layoutMetaSize;

  /// No description provided for @layoutMetaResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get layoutMetaResolution;

  /// No description provided for @layoutMetaFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder Name'**
  String get layoutMetaFolder;

  /// No description provided for @resetToDefaultsBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset to Defaults'**
  String get resetToDefaultsBtn;

  /// No description provided for @resetToDefaultsConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset to Defaults?'**
  String get resetToDefaultsConfirmTitle;

  /// No description provided for @resetToDefaultsConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This will restore default settings for this section.'**
  String get resetToDefaultsConfirmBody;

  /// No description provided for @skipSilenceEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Skip Silence'**
  String get skipSilenceEnableTitle;

  /// No description provided for @skipSilenceSensitivityConservative.
  ///
  /// In en, this message translates to:
  /// **'Conservative'**
  String get skipSilenceSensitivityConservative;

  /// No description provided for @skipSilenceSensitivityAggressive.
  ///
  /// In en, this message translates to:
  /// **'Aggressive'**
  String get skipSilenceSensitivityAggressive;

  /// No description provided for @skipSilenceRetainedNaturalPause.
  ///
  /// In en, this message translates to:
  /// **'Retained Natural Pause'**
  String get skipSilenceRetainedNaturalPause;

  /// No description provided for @skipSilenceSpeechPreservationPadding.
  ///
  /// In en, this message translates to:
  /// **'Speech Preservation Padding'**
  String get skipSilenceSpeechPreservationPadding;

  /// No description provided for @skipSilenceRestoreDefaultsBtn.
  ///
  /// In en, this message translates to:
  /// **'Restore Defaults'**
  String get skipSilenceRestoreDefaultsBtn;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help & shortcuts'**
  String get settingsHelp;

  /// No description provided for @settingsGuideHint.
  ///
  /// In en, this message translates to:
  /// **'Learn the playback controls'**
  String get settingsGuideHint;

  /// No description provided for @settingsGestureHint.
  ///
  /// In en, this message translates to:
  /// **'Seek, volume and brightness'**
  String get settingsGestureHint;

  /// No description provided for @settingsTasks.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get settingsTasks;

  /// No description provided for @settingsTasksHint.
  ///
  /// In en, this message translates to:
  /// **'Exports and updates'**
  String get settingsTasksHint;

  /// No description provided for @settingsAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme, Accent & Layout'**
  String get settingsAppearanceTitle;

  /// No description provided for @audioQueuesTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Queues'**
  String get audioQueuesTitle;

  /// No description provided for @audioManageQueues.
  ///
  /// In en, this message translates to:
  /// **'Manage Queues'**
  String get audioManageQueues;

  /// No description provided for @audioNewQueue.
  ///
  /// In en, this message translates to:
  /// **'New Queue'**
  String get audioNewQueue;

  /// No description provided for @audioQueueNameHint.
  ///
  /// In en, this message translates to:
  /// **'Queue name'**
  String get audioQueueNameHint;

  /// No description provided for @audioQueueSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get audioQueueSwitch;

  /// No description provided for @audioQueueRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get audioQueueRename;

  /// No description provided for @audioQueueMergeInto.
  ///
  /// In en, this message translates to:
  /// **'Merge into...'**
  String get audioQueueMergeInto;

  /// No description provided for @audioQueueReplaceWith.
  ///
  /// In en, this message translates to:
  /// **'Replace with...'**
  String get audioQueueReplaceWith;

  /// No description provided for @audioQueueDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get audioQueueDelete;

  /// No description provided for @audioQueueDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Queue?'**
  String get audioQueueDeleteConfirmTitle;

  /// No description provided for @audioQueueDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Delete queue \"{name}\"?'**
  String audioQueueDeleteConfirmBody(String name);

  /// No description provided for @audioQueueLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Maximum limit reached (20/20 queues)'**
  String get audioQueueLimitReached;

  /// No description provided for @audioQueueCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{count}/{max}'**
  String audioQueueCountBadge(int count, int max);

  /// No description provided for @audioQueueActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get audioQueueActiveBadge;

  /// No description provided for @audioQueueEmptyTracks.
  ///
  /// In en, this message translates to:
  /// **'No tracks in this queue'**
  String get audioQueueEmptyTracks;

  /// No description provided for @audioQueueLastPlayedAt.
  ///
  /// In en, this message translates to:
  /// **'Last: {title} · {position}'**
  String audioQueueLastPlayedAt(String title, String position);

  /// No description provided for @audioQueueMergeTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge Into Queue'**
  String get audioQueueMergeTargetTitle;

  /// No description provided for @audioQueueReplaceTargetTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace With Queue'**
  String get audioQueueReplaceTargetTitle;

  /// No description provided for @audioQueueMergedNotice.
  ///
  /// In en, this message translates to:
  /// **'Merged into \"{name}\"'**
  String audioQueueMergedNotice(String name);

  /// No description provided for @audioQueueReplacedNotice.
  ///
  /// In en, this message translates to:
  /// **'Replaced \"{name}\"'**
  String audioQueueReplacedNotice(String name);

  /// No description provided for @audioQueueCreatedNotice.
  ///
  /// In en, this message translates to:
  /// **'Created queue \"{name}\"'**
  String audioQueueCreatedNotice(String name);

  /// No description provided for @audioQueueNoOtherQueues.
  ///
  /// In en, this message translates to:
  /// **'Create another queue first'**
  String get audioQueueNoOtherQueues;

  /// No description provided for @audioTuneTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Tuning & Normalization'**
  String get audioTuneTitle;

  /// No description provided for @audioTransitionSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Gapless & Crossfade'**
  String get audioTransitionSectionTitle;

  /// No description provided for @audioGaplessTitle.
  ///
  /// In en, this message translates to:
  /// **'Gapless Playback'**
  String get audioGaplessTitle;

  /// No description provided for @audioGaplessHint.
  ///
  /// In en, this message translates to:
  /// **'Seamless transitions between consecutive tracks'**
  String get audioGaplessHint;

  /// No description provided for @audioCrossfadeTitle.
  ///
  /// In en, this message translates to:
  /// **'Crossfade Duration'**
  String get audioCrossfadeTitle;

  /// No description provided for @audioCrossfadeHint.
  ///
  /// In en, this message translates to:
  /// **'Smoothly blend the end of one track into the next'**
  String get audioCrossfadeHint;

  /// No description provided for @audioCrossfadeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get audioCrossfadeOff;

  /// No description provided for @audioCrossfadeSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String audioCrossfadeSeconds(int seconds);

  /// No description provided for @audioAbRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'A–B Repeat'**
  String get audioAbRepeatTitle;

  /// No description provided for @audioAbSetA.
  ///
  /// In en, this message translates to:
  /// **'Set A'**
  String get audioAbSetA;

  /// No description provided for @audioAbSetB.
  ///
  /// In en, this message translates to:
  /// **'Set B'**
  String get audioAbSetB;

  /// No description provided for @audioAbClear.
  ///
  /// In en, this message translates to:
  /// **'Clear A–B'**
  String get audioAbClear;

  /// No description provided for @audioAbBadgeRange.
  ///
  /// In en, this message translates to:
  /// **'A {start} → B {end}'**
  String audioAbBadgeRange(String start, String end);

  /// No description provided for @audioSleepCustomDuration.
  ///
  /// In en, this message translates to:
  /// **'Custom Duration'**
  String get audioSleepCustomDuration;

  /// No description provided for @audioSleepHoursLabel.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get audioSleepHoursLabel;

  /// No description provided for @audioSleepMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get audioSleepMinutesLabel;

  /// No description provided for @audioSleepAfterTracks.
  ///
  /// In en, this message translates to:
  /// **'Stop After Tracks'**
  String get audioSleepAfterTracks;

  /// No description provided for @audioSleepTracksLabel.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get audioSleepTracksLabel;

  /// No description provided for @audioSleepTrackCountUnit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}}'**
  String audioSleepTrackCountUnit(int count);

  /// No description provided for @audioSleepWhenTimerEnds.
  ///
  /// In en, this message translates to:
  /// **'When Timer Ends'**
  String get audioSleepWhenTimerEnds;

  /// No description provided for @audioSleepActionPause.
  ///
  /// In en, this message translates to:
  /// **'Pause playback'**
  String get audioSleepActionPause;

  /// No description provided for @audioSleepActionStopService.
  ///
  /// In en, this message translates to:
  /// **'Stop & close audio service'**
  String get audioSleepActionStopService;

  /// No description provided for @audioSleepRemainingLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining: {value}'**
  String audioSleepRemainingLabel(String value);

  /// No description provided for @audioSpeedPitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Speed, Pitch & Folder Speed'**
  String get audioSpeedPitchTitle;

  /// No description provided for @audioSpeedLabel.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get audioSpeedLabel;

  /// No description provided for @audioPitchLabel.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get audioPitchLabel;

  /// No description provided for @audioPitchSemitones.
  ///
  /// In en, this message translates to:
  /// **'{semitones} st'**
  String audioPitchSemitones(String semitones);

  /// No description provided for @audioPitchReset.
  ///
  /// In en, this message translates to:
  /// **'Reset 1.0x'**
  String get audioPitchReset;

  /// No description provided for @audioFolderSpeedSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Folder Speed'**
  String get audioFolderSpeedSectionTitle;

  /// No description provided for @audioFolderSpeedSave.
  ///
  /// In en, this message translates to:
  /// **'Save speed for \"{folder}\"'**
  String audioFolderSpeedSave(String folder);

  /// No description provided for @audioFolderSpeedClear.
  ///
  /// In en, this message translates to:
  /// **'Clear folder speed'**
  String get audioFolderSpeedClear;

  /// No description provided for @audioFolderSpeedActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Folder speed'**
  String get audioFolderSpeedActiveBadge;

  /// No description provided for @audioFolderSpeedSetBtn.
  ///
  /// In en, this message translates to:
  /// **'Folder Speed'**
  String get audioFolderSpeedSetBtn;

  /// No description provided for @audioFolderSpeedDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Speed for \"{folder}\"'**
  String audioFolderSpeedDialogTitle(String folder);

  /// No description provided for @audioFolderSpeedDefaultOption.
  ///
  /// In en, this message translates to:
  /// **'App Default'**
  String get audioFolderSpeedDefaultOption;

  /// No description provided for @audioDefaultSpeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Default Audio Speed'**
  String get audioDefaultSpeedTitle;

  /// No description provided for @audioDefaultSpeedHint.
  ///
  /// In en, this message translates to:
  /// **'Applied when tracks have no folder or saved speed'**
  String get audioDefaultSpeedHint;

  /// No description provided for @audioNormalizationTitle.
  ///
  /// In en, this message translates to:
  /// **'Volume Normalization (ReplayGain)'**
  String get audioNormalizationTitle;

  /// No description provided for @audioNormalizationHint.
  ///
  /// In en, this message translates to:
  /// **'Balance loudness across quiet and loud tracks'**
  String get audioNormalizationHint;

  /// No description provided for @audioNormModeOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get audioNormModeOff;

  /// No description provided for @audioNormModeTrack.
  ///
  /// In en, this message translates to:
  /// **'Track'**
  String get audioNormModeTrack;

  /// No description provided for @audioNormModeAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get audioNormModeAlbum;

  /// No description provided for @audioReplayGainPreamp.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain Preamp'**
  String get audioReplayGainPreamp;

  /// No description provided for @audioReplayGainFallback.
  ///
  /// In en, this message translates to:
  /// **'Fallback Gain (Untagged)'**
  String get audioReplayGainFallback;

  /// No description provided for @audioAutoAnalyzeLoudness.
  ///
  /// In en, this message translates to:
  /// **'Auto-Analyze Track Loudness'**
  String get audioAutoAnalyzeLoudness;

  /// No description provided for @audioAutoAnalyzeLoudnessHint.
  ///
  /// In en, this message translates to:
  /// **'Measure RMS loudness automatically when ReplayGain tags are missing'**
  String get audioAutoAnalyzeLoudnessHint;

  /// No description provided for @audioPreventClipping.
  ///
  /// In en, this message translates to:
  /// **'Prevent Clipping'**
  String get audioPreventClipping;

  /// No description provided for @audioPreventClippingHint.
  ///
  /// In en, this message translates to:
  /// **'Limit gain to avoid digital distortion on loud peaks'**
  String get audioPreventClippingHint;

  /// No description provided for @audioNormBadgeOff.
  ///
  /// In en, this message translates to:
  /// **'Norm: Off'**
  String get audioNormBadgeOff;

  /// No description provided for @audioNormBadgeAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing loudness...'**
  String get audioNormBadgeAnalyzing;

  /// No description provided for @audioNormBadgeReplayGain.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain {gain}'**
  String audioNormBadgeReplayGain(String gain);

  /// No description provided for @watchStatsTabVideo.
  ///
  /// In en, this message translates to:
  /// **'Video Stats'**
  String get watchStatsTabVideo;

  /// No description provided for @watchStatsTabAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio Stats'**
  String get watchStatsTabAudio;

  /// No description provided for @audioStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Listening Stats'**
  String get audioStatsTitle;

  /// No description provided for @audioStatsTotalTime.
  ///
  /// In en, this message translates to:
  /// **'Actual Listening Time'**
  String get audioStatsTotalTime;

  /// No description provided for @audioStatsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Real audio playback time (excludes pauses & seeks)'**
  String get audioStatsSubtitle;

  /// No description provided for @audioStatsPlayCount.
  ///
  /// In en, this message translates to:
  /// **'Plays'**
  String get audioStatsPlayCount;

  /// No description provided for @audioStatsPlaysUnit.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 play} other{{count} plays}}'**
  String audioStatsPlaysUnit(int count);

  /// No description provided for @audioStatsTracksPlayed.
  ///
  /// In en, this message translates to:
  /// **'Tracks Played'**
  String get audioStatsTracksPlayed;

  /// No description provided for @audioStatsTopTracks.
  ///
  /// In en, this message translates to:
  /// **'Top Tracks'**
  String get audioStatsTopTracks;

  /// No description provided for @audioStatsTopFolders.
  ///
  /// In en, this message translates to:
  /// **'Top Audio Folders'**
  String get audioStatsTopFolders;

  /// No description provided for @audioStatsFilterWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get audioStatsFilterWeek;

  /// No description provided for @audioStatsFilterMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get audioStatsFilterMonth;

  /// No description provided for @audioStatsFilterYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get audioStatsFilterYear;

  /// No description provided for @audioStatsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get audioStatsFilterAll;

  /// No description provided for @audioStatsExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get audioStatsExportCsv;

  /// No description provided for @audioStatsExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Audio stats CSV exported'**
  String get audioStatsExportSuccess;

  /// No description provided for @audioStatsExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export audio stats CSV'**
  String get audioStatsExportFailed;

  /// No description provided for @audioStatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Listen to audio tracks to build your local stats'**
  String get audioStatsEmpty;

  /// No description provided for @audioStatsHoursSuffix.
  ///
  /// In en, this message translates to:
  /// **'{hours} hrs'**
  String audioStatsHoursSuffix(String hours);

  /// No description provided for @audioFavoriteAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get audioFavoriteAdd;

  /// No description provided for @audioFavoriteRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get audioFavoriteRemove;

  /// No description provided for @audioFavoritesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorite tracks yet. Tap the heart icon on any track to add it here.'**
  String get audioFavoritesEmpty;

  /// No description provided for @audioFavoritesCategoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favorite tracks in this category yet.'**
  String get audioFavoritesCategoryEmpty;

  /// No description provided for @audioFavoritesAllChip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get audioFavoritesAllChip;

  /// No description provided for @audioFavoritesManageCategories.
  ///
  /// In en, this message translates to:
  /// **'Manage Categories'**
  String get audioFavoritesManageCategories;

  /// No description provided for @audioFavoritesNewCategory.
  ///
  /// In en, this message translates to:
  /// **'New Category'**
  String get audioFavoritesNewCategory;

  /// No description provided for @updateAvailableToast.
  ///
  /// In en, this message translates to:
  /// **'Update v{version} is available'**
  String updateAvailableToast(String version);

  /// No description provided for @audioTabArtists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get audioTabArtists;

  /// No description provided for @audioTabAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get audioTabAlbums;

  /// No description provided for @audioTabGenres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get audioTabGenres;

  /// No description provided for @audioTabFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get audioTabFavorites;

  /// No description provided for @audioSplitArtistsTitle.
  ///
  /// In en, this message translates to:
  /// **'Split Multi-Artist Tags'**
  String get audioSplitArtistsTitle;

  /// No description provided for @audioSplitArtistsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'List collaborating artists separately under Artists'**
  String get audioSplitArtistsSubtitle;

  /// No description provided for @audioArtistDelimitersLabel.
  ///
  /// In en, this message translates to:
  /// **'Artist Delimiters'**
  String get audioArtistDelimitersLabel;

  /// No description provided for @audioIgnoreArticlesTitle.
  ///
  /// In en, this message translates to:
  /// **'Ignore Leading Articles'**
  String get audioIgnoreArticlesTitle;

  /// No description provided for @audioIgnoreArticlesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sort ignoring leading \"The\", \"A\", \"An\", and \"ال\"'**
  String get audioIgnoreArticlesSubtitle;

  /// No description provided for @audioTagBrowseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching items found'**
  String get audioTagBrowseEmpty;

  /// No description provided for @audioArtistsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 artists} =1{1 artist} other{{count} artists}}'**
  String audioArtistsCount(int count);

  /// No description provided for @audioAlbumsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 albums} =1{1 album} other{{count} albums}}'**
  String audioAlbumsCount(int count);

  /// No description provided for @audioGenresCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 genres} =1{1 genre} other{{count} genres}}'**
  String audioGenresCount(int count);

  /// No description provided for @audioTracksCountSimple.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 tracks} =1{1 track} other{{count} tracks}}'**
  String audioTracksCountSimple(int count);

  /// No description provided for @audioAutoPlaylistsSection.
  ///
  /// In en, this message translates to:
  /// **'Auto Playlists'**
  String get audioAutoPlaylistsSection;

  /// No description provided for @audioSmartMostPlayed.
  ///
  /// In en, this message translates to:
  /// **'Most Played'**
  String get audioSmartMostPlayed;

  /// No description provided for @audioSmartRecentlyPlayed.
  ///
  /// In en, this message translates to:
  /// **'Recently Played'**
  String get audioSmartRecentlyPlayed;

  /// No description provided for @audioSmartRecentlyAdded.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get audioSmartRecentlyAdded;

  /// No description provided for @audioSmartNeverPlayed.
  ///
  /// In en, this message translates to:
  /// **'Never Played'**
  String get audioSmartNeverPlayed;

  /// No description provided for @audioSmartSaveAsPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Save as Playlist'**
  String get audioSmartSaveAsPlaylist;

  /// No description provided for @audioSmartSavedNotice.
  ///
  /// In en, this message translates to:
  /// **'Saved \"{name}\" to Audio Playlists'**
  String audioSmartSavedNotice(String name);

  /// No description provided for @audioSmartEmptyState.
  ///
  /// In en, this message translates to:
  /// **'No tracks match this smart playlist yet'**
  String get audioSmartEmptyState;

  /// No description provided for @audioLyricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get audioLyricsTitle;

  /// No description provided for @audioLyricsSyncedBadge.
  ///
  /// In en, this message translates to:
  /// **'Synced .lrc'**
  String get audioLyricsSyncedBadge;

  /// No description provided for @audioLyricsPlainBadge.
  ///
  /// In en, this message translates to:
  /// **'Plain text'**
  String get audioLyricsPlainBadge;

  /// No description provided for @audioLyricsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No lyrics found for this track. Tap Edit to add or sync lyrics.'**
  String get audioLyricsEmpty;

  /// No description provided for @audioLyricsEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit Lyrics'**
  String get audioLyricsEditAction;

  /// No description provided for @audioLyricsSaveAction.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get audioLyricsSaveAction;

  /// No description provided for @audioLyricsExportLrc.
  ///
  /// In en, this message translates to:
  /// **'Export .lrc'**
  String get audioLyricsExportLrc;

  /// No description provided for @audioLyricsSavedNotice.
  ///
  /// In en, this message translates to:
  /// **'Lyrics saved'**
  String get audioLyricsSavedNotice;

  /// No description provided for @audioLyricsStampNow.
  ///
  /// In en, this message translates to:
  /// **'Stamp Now'**
  String get audioLyricsStampNow;

  /// No description provided for @audioLyricsOffsetLabel.
  ///
  /// In en, this message translates to:
  /// **'Offset: {offset}'**
  String audioLyricsOffsetLabel(String offset);

  /// No description provided for @audioLyricsAbSelectMode.
  ///
  /// In en, this message translates to:
  /// **'Loop Lines A–B'**
  String get audioLyricsAbSelectMode;

  /// No description provided for @audioLyricsAbPickStart.
  ///
  /// In en, this message translates to:
  /// **'Tap start line (A)'**
  String get audioLyricsAbPickStart;

  /// No description provided for @audioLyricsAbPickEnd.
  ///
  /// In en, this message translates to:
  /// **'Tap end line (B)'**
  String get audioLyricsAbPickEnd;

  /// No description provided for @audioLyricsAbActiveLines.
  ///
  /// In en, this message translates to:
  /// **'Looping lines {start}–{end}'**
  String audioLyricsAbActiveLines(int start, int end);

  /// No description provided for @audioLyricsAbClear.
  ///
  /// In en, this message translates to:
  /// **'Clear A–B'**
  String get audioLyricsAbClear;

  /// No description provided for @audioLyricsTapToSeekHint.
  ///
  /// In en, this message translates to:
  /// **'Tap any line to seek'**
  String get audioLyricsTapToSeekHint;

  /// No description provided for @mediaActionEditTags.
  ///
  /// In en, this message translates to:
  /// **'Edit Tags'**
  String get mediaActionEditTags;

  /// No description provided for @mediaActionCutAudio.
  ///
  /// In en, this message translates to:
  /// **'Cut Audio'**
  String get mediaActionCutAudio;

  /// No description provided for @mediaActionViewCover.
  ///
  /// In en, this message translates to:
  /// **'View Cover Art'**
  String get mediaActionViewCover;

  /// No description provided for @mediaActionPinShortcut.
  ///
  /// In en, this message translates to:
  /// **'Pin to Home Screen'**
  String get mediaActionPinShortcut;

  /// No description provided for @audioTagEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Audio Tags'**
  String get audioTagEditorTitle;

  /// No description provided for @audioTagBatchTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Edit Tags (1 track)} other{Edit Tags ({count} tracks)}}'**
  String audioTagBatchTitle(int count);

  /// No description provided for @audioTagKeepExisting.
  ///
  /// In en, this message translates to:
  /// **'Keep existing'**
  String get audioTagKeepExisting;

  /// No description provided for @audioTagFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get audioTagFieldTitle;

  /// No description provided for @audioTagFieldArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get audioTagFieldArtist;

  /// No description provided for @audioTagFieldAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get audioTagFieldAlbum;

  /// No description provided for @audioTagFieldAlbumArtist.
  ///
  /// In en, this message translates to:
  /// **'Album Artist'**
  String get audioTagFieldAlbumArtist;

  /// No description provided for @audioTagFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get audioTagFieldGenre;

  /// No description provided for @audioTagFieldYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get audioTagFieldYear;

  /// No description provided for @audioTagFieldTrackNo.
  ///
  /// In en, this message translates to:
  /// **'Track #'**
  String get audioTagFieldTrackNo;

  /// No description provided for @audioTagFieldComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get audioTagFieldComment;

  /// No description provided for @audioTagChangeCover.
  ///
  /// In en, this message translates to:
  /// **'Change Cover'**
  String get audioTagChangeCover;

  /// No description provided for @audioTagRemoveCover.
  ///
  /// In en, this message translates to:
  /// **'Remove Cover'**
  String get audioTagRemoveCover;

  /// No description provided for @audioTagSaveSuccessFile.
  ///
  /// In en, this message translates to:
  /// **'Tags saved to audio file'**
  String get audioTagSaveSuccessFile;

  /// No description provided for @audioTagSaveSuccessLibrary.
  ///
  /// In en, this message translates to:
  /// **'Tags updated in library'**
  String get audioTagSaveSuccessLibrary;

  /// No description provided for @audioCoverViewerTitle.
  ///
  /// In en, this message translates to:
  /// **'Album Artwork'**
  String get audioCoverViewerTitle;

  /// No description provided for @audioCoverSaveGallery.
  ///
  /// In en, this message translates to:
  /// **'Save to Gallery'**
  String get audioCoverSaveGallery;

  /// No description provided for @audioCoverSavedGallery.
  ///
  /// In en, this message translates to:
  /// **'Cover saved to Gallery'**
  String get audioCoverSavedGallery;

  /// No description provided for @audioCoverNoArtwork.
  ///
  /// In en, this message translates to:
  /// **'No embedded cover artwork'**
  String get audioCoverNoArtwork;

  /// No description provided for @audioCutterTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Cutter'**
  String get audioCutterTitle;

  /// No description provided for @audioCutterStartLabel.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get audioCutterStartLabel;

  /// No description provided for @audioCutterEndLabel.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get audioCutterEndLabel;

  /// No description provided for @audioCutterSelectedDuration.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get audioCutterSelectedDuration;

  /// No description provided for @audioCutterPreviewSelection.
  ///
  /// In en, this message translates to:
  /// **'Preview Selection'**
  String get audioCutterPreviewSelection;

  /// No description provided for @audioCutterStopPreview.
  ///
  /// In en, this message translates to:
  /// **'Stop Preview'**
  String get audioCutterStopPreview;

  /// No description provided for @audioCutterFadeIn.
  ///
  /// In en, this message translates to:
  /// **'Fade In'**
  String get audioCutterFadeIn;

  /// No description provided for @audioCutterFadeOut.
  ///
  /// In en, this message translates to:
  /// **'Fade Out'**
  String get audioCutterFadeOut;

  /// No description provided for @audioCutterFormatLabel.
  ///
  /// In en, this message translates to:
  /// **'Output Format'**
  String get audioCutterFormatLabel;

  /// No description provided for @audioCutterOutputName.
  ///
  /// In en, this message translates to:
  /// **'Output File Name'**
  String get audioCutterOutputName;

  /// No description provided for @audioCutterExportAction.
  ///
  /// In en, this message translates to:
  /// **'Export Cut'**
  String get audioCutterExportAction;

  /// No description provided for @audioCutterExporting.
  ///
  /// In en, this message translates to:
  /// **'Exporting audio cut...'**
  String get audioCutterExporting;

  /// No description provided for @audioCutterExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved cut to {path}'**
  String audioCutterExportSuccess(String path);

  /// No description provided for @audioCutterExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export audio cut'**
  String get audioCutterExportFailed;

  /// No description provided for @audioCutterInvalidRange.
  ///
  /// In en, this message translates to:
  /// **'Selection must be at least 0.5 seconds'**
  String get audioCutterInvalidRange;

  /// No description provided for @audioFoldersFlatView.
  ///
  /// In en, this message translates to:
  /// **'Flat Folders'**
  String get audioFoldersFlatView;

  /// No description provided for @audioFoldersTreeView.
  ///
  /// In en, this message translates to:
  /// **'Folder Tree'**
  String get audioFoldersTreeView;

  /// No description provided for @audioFolderRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Audio Folder'**
  String get audioFolderRenameTitle;

  /// No description provided for @audioFolderRenameHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get audioFolderRenameHint;

  /// No description provided for @audioFolderRenamedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Folder renamed to \"{name}\"'**
  String audioFolderRenamedSuccess(String name);

  /// No description provided for @audioFolderSubfoldersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{0 folders} =1{1 subfolder} other{{count} subfolders}}'**
  String audioFolderSubfoldersCount(int count);

  /// No description provided for @audioCustomizeTabsTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Audio'**
  String get audioCustomizeTabsTitle;

  /// No description provided for @audioCustomizeTabsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder or hide tabs, tag rules, and notification buttons'**
  String get audioCustomizeTabsSubtitle;

  /// No description provided for @audioCustomizeTabsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset Default'**
  String get audioCustomizeTabsReset;

  /// No description provided for @audioCustomizeTabsMinOneError.
  ///
  /// In en, this message translates to:
  /// **'At least one tab must remain visible'**
  String get audioCustomizeTabsMinOneError;

  /// No description provided for @audioCustomizeNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Media Notification & Lockscreen'**
  String get audioCustomizeNotificationTitle;

  /// No description provided for @audioNotifShowFavorite.
  ///
  /// In en, this message translates to:
  /// **'Show Favorite Heart'**
  String get audioNotifShowFavorite;

  /// No description provided for @audioNotifShowShuffle.
  ///
  /// In en, this message translates to:
  /// **'Show Shuffle Button'**
  String get audioNotifShowShuffle;

  /// No description provided for @audioNotifShowRepeat.
  ///
  /// In en, this message translates to:
  /// **'Show Repeat Button'**
  String get audioNotifShowRepeat;

  /// No description provided for @selectionInvert.
  ///
  /// In en, this message translates to:
  /// **'Invert Selection'**
  String get selectionInvert;

  /// No description provided for @audioShortcutPinned.
  ///
  /// In en, this message translates to:
  /// **'Shortcut \"{label}\" added to Home Screen'**
  String audioShortcutPinned(String label);

  /// No description provided for @audioShortcutUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Pinned shortcuts are not supported on this launcher'**
  String get audioShortcutUnsupported;

  /// No description provided for @actionOpenWith.
  ///
  /// In en, this message translates to:
  /// **'Open with...'**
  String get actionOpenWith;

  /// No description provided for @recycleBinDeletePrompt.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Move 1 item to Recycle Bin?} other{Move {count} items to Recycle Bin?}}'**
  String recycleBinDeletePrompt(int count);

  /// No description provided for @folderOpenSubfolder.
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get folderOpenSubfolder;

  /// No description provided for @playlistRemoveItem.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get playlistRemoveItem;

  /// No description provided for @extStorageForwardTooltip.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get extStorageForwardTooltip;

  /// No description provided for @unknownAlbumLabel.
  ///
  /// In en, this message translates to:
  /// **'Unknown Album'**
  String get unknownAlbumLabel;

  /// No description provided for @unknownGenreLabel.
  ///
  /// In en, this message translates to:
  /// **'Unknown Genre'**
  String get unknownGenreLabel;

  /// No description provided for @backgroundTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Background Tasks'**
  String get backgroundTasksTitle;

  /// No description provided for @backgroundTasksActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active} other{{count} active}}'**
  String backgroundTasksActiveCount(int count);

  /// No description provided for @backgroundTasksTotalCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No tasks} =1{1 total} other{{count} total}}'**
  String backgroundTasksTotalCount(int count);

  /// No description provided for @backgroundTasksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No background tasks yet.'**
  String get backgroundTasksEmpty;

  /// No description provided for @backgroundTasksClearCompleted.
  ///
  /// In en, this message translates to:
  /// **'Clear Completed'**
  String get backgroundTasksClearCompleted;

  /// No description provided for @taskStatusActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get taskStatusActive;

  /// No description provided for @taskEtaSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s left'**
  String taskEtaSeconds(int seconds);

  /// No description provided for @taskEtaMinutesSeconds.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m {seconds}s left'**
  String taskEtaMinutesSeconds(int minutes, int seconds);

  /// No description provided for @deviceGalleryTrash.
  ///
  /// In en, this message translates to:
  /// **'System Trash'**
  String get deviceGalleryTrash;

  /// No description provided for @ohPlayerTrash.
  ///
  /// In en, this message translates to:
  /// **'OH Player Recycle Bin'**
  String get ohPlayerTrash;

  /// No description provided for @deleteForeverAction.
  ///
  /// In en, this message translates to:
  /// **'Delete Forever'**
  String get deleteForeverAction;

  /// No description provided for @internalStorageLabel.
  ///
  /// In en, this message translates to:
  /// **'Internal Storage'**
  String get internalStorageLabel;

  /// No description provided for @folderNoMediaFiles.
  ///
  /// In en, this message translates to:
  /// **'No media files in this folder'**
  String get folderNoMediaFiles;

  /// No description provided for @playlistsLogicalHint.
  ///
  /// In en, this message translates to:
  /// **'Playlists organize shortcuts — your media files stay untouched.'**
  String get playlistsLogicalHint;

  /// No description provided for @audioAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get audioAddFavorite;

  /// No description provided for @audioRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get audioRemoveFavorite;

  /// No description provided for @audioSetCustomCover.
  ///
  /// In en, this message translates to:
  /// **'Set Custom Cover'**
  String get audioSetCustomCover;

  /// No description provided for @audioFavoriteCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorite Categories'**
  String get audioFavoriteCategoriesTitle;

  /// No description provided for @audioWriteTagsToFile.
  ///
  /// In en, this message translates to:
  /// **'Write tags to audio file'**
  String get audioWriteTagsToFile;

  /// No description provided for @audioWriteTagsToFileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Updates embedded ID3 tags when file is writable'**
  String get audioWriteTagsToFileSubtitle;

  /// No description provided for @audioLyricsEditorHint.
  ///
  /// In en, this message translates to:
  /// **'Paste or type lyrics (supports [mm:ss.xx] timestamps)'**
  String get audioLyricsEditorHint;

  /// No description provided for @audioCutterErrorRange.
  ///
  /// In en, this message translates to:
  /// **'Invalid trim range selected'**
  String get audioCutterErrorRange;

  /// No description provided for @audioCutterErrorProcess.
  ///
  /// In en, this message translates to:
  /// **'Could not process this audio track'**
  String get audioCutterErrorProcess;

  /// No description provided for @audioCutterErrorSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save exported audio file'**
  String get audioCutterErrorSave;

  /// No description provided for @audioCoverSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save cover to Gallery'**
  String get audioCoverSaveFailed;

  /// No description provided for @audioNotifMaxTwoHint.
  ///
  /// In en, this message translates to:
  /// **'Android media notifications display up to 2 extra buttons alongside Prev / Play / Next.'**
  String get audioNotifMaxTwoHint;

  /// No description provided for @audioCreateQueueButton.
  ///
  /// In en, this message translates to:
  /// **'Create Queue'**
  String get audioCreateQueueButton;

  /// No description provided for @audioSleepRemainingTracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track left} other{{count} tracks left}}'**
  String audioSleepRemainingTracks(int count);

  /// No description provided for @lyricsSidecarExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Saved in app — could not write .lrc file to storage'**
  String get lyricsSidecarExportFailed;

  /// No description provided for @backupRestoreSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline Backup & Restore'**
  String get backupRestoreSectionTitle;

  /// No description provided for @backupExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Backup (.ohbackup)'**
  String get backupExportTitle;

  /// No description provided for @backupExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save settings, playlists, bookmarks, tags, lyrics & audio queues offline'**
  String get backupExportSubtitle;

  /// No description provided for @backupRestoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore Backup'**
  String get backupRestoreTitle;

  /// No description provided for @backupRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Import a saved .ohbackup archive from device storage'**
  String get backupRestoreSubtitle;

  /// No description provided for @backupExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup exported successfully'**
  String get backupExportSuccess;

  /// No description provided for @backupRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup restored successfully'**
  String get backupRestoreSuccess;

  /// No description provided for @backupInvalidError.
  ///
  /// In en, this message translates to:
  /// **'Selected file is not a valid OH Player backup'**
  String get backupInvalidError;

  /// No description provided for @backupUnsupportedVersionError.
  ///
  /// In en, this message translates to:
  /// **'This backup was created by a newer version of OH Player'**
  String get backupUnsupportedVersionError;

  /// No description provided for @settingsAudioCustomizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize Audio Tabs & Controls'**
  String get settingsAudioCustomizeTitle;

  /// No description provided for @settingsAudioCustomizeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder tabs, artist splitting, and media notification buttons'**
  String get settingsAudioCustomizeSubtitle;

  /// No description provided for @audioHomeWidgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Player Home Widget'**
  String get audioHomeWidgetTitle;

  /// No description provided for @audioHomeWidgetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Control playback and favorites right from your home screen'**
  String get audioHomeWidgetSubtitle;

  /// No description provided for @addAudioWidgetAction.
  ///
  /// In en, this message translates to:
  /// **'Add Audio Widget'**
  String get addAudioWidgetAction;

  /// No description provided for @historyClearedNotice.
  ///
  /// In en, this message translates to:
  /// **'Watch history cleared'**
  String get historyClearedNotice;

  /// No description provided for @appearanceResetNotice.
  ///
  /// In en, this message translates to:
  /// **'Appearance restored to defaults'**
  String get appearanceResetNotice;

  /// No description provided for @layoutResetNotice.
  ///
  /// In en, this message translates to:
  /// **'Layout restored to defaults'**
  String get layoutResetNotice;

  /// No description provided for @skipSilenceResetNotice.
  ///
  /// In en, this message translates to:
  /// **'Skip Silence restored to defaults'**
  String get skipSilenceResetNotice;

  /// No description provided for @actionBarMinOneNotice.
  ///
  /// In en, this message translates to:
  /// **'Keep at least one action bar button enabled'**
  String get actionBarMinOneNotice;

  /// No description provided for @invalidHexColorError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid 6-digit hex color (e.g. #2563EB)'**
  String get invalidHexColorError;

  /// No description provided for @fieldRequiredError.
  ///
  /// In en, this message translates to:
  /// **'Please enter a value'**
  String get fieldRequiredError;

  /// No description provided for @audioConsoleTune.
  ///
  /// In en, this message translates to:
  /// **'Tune'**
  String get audioConsoleTune;

  /// No description provided for @audioConsolePitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get audioConsolePitch;

  /// No description provided for @audioConsoleSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get audioConsoleSleep;

  /// No description provided for @audioConsoleTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get audioConsoleTags;

  /// No description provided for @audioConsoleCut.
  ///
  /// In en, this message translates to:
  /// **'Cut'**
  String get audioConsoleCut;

  /// No description provided for @updatePerformanceRecommendationShort.
  ///
  /// In en, this message translates to:
  /// **'Update recommended for the best performance & experience'**
  String get updatePerformanceRecommendationShort;

  /// No description provided for @updatePerformanceRecommendation.
  ///
  /// In en, this message translates to:
  /// **'For the best performance, smoother playback, and latest improvements, we recommend updating to the newest version.'**
  String get updatePerformanceRecommendation;

  /// No description provided for @audioLyricsExpandTooltip.
  ///
  /// In en, this message translates to:
  /// **'Expand lyrics'**
  String get audioLyricsExpandTooltip;

  /// No description provided for @audioLyricsHideTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide lyrics on cover'**
  String get audioLyricsHideTooltip;

  /// No description provided for @audioLyricsShowTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show live lyrics on cover'**
  String get audioLyricsShowTooltip;

  /// No description provided for @audioLyricsShowBadge.
  ///
  /// In en, this message translates to:
  /// **'Show lyrics'**
  String get audioLyricsShowBadge;

  /// No description provided for @audioLyricsLiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get audioLyricsLiveBadge;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
