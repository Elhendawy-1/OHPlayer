// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'OH Player';

  @override
  String get deviceProfileTitle => 'قدرات الجهاز المكتشفة تلقائيًا';

  @override
  String get displayMetric => 'الشاشة';

  @override
  String get hdrMetric => 'دعم HDR';

  @override
  String get audioMetric => 'هندسة الصوت';

  @override
  String get inputMetric => 'الإدخال والنظام';

  @override
  String get customSkipPreviewTitle => 'تخصيص ثواني التقديم والترجيع';

  @override
  String get customSkipPreviewHint =>
      'تحكم مستقل تمامًا لكل اتجاه (ترجيع وتقديم)';

  @override
  String get skipBackwardLabel => 'ترجيع';

  @override
  String get skipForwardLabel => 'تقديم';

  @override
  String get accentThemeTitle => 'لون الثيم فوق الأسود OLED';

  @override
  String get accentCinema => 'أحمر سينمائي';

  @override
  String get accentGalaxy => 'أزرق جالاكسي';

  @override
  String get accentGold => 'ذهبي هادئ';

  @override
  String get accentEmerald => 'أخضر زمردي';

  @override
  String get accentCyan => 'سماوي نيون';

  @override
  String get accentViolet => 'بنفسجي ملكي';

  @override
  String get accentOrange => 'برتقالي غروب';

  @override
  String get accentRose => 'وردي نيون';

  @override
  String get accentTitanium => 'فضي تيتانيوم';

  @override
  String get skipSilenceActiveBadge => 'تخطي الصمت';

  @override
  String get languageSwitchLabel => 'English';

  @override
  String get statusSdrFallback => 'وضع SDR آمن';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navFolders => 'المجلدات';

  @override
  String get navAudio => 'الصوتيات';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get continueWatching => 'متابعة المشاهدة';

  @override
  String get allVideos => 'كل الفيديوهات';

  @override
  String videosCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيديو',
      many: '$count فيديو',
      few: '$count فيديوهات',
      two: 'فيديوهان',
      one: 'فيديو واحد',
      zero: 'لا توجد فيديوهات',
    );
    return '$_temp0';
  }

  @override
  String get searchHint => 'ابحث في الفيديوهات أو المجلدات…';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterUnwatched => 'غير مشاهد';

  @override
  String get filterLong => 'أكثر من 20 د';

  @override
  String get filterHd4k => '1080p / 4K';

  @override
  String get sortDateDesc => 'الأحدث';

  @override
  String get sortNameAsc => 'الاسم';

  @override
  String get sortDurationDesc => 'الأطول';

  @override
  String get sortSizeDesc => 'الأكبر حجمًا';

  @override
  String get sortRecentlyPlayed => 'شوهد مؤخرًا';

  @override
  String get emptyLibraryTitle => 'لا توجد فيديوهات';

  @override
  String get emptyLibrarySubtitle =>
      'أضف فيديوهات على الجهاز أو امسح الفلتر والبحث الحالي.';

  @override
  String get permissionTitle => 'الوصول للفيديوهات المحلية';

  @override
  String get permissionSubtitle =>
      'يعرض OH Player فيديوهات جهازك فقط محليًا. بدون إعلانات، بدون رفع، وخصوصية 100%.';

  @override
  String get permissionGrantBtn => 'السماح بالوصول للفيديوهات';

  @override
  String get permissionPickFile => 'اختيار ملف فيديو واحد';

  @override
  String get iosImportFiles => 'استيراد من الملفات';

  @override
  String get iosFilesHint =>
      'ضع ملفات MKV أو MP4 أو SRT أو MP3 داخل مجلد On My iPhone ← OH Player في تطبيق الملفات.';

  @override
  String get sheetStartOver => 'ابدأ من البداية';

  @override
  String get sheetMarkWatched => 'تمت المشاهدة';

  @override
  String get sheetClose => 'إغلاق';

  @override
  String get foldersTitle => 'المجلدات';

  @override
  String hiddenFoldersTitle(int count) {
    return 'المجلدات المخفية ($count)';
  }

  @override
  String get folderHide => 'إخفاء';

  @override
  String get folderRestore => 'إظهار';

  @override
  String get folderEmptyTitle => 'لا توجد مجلدات ظاهرة';

  @override
  String get folderEmptySubtitle =>
      'افتح المجلدات المخفية بالأسفل أو اسمح بالوصول للفيديوهات.';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get libraryPrefsTitle => 'تفضيلات المكتبة';

  @override
  String get hideShortClipsTitle => 'إخفاء المقاطع القصيرة (أقل من 5 ثوانٍ)';

  @override
  String get hideShortClipsHint =>
      'يُبعد مقاطع الحالات والفيديوهات الصغيرة جدًا عن مكتبتك';

  @override
  String get clearHistoryBtn => 'مسح سجل المشاهدة';

  @override
  String get languageSectionTitle => 'لغة التطبيق';

  @override
  String nextPhaseCta(String version) {
    return 'مشغّل OH الإصدار $version';
  }

  @override
  String get skipPickerBackwardTitle => 'تخصيص ثواني الترجيع';

  @override
  String get skipPickerForwardTitle => 'تخصيص ثواني التقديم';

  @override
  String get skipPickerSubtitle =>
      'اختر رقمًا سريعًا أو اكتب أي مدة مخصصة (1–300 ثانية). النقر المزدوج يستخدم نفس الرقم.';

  @override
  String get skipPickerCustomHint => 'ثوانٍ مخصصة (1–300)';

  @override
  String get applyBtn => 'تطبيق';

  @override
  String get speedSheetTitle => 'سرعة التشغيل';

  @override
  String resumedFromLabel(String time) {
    return 'تم الاستئناف من $time';
  }

  @override
  String holdSpeedBanner(String speed) {
    return 'تسريع مؤقت $speed';
  }

  @override
  String get hudExtraDim => 'إعتام ليلي';

  @override
  String get hudBoost => 'تضخيم';

  @override
  String get screenLockActive => 'الشاشة مقفولة';

  @override
  String get kidsLockActive => 'قفل الأطفال مفعّل';

  @override
  String get holdToUnlock => 'اضغط مطوّلًا لفتح القفل';

  @override
  String get actionLock => 'قفل';

  @override
  String get actionSubtitles => 'الترجمة';

  @override
  String get actionAudioFx => 'الصوت';

  @override
  String get actionResize => 'الأبعاد';

  @override
  String get actionMute => 'كتم';

  @override
  String get actionRotate => 'تدوير';

  @override
  String get actionPip => 'PiP';

  @override
  String get actionAudioBg => 'خلفية';

  @override
  String get actionDecoder => 'المحرك';

  @override
  String get actionBarCustomizerTitle => 'تخصيص شريط المشغل';

  @override
  String get actionBarPreviewLabel => 'معاينة حية لشريط الأزرار';

  @override
  String get resetDefault => 'استعادة الافتراضي';

  @override
  String get customizeBarHint =>
      'أظهر أو أخفِ ورتّب أزرار الشريط السفلي داخل المشغل';

  @override
  String get holdSpeedTitle => 'سرعة الضغط المطوّل';

  @override
  String get volumeBoostTitle => 'تضخيم الصوت (حتى 200%)';

  @override
  String get volumeBoostHint => 'تضخيم الصوت الهادئ حتى 200%';

  @override
  String get subNoneLoaded => 'لا توجد ترجمة خارجية محمّلة';

  @override
  String get subLoadExternal => 'تحميل ترجمة (.srt/.vtt/.ass)';

  @override
  String get subTurnOff => 'إيقاف';

  @override
  String get subSyncTitle => 'مزامنة الترجمة';

  @override
  String get subFontSize => 'حجم الخط';

  @override
  String get subColor => 'لون الترجمة';

  @override
  String get subBgOpacity => 'شفافية الخلفية';

  @override
  String get audioModeTitle => 'وضع تحسين الصوت';

  @override
  String get audioModeStandard => 'قياسي';

  @override
  String get audioModeDialogue => 'وضوح الحوار';

  @override
  String get audioModeNight => 'الوضع الليلي';

  @override
  String get skipSilenceTitle => 'تخطي الصمت';

  @override
  String get skipSilenceHint => 'ممتاز للمحاضرات والكورسات والبودكاست';

  @override
  String get btSyncTitle => 'مزامنة صوت البلوتوث';

  @override
  String get btSyncOffset => 'تأخير الصوت';

  @override
  String get skipIntroBtn => 'تخطي المقدمة';

  @override
  String endsAtLabel(String time) {
    return 'ينتهي $time';
  }

  @override
  String get skipIntroPresetTitle => 'تخطي المقدمة';

  @override
  String get skipIntroOff => 'إيقاف';

  @override
  String get actionNightFilter => 'فلتر ليلي';

  @override
  String get actionStats => 'إحصائيات';

  @override
  String get statsSheetTitle => 'إحصائيات التشغيل';

  @override
  String get statsResolution => 'الدقة';

  @override
  String get statsDecoder => 'المفكك';

  @override
  String get statsVideoCodec => 'ترميز الفيديو';

  @override
  String get statsAudioCodec => 'ترميز الصوت';

  @override
  String get statsRefreshDropped => 'التردد والفريمات';

  @override
  String get statsHdrCache => 'HDR والكاش';

  @override
  String get forceSdrTitle => 'إجبار SDR';

  @override
  String get forceSdrHint =>
      'إيقاف معالجة HDR إذا كان الفيديو معتمًا أو ساطعًا أكثر من اللازم';

  @override
  String get nightFilterTitle => 'فلتر المشاهدة الليلي';

  @override
  String get nightFilterHint =>
      'طبقة دافئة مريحة للعين على شاشة OLED في الظلام';

  @override
  String get autoPlayNextTitle => 'تشغيل الحلقة التالية تلقائيًا';

  @override
  String get actionTools => 'الأدوات';

  @override
  String get toolsSheetTitle => 'أدوات المحترفين';

  @override
  String get toolsTabTools => 'الأدوات';

  @override
  String get toolsTabBookmarks => 'العلامات';

  @override
  String get toolsTabChapters => 'الفصول';

  @override
  String get abRepeatTitle => 'تكرار مقطع A-B';

  @override
  String get abSetA => 'تحديد A';

  @override
  String get abSetB => 'تحديد B';

  @override
  String get abClear => 'مسح';

  @override
  String get sleepTimerTitle => 'مؤقت النوم';

  @override
  String get sleepOff => 'إيقاف';

  @override
  String get sleepEndOfVideo => 'نهاية الفيديو';

  @override
  String get flipTitle => 'عكس / قلب الصورة';

  @override
  String get flipNone => 'عادي';

  @override
  String get flipH => 'أفقي';

  @override
  String get flipV => 'رأسي';

  @override
  String get flipBoth => 'الاثنين';

  @override
  String get screenshotCaptureBtn => 'التقاط الفريم الأصلي';

  @override
  String get bookmarkAddBtn => 'إضافة علامة هنا';

  @override
  String get bookmarkEmpty =>
      'لا توجد علامات بعد. اضغط بالأعلى لحفظ المشهد الحالي.';

  @override
  String get chaptersEmpty => 'لا توجد فصول داخل هذا الفيديو.';

  @override
  String get vaultTitle => 'الخزينة الخاصة';

  @override
  String get vaultSubtitle =>
      'فيديوهات محلية محمية بالبصمة أو رمز PIN مشفّر من 4 أرقام (PBKDF2).';

  @override
  String get vaultConfirmPin => 'تأكيد رمز PIN';

  @override
  String get vaultPinMismatch => 'يجب تطابق الرمزين وتكوّنهما من 4 أرقام.';

  @override
  String get vaultSetupBtn => 'تعيين رمز الخزينة';

  @override
  String vaultLockedOut(int seconds) {
    return 'محاولات خاطئة كثيرة. أعد المحاولة بعد $seconds ث.';
  }

  @override
  String get vaultUnlockBiometric => 'فتح بالبصمة';

  @override
  String get vaultUnlockFaceId => 'فتح بـ Face ID';

  @override
  String get vaultUnlockPin => 'أدخل رمز PIN من 4 أرقام';

  @override
  String get vaultWrongPin => 'الرمز غير صحيح. حاول مرة أخرى.';

  @override
  String get vaultEmpty => 'الخزينة الخاصة فارغة حاليًا.';

  @override
  String get vaultLockNow => 'قفل الخزينة';

  @override
  String get catAll => 'الكل';

  @override
  String get catMovies => 'أفلام';

  @override
  String get catSeries => 'مسلسلات';

  @override
  String get catMore => 'أخرى';

  @override
  String get actionPlayNow => 'تشغيل الآن';

  @override
  String get actionResumeNow => 'استئناف';

  @override
  String get moveToVault => 'نقل للخزينة الخاصة';

  @override
  String episodesCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حلقة',
      many: '$count حلقة',
      few: '$count حلقات',
      two: 'حلقتان',
      one: 'حلقة واحدة',
      zero: 'لا توجد حلقات',
    );
    return '$_temp0';
  }

  @override
  String get audioSectionTitle => 'مكتبة الصوتيات';

  @override
  String get audioSectionToggle => 'قسم الصوتيات (اختياري)';

  @override
  String get audioSectionHint =>
      'إظهار تبويب مخصص للملفات الصوتية (MP3, FLAC, M4A) والبودكاست';

  @override
  String get audioPermissionGrantBtn => 'السماح بالوصول للصوتيات';

  @override
  String get audioPermissionTitle => 'الوصول للملفات الصوتية';

  @override
  String get audioPermissionSubtitle =>
      'اسمح بالوصول لتصفح وتشغيل الصوتيات والبودكاست محليًا بدون إنترنت.';

  @override
  String get audioEmpty => 'لا توجد ملفات صوتية على الجهاز حاليًا.';

  @override
  String get subSecondaryTitle => 'ترجمة ثانوية (ترجمتين معًا)';

  @override
  String get subLoadSecondary => 'إضافة ترجمة ثانية (.srt/.vtt/.ass)';

  @override
  String get subTapToSync => 'مزامنة الآن';

  @override
  String get subEmbeddedTracks => 'الترجمات المدمجة';

  @override
  String get audioEmbeddedTracks => 'مسارات الصوت';

  @override
  String get subOffTrack => 'إيقاف';

  @override
  String get playbackErrorTitle => 'تعذّر تشغيل الفيديو';

  @override
  String get retryBtn => 'إعادة المحاولة';

  @override
  String get switchDecoderBtn => 'تغيير المفكك';

  @override
  String get smartRewindTitle => 'ترجيع ذكي عند الاستئناف';

  @override
  String get smartRewindHint =>
      'ترجيع تلقائي ثانيتين بعد إيقاف أطول من 30 ثانية';

  @override
  String get vaultChangePin => 'تغيير رمز الخزينة';

  @override
  String get clearHistoryConfirmTitle => 'مسح سجل المشاهدة؟';

  @override
  String get clearHistoryConfirmMsg =>
      'سيتم حذف مواضع المشاهدة المحفوظة فقط، ولن تُحذف ملفات الفيديو.';

  @override
  String get cancelBtn => 'إلغاء';

  @override
  String get resizeFit => 'احتواء';

  @override
  String get resizeCrop => 'قص';

  @override
  String get resizeStretch => 'تمديد';

  @override
  String get a11yPlay => 'تشغيل';

  @override
  String get a11yPause => 'إيقاف مؤقت';

  @override
  String a11yRewindSeconds(int seconds) {
    return 'ترجيع $seconds ثانية';
  }

  @override
  String a11yForwardSeconds(int seconds) {
    return 'تقديم $seconds ثانية';
  }

  @override
  String get actionMore => 'المزيد';

  @override
  String get quickOptionsTitle => 'خيارات سريعة';

  @override
  String get customizerTipBanner =>
      'اختر حتى 5 أزرار للشريط السفلي (والباقي يبقى منظماً داخل ⋮ المزيد). اضغط مطوّلاً على أي زر أو على ⓘ لمعرفة وظيفته.';

  @override
  String get customizerMaxHint => 'يتم عرض أول 5 أزرار مفعّلة في الشريط السفلي';

  @override
  String get descBtnLock => 'قفل اللمس لمنع أي ضغط غير مقصود أثناء المشاهدة.';

  @override
  String get descBtnSubtitles =>
      'تحميل ترجمة خارجية أو مزدوجة، مزامنة التوقيت، وتبديل مسار الصوت.';

  @override
  String get descBtnAudioFx =>
      'توضيح الحوار، الوضع الليلي للصوت، أو تخطي الصمت.';

  @override
  String get descBtnSpeed => 'تغيير سرعة الفيديو من 0.25x حتى 3.0x.';

  @override
  String get descBtnResize => 'التبديل بين: احتواء، قص (ملء الشاشة)، أو تمديد.';

  @override
  String get descBtnMute => 'كتم الصوت أو إعادة تشغيله بضغطة واحدة.';

  @override
  String get descBtnRotate => 'التبديل اليدوي بين العرض الأفقي والرأسي للشاشة.';

  @override
  String get descBtnPip => 'تصغير الفيديو في نافذة عائمة (صورة داخل صورة).';

  @override
  String get descBtnBackgroundAudio =>
      'إكمال تشغيل الصوت في الخلفية عند إغلاق الشاشة.';

  @override
  String get descBtnDecoder =>
      'تبديل محرك التشغيل بين HW+ (تلقائي) وHW (سريع) وSW (FFmpeg).';

  @override
  String get descBtnNightFilter => 'إضافة طبقة دافئة مريحة للعين في الظلام.';

  @override
  String get descBtnStats =>
      'عرض الدقة والكوديك وHDR والإطارات المفقودة مباشرة.';

  @override
  String get descBtnTools =>
      'فتح التكرار A–B، مؤقت النوم، قلب الصورة، لقطة شاشة، والعلامات.';

  @override
  String get tipsTitle => 'دليل سريع لاستخدام OH Player';

  @override
  String get tips1 =>
      'اضغط مطوّلاً على أي زر داخل المشغّل أو التخصيص لمعرفة وظيفته فوراً.';

  @override
  String get tips2 =>
      'اضغط مطوّلاً على زري الترجيع/التقديم لتغيير الثواني (من 1 إلى 300 ثانية).';

  @override
  String get tips3 =>
      'اسحب يمينًا للإضاءة ويسارًا للصوت، انقر مرتين يمينًا/يسارًا للتقديم والترجيع 10 ثوانٍ، أو اضغط مطوّلًا لتسريع 2x.';

  @override
  String get tips4 =>
      'اضغط على ⋮ المزيد داخل المشغّل للوصول لـ HW+/SW، الفلتر الليلي، التكرار A–B، ومؤقت النوم.';

  @override
  String get tipsGotIt => 'فهمت';

  @override
  String get openQuickGuideBtn => 'نصائح سريعة ومساعدة';

  @override
  String get bookmarkNameHint => 'اسم العلامة المخصص';

  @override
  String get bookmarkSaveBtn => 'حفظ العلامة';

  @override
  String get bookmarkRenameTitle => 'إعادة تسمية العلامة';

  @override
  String get audioDescStandard => 'الصوت الأصلي بدون أي تعديل أو معالجة.';

  @override
  String get audioDescDialogue =>
      'يبرز وضوح أصوات الكلام ويقلل الضجيج المنخفض.';

  @override
  String get audioDescNight =>
      'يخفّض الأصوات العالية المفاجئة ويرفع الهمس للراحة الليلية.';

  @override
  String fileOpSelectedCount(int count) {
    return 'تم تحديد $count';
  }

  @override
  String get fileOpSelectAll => 'الكل';

  @override
  String get fileOpMove => 'نقل';

  @override
  String get fileOpVault => 'الخزنة';

  @override
  String get fileOpDelete => 'حذف';

  @override
  String get fileOpMoveToFolderTitle => 'نقل إلى مجلد';

  @override
  String get fileOpCreateFolder => 'إنشاء مجلد جديد';

  @override
  String get fileOpFolderNameHint => 'اسم المجلد';

  @override
  String get fileOpCreateAndMove => 'إنشاء ونقل';

  @override
  String get fileOpDeleteConfirmTitle => 'حذف الفيديوهات؟';

  @override
  String fileOpDeleteConfirmBody(int count) {
    return 'هل تريد حذف $count عنصر محدد نهائيًا من الجهاز؟';
  }

  @override
  String get fileOpCancel => 'إلغاء';

  @override
  String fileOpMovedSuccess(int count) {
    return 'تم نقل $count فيديو';
  }

  @override
  String fileOpDeletedSuccess(int count) {
    return 'تم حذف $count فيديو';
  }

  @override
  String fileOpPartialFailure(int failed) {
    return 'اكتملت العملية مع تعذّر $failed عنصر';
  }

  @override
  String get fileOpNoFolders => 'لا توجد مجلدات متاحة بعد';

  @override
  String get zoomResetLabel => 'إعادة ضبط';

  @override
  String statsDroppedShort(int count) {
    return '$count ساقط';
  }

  @override
  String get bookmarkDefaultScene => 'مشهد';

  @override
  String get screenshotSaved => 'تم الحفظ في ألبوم OH Player';

  @override
  String get screenshotCaptured => 'تم التقاط لقطة شاشة';

  @override
  String get screenshotUnavailable => 'التقاط الإطار غير متاح';

  @override
  String get screenshotPermissionDenied => 'تم رفض صلاحية المعرض';

  @override
  String get screenshotFailed => 'تعذّر حفظ الإطار';

  @override
  String get subtitleLoadFailed => 'تعذّر تحميل ملف الترجمة';

  @override
  String get defaultSpeakerName => 'سماعة الجهاز';

  @override
  String get unknownArtistLabel => 'فنان غير معروف';

  @override
  String get vaultPinChanged => 'تم تحديث رمز الخزينة';

  @override
  String get fileOpCreateFolderFailed => 'تعذّر إنشاء المجلد';

  @override
  String get fileOpFailed => 'فشلت العملية';

  @override
  String get bgAudioEnabledNotice => 'تم تفعيل الصوت في الخلفية';

  @override
  String get bgAudioDisabledNotice => 'تم إيقاف الصوت في الخلفية';

  @override
  String get audioSearchHint => 'ابحث عن صوتيات، فنان، ألبوم...';

  @override
  String get iosAudioEmptyHint =>
      'استورد ملفات MP3 أو FLAC أو M4A أو WAV من تطبيق الملفات.';

  @override
  String get sleepEndShort => 'النهاية';

  @override
  String get clockAm => 'ص';

  @override
  String get clockPm => 'م';

  @override
  String chapterNumber(int index) {
    return 'الفصل $index';
  }

  @override
  String get audioChannelStereo => 'ستيريو';

  @override
  String get audioChannelMono => 'أحادي';

  @override
  String get actionKidsLock => 'قفل الأطفال';

  @override
  String get vaultUnlockTouchId => 'فتح عبر بصمة الإصبع';

  @override
  String get vaultRestoreToLibrary => 'استعادة إلى المكتبة';

  @override
  String get iosPhotosDeniedBanner =>
      'الوصول إلى مكتبة الصور متوقف. فعّله من الإعدادات لعرض فيديوهات الصور.';

  @override
  String get openSettingsBtn => 'الإعدادات';

  @override
  String get skipPickerInvalidRange => 'أدخل رقمًا بين 1 و300 ثانية';

  @override
  String get filterFavorites => 'المفضلة';

  @override
  String get playlistsTitle => 'قوائم التشغيل';

  @override
  String get playlistFavoritesTitle => 'المفضلة';

  @override
  String get playlistCreateNew => 'قائمة جديدة';

  @override
  String get playlistNameHint => 'اسم القائمة';

  @override
  String get playlistRename => 'إعادة تسمية';

  @override
  String get playlistDelete => 'حذف';

  @override
  String get playlistPlayAll => 'تشغيل الكل';

  @override
  String get playlistAddBtn => 'إضافة إلى قائمة';

  @override
  String get playlistAddedNotice => 'تمت الإضافة إلى القائمة';

  @override
  String get playlistEmptyTitle => 'لا توجد قوائم تشغيل بعد';

  @override
  String get playlistEmptySubtitle =>
      'أنشئ قائمة لتجميع الفيديوهات وتشغيلها بالتسلسل.';

  @override
  String get playlistItemsEmpty => 'لا توجد فيديوهات في هذه القائمة بعد.';

  @override
  String get favoriteAdd => 'تفضيل';

  @override
  String get favoriteRemove => 'إزالة من المفضلة';

  @override
  String get sleepFadeOutTitle => 'تلاشي الصوت تدريجيًا (آخر 10 ث)';

  @override
  String get clipExportTitle => 'تصدير مقطع';

  @override
  String get clipExportMp4Btn => 'تصدير MP4';

  @override
  String get clipExportGifBtn => 'تصدير GIF';

  @override
  String get clipExporting => 'جارٍ التصدير...';

  @override
  String get clipExportSaved => 'تم الحفظ في ألبوم OH Player';

  @override
  String get clipExportDenied => 'تم رفض صلاحية المعرض';

  @override
  String get clipExportUnsupported => 'تصدير المقطع غير متاح لهذا الترميز';

  @override
  String get clipExportFailed => 'تعذّر تصدير المقطع';

  @override
  String clipDurationSecLabel(int seconds) {
    return '$secondsث';
  }

  @override
  String get libraryFilterSortBtn => 'تصفية وترتيب';

  @override
  String get librarySortTitle => 'ترتيب حسب';

  @override
  String get libraryFilterTitle => 'تصفية';

  @override
  String get libraryRescanTitle => 'تحديث مكتبة الفيديوهات';

  @override
  String get libraryRescanHint => 'إعادة فحص الجهاز لاكتشاف الفيديوهات الجديدة';

  @override
  String get libraryRescanDone => 'تم تحديث المكتبة';

  @override
  String get videoMoreOptions => 'خيارات أكثر';

  @override
  String get videoLessOptions => 'خيارات أقل';

  @override
  String get foldersQuickSpaces => 'المجموعات والخصوصية';

  @override
  String get foldersDeviceSection => 'مجلدات الجهاز';

  @override
  String playlistsCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قائمة تشغيل',
      many: '$count قائمة تشغيل',
      few: '$count قوائم تشغيل',
      two: 'قائمتا تشغيل',
      one: 'قائمة تشغيل واحدة',
      zero: '0 قوائم تشغيل',
    );
    return '$_temp0';
  }

  @override
  String favoritesCountBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيديو مفضّل',
      many: '$count فيديو مفضّل',
      few: '$count فيديوهات مفضّلة',
      two: 'فيديوهان مفضّلان',
      one: 'فيديو مفضّل',
      zero: '0 مفضلة',
    );
    return '$_temp0';
  }

  @override
  String vaultSubtitleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'محمي برمز سري · $count فيديو',
      many: 'محمي برمز سري · $count فيديو',
      few: 'محمي برمز سري · $count فيديوهات',
      two: 'محمي برمز سري · فيديوهان',
      one: 'محمي برمز سري · فيديو واحد',
      zero: 'محمي برمز سري · 0 فيديو',
    );
    return '$_temp0';
  }

  @override
  String get playlistsYourSection => 'قوائمك';

  @override
  String get favoritesEmptyHint =>
      'اضغط على تفضيل لأي فيديو من المكتبة ليظهر هنا للوصول السريع.';

  @override
  String get playlistEmptyAddHint =>
      'افتح قائمة أي فيديو من المكتبة واختر إضافة إلى قائمة.';

  @override
  String get descBtnKidsLock =>
      'قفل الشاشة بالكامل وفتحها بضغط مطوّل لحماية الأطفال.';

  @override
  String get descBtnZoomReset => 'إعادة تكبير الشاشة وموضع الصورة إلى 100%.';

  @override
  String get folderCreateNew => 'مجلد جديد';

  @override
  String get folderAddVideos => 'إضافة فيديوهات';

  @override
  String get folderAddVideosTitle => 'إضافة فيديوهات إلى المجلد';

  @override
  String folderAddSelectedCount(int count) {
    return 'إضافة ($count)';
  }

  @override
  String get folderCreatedSuccess => 'تم إنشاء المجلد';

  @override
  String get folderEmptyAddHint =>
      'أضف فيديوهات من مكتبة جهازك لتنظيمها داخل هذا المجلد.';

  @override
  String get folderNoMovableVideos =>
      'لا توجد فيديوهات أخرى قابلة للنقل على هذا الجهاز.';

  @override
  String get toolsDescQuickOptions =>
      'اختصارات تشغيل إضافية غير مثبّتة في الشريط السفلي.';

  @override
  String get toolsDescAbRepeat => 'تكرار أي مشهد تلقائيًا بين نقطتين A و B.';

  @override
  String get toolsDescSleepTimer =>
      'إيقاف التشغيل تلقائيًا بعد مدة محددة أو عند نهاية الفيديو.';

  @override
  String get toolsDescClipExport =>
      'حفظ مقطع فيديو MP4 قصير أو صورة متحركة GIF في المعرض.';

  @override
  String get toolsDescFlip =>
      'عكس اتجاه الفيديو أفقيًا أو رأسيًا للشروحات والتمارين.';

  @override
  String get toolsDescScreenshot =>
      'حفظ اللقطة الحالية من الفيديو بجودتها الأصلية الكاملة.';

  @override
  String get toolsDescStats => 'عرض الدقة والكوديك وHDR ومعدل الإطارات مباشرة.';

  @override
  String get folderViewFlat => 'قائمة';

  @override
  String get folderViewTree => 'شجري';

  @override
  String get folderPinned => 'مثبّت';

  @override
  String get folderPin => 'تثبيت في الأعلى';

  @override
  String get folderUnpin => 'إلغاء التثبيت';

  @override
  String get folderSettingsTitle => 'إعدادات وقواعد المجلد';

  @override
  String get folderTagLabel => 'تصنيف المجلد';

  @override
  String get folderTagGeneral => 'عام';

  @override
  String get folderTagSeries => 'مسلسل';

  @override
  String get folderTagCourse => 'كورس';

  @override
  String get folderTagMovies => 'أفلام';

  @override
  String get folderTagFamily => 'عائلي';

  @override
  String get folderTagClips => 'مقاطع';

  @override
  String get folderRename => 'تعديل اسم المجلد';

  @override
  String get folderRenamedSuccess => 'تم تعديل اسم المجلد';

  @override
  String get folderRenamedAlias => 'تم تحديث اسم العرض للمجلد';

  @override
  String get folderDelete => 'حذف المجلد';

  @override
  String get folderDeleteTitle => 'حذف المجلد؟';

  @override
  String folderDeleteSummary(int count, String size) {
    return 'سيتم حذف $count فيديو بحجم $size.';
  }

  @override
  String get folderDeleteEmptyOnly => 'إفراغ الفيديوهات فقط';

  @override
  String get folderDeleteAll => 'حذف المجلد بالكامل مع الملفات';

  @override
  String get folderDeleteAck => 'أؤكد رغبتي في حذف هذه الفيديوهات';

  @override
  String get folderDeletedSuccess => 'تم حذف المجلد';

  @override
  String get folderLockVault => 'قفل المجلد بالكامل داخل الخزنة';

  @override
  String get folderLockVaultHint =>
      'إخفاء هذا المجلد وكل فيديوهاته خلف رمز الخزنة';

  @override
  String get folderVaultLockedNotice => 'تم قفل المجلد في الخزنة الخاصة';

  @override
  String get folderVaultUnlockedNotice => 'تم فتح المجلد من الخزنة الخاصة';

  @override
  String get folderVaultPinRequired => 'اضبط رمز الخزنة الخاصة أولًا';

  @override
  String get folderPresetsTitle => 'قواعد التشغيل التلقائية';

  @override
  String get folderPresetDefaultSpeed => 'السرعة الافتراضية';

  @override
  String get folderPresetAppDefault => 'الافتراضي';

  @override
  String get folderPresetAutoSilence => 'تخطي الصمت تلقائيًا';

  @override
  String get folderPresetAudioLang => 'لغة الصوت المفضلة';

  @override
  String get folderPresetSubLang => 'لغة الترجمة المفضلة';

  @override
  String get folderPresetLangAuto => 'تلقائي';

  @override
  String get folderPresetLangArabic => 'العربية';

  @override
  String get folderPresetLangEnglish => 'الإنجليزية';

  @override
  String get folderPresetLangOff => 'إيقاف';

  @override
  String get folderTreeAll => 'كل المجلدات';

  @override
  String get folderDangerZone => 'إدارة المجلد';

  @override
  String get videoRename => 'إعادة تسمية';

  @override
  String get videoRenameTitle => 'إعادة تسمية الفيديو';

  @override
  String get videoRenamedSuccess => 'تم تعديل اسم الفيديو';

  @override
  String get videoRenamedAlias => 'تم حفظ اسم العرض (الملف الأصلي محمي)';

  @override
  String get videoResetAlias => 'استعادة';

  @override
  String get storageCleanerTitle => 'منظّف المساحة';

  @override
  String get storageCleanerSubtitle =>
      'المكررات وأكبر الملفات والمُشاهَدة بالكامل';

  @override
  String get storageCleanerTotalLibrary => 'حجم المكتبة';

  @override
  String get storageCleanerReclaimable => 'قابل للتوفير';

  @override
  String get storageCleanerTabDuplicates => 'المكررة';

  @override
  String get storageCleanerTabLargest => 'الأكبر حجمًا';

  @override
  String get storageCleanerTabWatched => 'المُشاهَدة';

  @override
  String get storageCleanerKeepBadge => 'الاحتفاظ';

  @override
  String storageCleanerFreeCta(String size, int count) {
    return 'توفير $size ($count)';
  }

  @override
  String get storageCleanerNoDuplicates =>
      'لا توجد فيديوهات مكررة — مساحتك نظيفة.';

  @override
  String get storageCleanerNoWatched => 'لا توجد فيديوهات مكتملة المشاهدة بعد.';

  @override
  String get storageCleanerNoVideos => 'لا توجد فيديوهات في المكتبة بعد.';

  @override
  String get storageCleanerConfirmTitle => 'حذف الفيديوهات المحددة؟';

  @override
  String storageCleanerConfirmMessage(int count, String size) {
    return 'هل تريد حذف $count فيديو محدد ($size) لتوفير المساحة؟';
  }

  @override
  String storageCleanerDone(String size, int count) {
    return 'تم توفير $size ($count فيديو)';
  }

  @override
  String get vaultLockedFoldersSection => 'مجلدات مقفولة';

  @override
  String get vaultUnlockFolder => 'فتح';

  @override
  String get vaultCurrentPin => 'الرمز الحالي (4 أرقام)';

  @override
  String get vaultNewPin => 'الرمز الجديد (4 أرقام)';

  @override
  String get vaultUnhideConfirmTitle => 'استعادة إلى المكتبة؟';

  @override
  String vaultUnhideConfirmBody(String title) {
    return 'هل تريد إعادة \"$title\" إلى المكتبة العامة؟';
  }

  @override
  String vaultUnlockFolderConfirmBody(String name) {
    return 'هل تريد فتح مجلد \"$name\" وإظهار فيديوهاته في المكتبة؟';
  }

  @override
  String get actionPlayAsAudio => 'تشغيل كصوت فقط';

  @override
  String get actionExtractAudio => 'استخراج الصوت (.m4a)';

  @override
  String get audioExtractingNotice => 'جارٍ استخراج المسار الصوتي...';

  @override
  String get audioExtractedSuccess => 'تم حفظ الصوت في مكتبتك';

  @override
  String get audioExtractFailed => 'تعذر استخراج المسار الصوتي';

  @override
  String get audioQueueTitle => 'قائمة التشغيل التالية';

  @override
  String get audioQueueEmpty => 'قائمة التشغيل فارغة';

  @override
  String get audioPlayNext => 'تشغيل التالي';

  @override
  String get audioAddToQueue => 'إضافة إلى القائمة';

  @override
  String get audioAddedToQueue => 'تمت الإضافة لقائمة الصوت';

  @override
  String get audioClearUpcoming => 'مسح القادم';

  @override
  String get audioRepeatOff => 'التكرار مغلق';

  @override
  String get audioRepeatAll => 'تكرار الكل';

  @override
  String get audioRepeatOne => 'تكرار المقطع';

  @override
  String get audioShuffleOn => 'عشوائي مفعّل';

  @override
  String get audioShuffleOff => 'عشوائي مغلق';

  @override
  String get audioSleepTimerTitle => 'مؤقت نوم الصوت';

  @override
  String get audioSleepOff => 'إيقاف';

  @override
  String get audioSleepEndOfTrack => 'نهاية المقطع';

  @override
  String get audioBookmarksTitle => 'علامات الصوت';

  @override
  String get audioBookmarkAdd => 'حفظ اللحظة الحالية';

  @override
  String get audioBookmarksEmpty => 'لا توجد علامات محفوظة لهذا المقطع بعد';

  @override
  String get audioSkipSilence => 'تخطي الصمت';

  @override
  String get audioPlayingVideoNotice => 'جارٍ تشغيل الفيديو كصوت فقط';

  @override
  String get externalStorageTitle => 'فلاشة USB وكارت الذاكرة';

  @override
  String get externalStorageSubtitle => 'تصفح وشغّل مباشرة بدون نسخ';

  @override
  String get externalStoragePickFiles => 'فتح من ملفات النظام / USB';

  @override
  String get externalStorageEmpty => 'لا توجد ملفات وسائط في هذا المجلد';

  @override
  String get externalStorageNoVolumes =>
      'لم يتم اكتشاف فلاشة USB أو كارت ذاكرة';

  @override
  String get externalStorageDirectBadge => 'تشغيل مباشر';

  @override
  String get widgetPreviewTitle => 'ويدجت متابعة المشاهدة';

  @override
  String get widgetPreviewSubtitle => 'أضف ويدجت OH Player من الشاشة الرئيسية';

  @override
  String get widgetPreviewEmpty => 'شغّل أي فيديو ليظهر في الويدجت';

  @override
  String get widgetSyncNow => 'تحديث الويدجت';

  @override
  String get widgetSyncedNotice => 'تم تحديث ويدجت الشاشة الرئيسية';

  @override
  String get watchStatsTitle => 'إحصائيات المشاهدة';

  @override
  String get watchStatsTotalTime => 'وقت المشاهدة الفعلي';

  @override
  String get watchStatsSubtitle =>
      'الوقت الحقيقي الذي قضيته في المشاهدة (بدون التخطي أو الإيقاف)';

  @override
  String get watchStatsCompleted => 'مكتمل';

  @override
  String get watchStatsTimeSaved => 'الوقت الموفّر';

  @override
  String get watchStatsLibraryCount => 'في المكتبة';

  @override
  String get watchStatsBreakdown => 'توزيع المكتبة';

  @override
  String get watchStatsTopFolders => 'أكثر المجلدات مشاهدة';

  @override
  String get watchStatsEmpty =>
      'ابدأ بمشاهدة الفيديوهات لعرض إحصائياتك المحلية';

  @override
  String get gestureMapTitle => 'دليل الإيماءات التفاعلي';

  @override
  String get gestureMapSubtitle => 'اضغط على أي منطقة لمعرفة وظيفتها';

  @override
  String get gestureZoneBrightness => 'السطوع';

  @override
  String get gestureZoneBrightnessDesc =>
      'اسحب لأعلى أو لأسفل على الجانب الأيسر لضبط إضاءة الشاشة بسلاسة.';

  @override
  String get gestureZoneVolume => 'الصوت والتضخيم';

  @override
  String get gestureZoneVolumeDesc =>
      'اسحب لأعلى أو لأسفل على الجانب الأيمن لضبط الصوت حتى 200%.';

  @override
  String get gestureZoneSeek => 'تقديم وتأخير دقيق';

  @override
  String get gestureZoneSeekDesc =>
      'اسحب أفقيًا في المنتصف للتنقل الدقيق مع معاينة الوقت مباشرة.';

  @override
  String get gestureZoneDoubleTap => 'نقر مزدوج للتخطي';

  @override
  String get gestureZoneDoubleTapDesc =>
      'انقر مرتين على اليمين للتقديم 10 ثوانٍ، أو على اليسار للترجيع 10 ثوانٍ.';

  @override
  String get gestureZoneHoldSpeed => 'ضغط مطوّل وتكبير';

  @override
  String get gestureZoneHoldSpeedDesc =>
      'اضغط مطوّلًا لتسريع مؤقت 2x، أو استخدم إصبعين للتكبير حتى 400%.';

  @override
  String get mediaInfoTitle => 'معلومات الملف';

  @override
  String get mediaInfoResolution => 'الدقة';

  @override
  String get mediaInfoAspectRatio => 'نسبة العرض';

  @override
  String get mediaInfoDuration => 'المدة';

  @override
  String get mediaInfoFileSize => 'حجم الملف';

  @override
  String get mediaInfoBitrate => 'معدل البت التقريبي';

  @override
  String get mediaInfoContainer => 'الصيغة';

  @override
  String get mediaInfoFolder => 'المجلد';

  @override
  String get mediaInfoProgress => 'تقدّم المشاهدة';

  @override
  String get mediaInfoSavedSpeed => 'السرعة المحفوظة';

  @override
  String get mediaInfoPath => 'مسار الملف';

  @override
  String get mediaInfoCopyPath => 'نسخ المسار';

  @override
  String get mediaInfoPathCopied => 'تم نسخ المسار';

  @override
  String smartHintDuplicatesTitle(String size) {
    return 'وفّر $size من الملفات المكررة';
  }

  @override
  String smartHintWatchedTitle(int count, String size) {
    return 'نظّف $count فيديو مكتمل ($size)';
  }

  @override
  String smartHintPresetTitle(String folder) {
    return 'اضبط سرعة افتراضية لمجلد $folder';
  }

  @override
  String get smartHintOpenCleaner => 'فتح المنظّف';

  @override
  String get smartHintConfigure => 'إعداد';

  @override
  String get whatsNewTitle => 'ما الجديد في OH Player';

  @override
  String whatsNewVersionBadge(Object version) {
    return 'الإصدار $version';
  }

  @override
  String get layoutTwoColumns => 'عمودان';

  @override
  String get layoutThreeColumns => '٣ أعمدة';

  @override
  String get layoutLibrary => 'المكتبة';

  @override
  String get whatsNewBtn => 'ما الجديد';

  @override
  String get whatsNewClose => 'رائع';

  @override
  String get folderActionAddToPlaylist => 'إضافة إلى قائمة التشغيل';

  @override
  String folderActionAddToPlaylistHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إضافة كل $count فيديو إلى قائمة تشغيل',
      many: 'إضافة كل $count فيديو إلى قائمة تشغيل',
      few: 'إضافة كل $count فيديوهات إلى قائمة تشغيل',
      two: 'إضافة الفيديوهين إلى قائمة تشغيل',
      one: 'إضافة فيديو واحد إلى قائمة تشغيل',
    );
    return '$_temp0';
  }

  @override
  String get folderEmptyNoVideosHint => 'هذا المجلد لا يحتوي على فيديوهات بعد';

  @override
  String get folderActionMove => 'نقل المجلد';

  @override
  String get folderActionMoveHint => 'نقل المجلد وفيديوهاته إلى موقع آخر';

  @override
  String get folderMoveToTitle => 'نقل المجلد إلى';

  @override
  String get folderMovedSuccess => 'تم نقل المجلد بنجاح';

  @override
  String get folderMoveInvalidDest => 'لا يمكن نقل المجلد إلى داخل نفسه';

  @override
  String get folderActionMoveToVault => 'نقل إلى الخزنة الخاصة';

  @override
  String get folderActionQuickPin => 'تثبيت';

  @override
  String get folderActionQuickUnpin => 'إلغاء التثبيت';

  @override
  String get folderActionQuickRename => 'تسمية';

  @override
  String get folderActionQuickSettings => 'إعدادات';

  @override
  String get gestureCustomizerTitle => 'تخصيص إيماءات المشغّل';

  @override
  String get gestureCustomizerHint =>
      'بدّل اليمين واليسار أو خصّص التكبير والسرعة والسطوع والصوت والمزيد';

  @override
  String get gestureSideLeft => 'الجانب الأيسر';

  @override
  String get gestureSideRight => 'الجانب الأيمن';

  @override
  String get gestureSwapSidesBtn => 'تبديل';

  @override
  String get gestureResetDefaultsBtn => 'استعادة الافتراضي';

  @override
  String get gestureActionZoom => 'التكبير والتصغير';

  @override
  String get gestureActionZoomDesc =>
      'اسحب لتكبير وتصغير الفيديو بسلاسة بين 100% و400%.';

  @override
  String get gestureActionSpeed => 'سرعة التشغيل';

  @override
  String get gestureActionSpeedDesc =>
      'اسحب لضبط سرعة التشغيل بسلاسة من 0.25x حتى 3.0x.';

  @override
  String get gestureActionOff => 'معطّل';

  @override
  String get gestureActionOffDesc =>
      'تجاهل السحب في هذه المنطقة لمنع اللمسات غير المقصودة.';

  @override
  String get gestureToggleDoubleTap => 'التقديم بالضغط المزدوج';

  @override
  String get gestureToggleLongPress => 'الضغط المطول للسرعة المضاعفة';

  @override
  String get gestureTogglePinchZoom => 'التكبير بأصبعين';

  @override
  String get gestureChooseActionHint => 'اختر الوظيفة لهذه المنطقة:';

  @override
  String get folderHiddenBadge => 'مخفي';

  @override
  String get folderDeleteEmptyFolderHint => 'حذف هذا المجلد الفارغ';

  @override
  String folderDeleteEmptyConfirmMsg(String name) {
    return 'هل تريد حذف المجلد الفارغ \"$name\"؟';
  }

  @override
  String get widgetAddToHome => 'إضافة للشاشة الرئيسية';

  @override
  String get widgetPinnedNotice => 'تم فتح نافذة إضافة الويدجت';

  @override
  String get widgetPinFallbackNotice =>
      'اضغط مطولاً على الشاشة الرئيسية ← الويدجت ← OH Player';

  @override
  String get widgetResumeCta => 'استئناف';

  @override
  String get widgetOpenLibraryCta => 'فتح المكتبة';

  @override
  String get widgetEmptyTitle => 'جاهز للمشاهدة';

  @override
  String widgetRemainingHours(int hours, int mins) {
    return 'متبقي $hours س $mins د';
  }

  @override
  String widgetRemainingMins(int mins) {
    return 'متبقي $mins د';
  }

  @override
  String widgetRemainingSecs(int secs) {
    return 'متبقي $secs ث';
  }

  @override
  String get widgetAlmostDone => 'شارف على الانتهاء';

  @override
  String pipRewindTooltip(int seconds) {
    return 'رجوع $seconds ث';
  }

  @override
  String pipForwardTooltip(int seconds) {
    return 'تقديم $seconds ث';
  }

  @override
  String get pipSpeedTooltip => 'تبديل السرعة';

  @override
  String get pipExpandTooltip => 'ملء الشاشة';

  @override
  String get pipCloseTooltip => 'إغلاق المشغّل المصغّر';

  @override
  String get pressBackAgainToExit => 'اضغط رجوع مرة أخرى للخروج';

  @override
  String get updateAvailableTitle => 'تحديث متاح';

  @override
  String get updateUrgentBadge => 'تحديث ضروري';

  @override
  String get updateRoutineBadge => 'ميزات جديدة';

  @override
  String get updateNowBtn => 'تحديث الآن';

  @override
  String get updateLaterBtn => 'لاحقاً';

  @override
  String get updateDownloadInstallBtn => 'تحميل وتثبيت';

  @override
  String get updateDownloadingLabel => 'جارٍ تحميل التحديث...';

  @override
  String get updateCancelDownloadBtn => 'إلغاء التحميل';

  @override
  String get updateInstallNowBtn => 'تثبيت التحديث';

  @override
  String get updatePermissionNeededTitle => 'السماح بتثبيت التحديثات';

  @override
  String get updatePermissionNeededMsg =>
      'فعّل خيار «تثبيت التطبيقات غير المعروفة» لـ OH Player لتثبيت التحديث الذي تم تحميله.';

  @override
  String get updateOpenPermissionSettingsBtn => 'فتح إذن التثبيت';

  @override
  String get updateCheckBtn => 'التحقق من التحديثات';

  @override
  String get updateCheckingLabel => 'جارٍ التحقق من تحديثات GitHub...';

  @override
  String updateUpToDateNotice(String version) {
    return 'أنت تستخدم أحدث إصدار (v$version)';
  }

  @override
  String get updateCheckFailedNotice =>
      'تعذّر التحقق من التحديثات. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.';

  @override
  String get updateDownloadFailedNotice => 'فشل تحميل التحديث. حاول مرة أخرى.';

  @override
  String updateVersionTransition(String current, String latest) {
    return 'v$current ← v$latest';
  }

  @override
  String updateApkVariantLabel(String variant) {
    return 'النسخة: $variant';
  }

  @override
  String get updatePrivacyNote =>
      'التحميل مباشر من GitHub (Elhendawy-1/OHPlayer) بدون إرسال أي بيانات شخصية أو ملفات.';

  @override
  String get audioPreviousTooltip => 'المقطع السابق';

  @override
  String get audioNextTooltip => 'المقطع التالي';

  @override
  String get audioCloseTooltip => 'إغلاق مشغّل الصوت';

  @override
  String get recycleBinTitle => 'سلة المحذوفات';

  @override
  String get recycleBinSubtitle =>
      'تبقى العناصر هنا لمدة 30 يومًا قبل الحذف النهائي التلقائي';

  @override
  String get recycleBinEmptyTitle => 'سلة المحذوفات فارغة';

  @override
  String get recycleBinEmptySubtitle =>
      'تُحفظ الفيديوهات والصوتيات والمجلدات المحذوفة هنا بأمان لمدة 30 يومًا.';

  @override
  String recycleBinRetentionDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'متبقي $days يوم',
      many: 'متبقي $days يومًا',
      few: 'متبقي $days أيام',
      two: 'متبقي يومان',
      one: 'متبقي يوم واحد',
      zero: 'ينتهي اليوم',
    );
    return '$_temp0';
  }

  @override
  String get recycleBinRestore => 'استعادة';

  @override
  String get recycleBinRestoreSelected => 'استعادة المحدد';

  @override
  String get recycleBinRestoreAll => 'استعادة الكل';

  @override
  String get recycleBinDeleteForever => 'حذف نهائي';

  @override
  String get recycleBinEmptyAction => 'إفراغ السلة';

  @override
  String get recycleBinDeleteConfirmTitle => 'حذف نهائي؟';

  @override
  String recycleBinDeleteConfirmBody(int count) {
    return 'هل تريد حذف $count عنصر نهائيًا؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String get recycleBinEmptyConfirmTitle => 'إفراغ سلة المحذوفات؟';

  @override
  String recycleBinEmptyConfirmBody(int count, String size) {
    return 'هل تريد مسح كل $count عنصر ($size) نهائيًا؟ لا يمكن التراجع عن هذا الإجراء.';
  }

  @override
  String recycleBinMovedNotice(int count) {
    return 'تم نقل $count عنصر إلى سلة المحذوفات';
  }

  @override
  String recycleBinRestoredNotice(int count) {
    return 'تمت استعادة $count عنصر';
  }

  @override
  String recycleBinDeletedNotice(int count) {
    return 'تم الحذف النهائي لـ $count عنصر';
  }

  @override
  String recycleBinOriginalLocation(String path) {
    return 'الموقع الأصلي: $path';
  }

  @override
  String get recycleBinTypeVideo => 'فيديو';

  @override
  String get recycleBinTypeAudio => 'صوت';

  @override
  String get recycleBinTypeFolder => 'مجلد';

  @override
  String get recycleBinParentRecreated => 'تمت إعادة إنشاء المجلد الأصلي';

  @override
  String get recycleBinExternalDisconnected =>
      'وحدة التخزين الخارجية الأصلية غير متصلة. أعد توصيلها أو اختر موقعًا آخر.';

  @override
  String get recycleBinPermissionExpired =>
      'انتهت صلاحية الوصول للمجلد. أعد منح الإذن للاستعادة هنا.';

  @override
  String get recycleBinRestoreToFallback => 'اختيار مجلد آخر';

  @override
  String recycleBinItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنصر',
      many: '$count عنصرًا',
      few: '$count عناصر',
      two: 'عنصران',
      one: 'عنصر واحد',
      zero: 'فارغة',
    );
    return '$_temp0';
  }

  @override
  String get extStorageTypeUsbFlash => 'فلاشة USB';

  @override
  String get extStorageTypeUsbOtg => 'USB OTG';

  @override
  String get extStorageTypeSdCard => 'بطاقة الذاكرة SD';

  @override
  String get extStorageTypeExternalDrive => 'قرص خارجي';

  @override
  String get extStorageTypeMtpPhone => 'هاتف متصل (MTP)';

  @override
  String extStorageSpaceSummary(String free, String total) {
    return '$free متاح من $total';
  }

  @override
  String get extStorageConnectBtn => 'توصيل وحدة تخزين / منح إذن مجلد';

  @override
  String get extStorageGrantedFolders => 'المجلدات المتصلة';

  @override
  String get extStorageRemoveGrant => 'فصل المجلد';

  @override
  String get extStorageMtpBannerTitle => 'تم اكتشاف جهاز MTP';

  @override
  String get extStorageMtpBannerBody =>
      'استخدم منتقي ملفات النظام لمنح صلاحية الوصول لمجلدات الهاتف المتصل أو تشغيل الملفات مباشرة.';

  @override
  String get extStorageDisconnectedBanner => 'تم فصل وحدة التخزين الخارجية';

  @override
  String get extStorageReconnectedBanner => 'تم توصيل وحدة التخزين الخارجية';

  @override
  String get extStoragePlaybackInterrupted =>
      'تم إيقاف التشغيل — فُصلت وحدة التخزين الخارجية.';

  @override
  String get extStorageRefresh => 'تحديث الوحدات';

  @override
  String get extStorageStreamingHint => 'تشغيل مباشر متدفق بدون نسخ للذاكرة';

  @override
  String get fileOpCopy => 'نسخ';

  @override
  String get fileOpCopyToFolderTitle => 'نسخ إلى مجلد';

  @override
  String fileOpCopiedSuccess(int count) {
    return 'تم نسخ $count عنصر';
  }

  @override
  String get fileOpCreateHere => 'مجلد جديد هنا';

  @override
  String get fileOpDeselectAll => 'إلغاء تحديد الكل';

  @override
  String get fileOpDoneSelection => 'تم';

  @override
  String get conflictDialogTitle => 'تعارض في الاسم';

  @override
  String conflictDialogBody(String name) {
    return 'الملف \"$name\" موجود بالفعل في المجلد الوجهة.';
  }

  @override
  String conflictDialogBatchBody(int count) {
    return 'يوجد $count عنصر بنفس الاسم بالفعل في المجلد الوجهة.';
  }

  @override
  String get conflictActionReplace => 'استبدال';

  @override
  String get conflictActionKeepBoth => 'الاحتفاظ بالاثنين';

  @override
  String get conflictActionSkip => 'تخطي';

  @override
  String get conflictApplyToAll => 'تطبيق على جميع التعارضات';

  @override
  String get sortFieldName => 'الاسم';

  @override
  String get sortFieldDateCreated => 'تاريخ الإنشاء';

  @override
  String get sortFieldDateModified => 'تاريخ التعديل';

  @override
  String get sortFieldDateAdded => 'تاريخ الإضافة';

  @override
  String get sortFieldSize => 'الحجم';

  @override
  String get sortFieldMediaType => 'نوع الملف';

  @override
  String get sortFieldDuration => 'المدة';

  @override
  String get sortFieldRecentlyPlayed => 'شوهد مؤخرًا';

  @override
  String get sortDirectionAsc => 'تصاعدي';

  @override
  String get sortDirectionDesc => 'تنازلي';

  @override
  String folderInfoMediaSummary(int videos, int audios, String size) {
    return '$videos فيديو · $audios صوت · $size';
  }

  @override
  String get folderInfoTitle => 'معلومات المجلد';

  @override
  String get foldersRecycleBinTile => 'سلة المحذوفات';

  @override
  String get actionShare => 'مشاركة';

  @override
  String actionShareSelected(int count) {
    return 'مشاركة ($count)';
  }

  @override
  String get shareFolderTitle => 'مشاركة المجلد';

  @override
  String get shareFolderMediaFiles => 'مشاركة ملفات الوسائط';

  @override
  String get shareFolderAsZip => 'مشاركة كملف مضغوط ZIP';

  @override
  String get shareCreatingZip => 'جارٍ إنشاء الملف المضغوط...';

  @override
  String get shareZipFailed => 'تعذّر إنشاء الملف المضغوط';

  @override
  String get shareEmptyFolderNotice =>
      'لا توجد ملفات وسائط في هذا المجلد لمشاركتها';

  @override
  String get shareFailedNotice => 'تعذّرت مشاركة العناصر المحددة';

  @override
  String incomingSharedMediaNotice(int count) {
    return 'تم فتح $count ملف مُشارك';
  }

  @override
  String get audioTabTracks => 'المقاطع';

  @override
  String get audioTabFolders => 'مجلدات الصوت';

  @override
  String get audioTabPlaylists => 'قوائم الصوت';

  @override
  String get audioManageFolders => 'إدارة مجلدات الصوت';

  @override
  String get audioFolderInclude => 'تضمين المجلد';

  @override
  String get audioFolderExclude => 'استبعاد المجلد';

  @override
  String get audioFolderIncludedBadge => 'مُضمّن';

  @override
  String get audioFolderExcludedBadge => 'مُستبعد';

  @override
  String get audioPlaylistCreate => 'قائمة صوتية جديدة';

  @override
  String get audioPlaylistRename => 'إعادة تسمية القائمة الصوتية';

  @override
  String get audioPlaylistDelete => 'حذف القائمة الصوتية';

  @override
  String get audioPlaylistAddBtn => 'إضافة لقائمة صوتية';

  @override
  String get audioPlaylistEmpty => 'لا توجد قوائم صوتية بعد';

  @override
  String get audioMinDurationTitle => 'إخفاء المقاطع الصوتية القصيرة';

  @override
  String audioMinDurationValue(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'أقل من $seconds ثانية',
      zero: 'إيقاف (عرض الكل)',
    );
    return '$_temp0';
  }

  @override
  String get audioLocalAlbumDefault => 'صوتيات محلية';

  @override
  String get audioVideoSourceLabel => 'صوت من فيديو';

  @override
  String get audioOpenContainingFolder => 'فتح المجلد المحتوي';

  @override
  String audioTracksCountPlural(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقطع',
      many: '$count مقطعًا',
      few: '$count مقاطع',
      two: 'مقطعان',
      one: 'مقطع واحد',
      zero: '0 مقاطع',
    );
    return '$_temp0';
  }

  @override
  String get collectionsTabFolders => 'المجلدات';

  @override
  String get collectionsTabPlaylists => 'قوائم التشغيل';

  @override
  String get collectionsTabSmart => 'القوائم الذكية';

  @override
  String get smartPlaylistRecentlyAdded => 'أُضيف مؤخرًا';

  @override
  String get smartPlaylistUnwatched => 'لم يُشاهد بعد';

  @override
  String get smartPlaylistContinueWatching => 'متابعة المشاهدة';

  @override
  String get smartPlaylistUltraHd4k => 'فائق الدقة 4K';

  @override
  String get smartPlaylistLongVideos => 'فيديوهات طويلة (+30 د)';

  @override
  String get playlistShuffleAll => 'تشغيل عشوائي';

  @override
  String get playlistDeleteConfirmTitle => 'حذف قائمة التشغيل؟';

  @override
  String playlistDeleteConfirmBody(String name) {
    return 'هل تريد حذف \"$name\"؟ لن يتم حذف ملفاتك الأصلية.';
  }

  @override
  String get playlistItemRemovedNotice => 'تمت الإزالة من القائمة';

  @override
  String get actionUndo => 'تراجع';

  @override
  String get clipExportSettingsTitle => 'إعدادات التصدير';

  @override
  String get clipExportFormatLabel => 'الصيغة';

  @override
  String get clipExportResolutionLabel => 'الدقة';

  @override
  String get clipExportResolutionOriginal => 'الأصلية';

  @override
  String get clipExportFpsLabel => 'معدل الإطارات';

  @override
  String get clipExportQualityLabel => 'الجودة';

  @override
  String get clipExportQualityLow => 'منخفضة';

  @override
  String get clipExportQualityMedium => 'متوسطة';

  @override
  String get clipExportQualityHigh => 'عالية';

  @override
  String get clipExportBitrateLabel => 'معدل البت';

  @override
  String get clipExportModeFastRemux => 'قص سريع (بدون إعادة ترميز)';

  @override
  String get clipExportModeTranscode => 'إعادة ترميز للتوافق الكامل';

  @override
  String clipExportProgressPercent(int percent) {
    return 'جارٍ التصدير $percent%';
  }

  @override
  String clipExportEtaRemaining(String time) {
    return 'متبقي ~$time';
  }

  @override
  String get clipExportCancelBtn => 'إلغاء التصدير';

  @override
  String get clipExportCancelledNotice => 'تم إلغاء التصدير';

  @override
  String get clipExportBackgroundNotice => 'يستمر التصدير بأمان في الخلفية';

  @override
  String get clipExportShareOutput => 'مشاركة المقطع';

  @override
  String get widgetMaxItemsTitle => 'عدد عناصر الويدجت';

  @override
  String widgetMaxItemsHint(int count) {
    return 'عرض حتى $count من أحدث الفيديوهات والصوتيات';
  }

  @override
  String get widgetMediaHistorySubtitle =>
      'تصفّح أحدث الفيديوهات والصوتيات مباشرة من الشاشة الرئيسية';

  @override
  String get widgetPrevItemTooltip => 'العنصر السابق';

  @override
  String get widgetNextItemTooltip => 'العنصر التالي';

  @override
  String get widgetAudioBadge => 'صوت';

  @override
  String get widgetVideoBadge => 'فيديو';

  @override
  String get autoCheckUpdatesTitle => 'فحص التحديثات تلقائيًا عند البدء';

  @override
  String get autoCheckUpdatesHint =>
      'أوقفه لتشغيل أوفلاين صارم 100% (يبقى الفحص اليدوي متاحًا)';

  @override
  String watchStatsUnitHours(int hours) {
    return '$hours س';
  }

  @override
  String watchStatsUnitMins(int mins) {
    return '$mins د';
  }

  @override
  String watchStatsUnitSecs(int secs) {
    return '$secs ث';
  }

  @override
  String get quickProfilesTitle => 'ملفات الإعداد السريع';

  @override
  String get quickProfilesSubtitle => 'طبّق إعدادات تشغيل جاهزة بلمسة واحدة';

  @override
  String get quickProfileDefault => 'افتراضي';

  @override
  String get quickProfileStudy => 'دراسة';

  @override
  String get quickProfileNight => 'ليلي';

  @override
  String quickProfileAppliedNotice(String profile) {
    return 'تم تطبيق وضع $profile';
  }

  @override
  String get courseProgressTitle => 'تقدّم الكورس';

  @override
  String courseProgressRemainingAtSpeed(String time, String speed) {
    return 'متبقي $time بسرعة $speed';
  }

  @override
  String get universalSearchHint =>
      'ابحث في الفيديوهات، الصوتيات، المجلدات، القوائم، الترجمة...';

  @override
  String get universalSearchPrompt =>
      'بحث فوري أوفلاين في كامل مكتبتك بما في ذلك الصوتيات والعلامات ونصوص الترجمة';

  @override
  String get universalSearchNoResults => 'لا توجد نتائج مطابقة';

  @override
  String get universalSearchAudioBadge => 'صوت';

  @override
  String get skipSilenceSensitivityLabel => 'الحساسية';

  @override
  String get skipSilenceSensitivityLow => 'منخفضة';

  @override
  String get skipSilenceSensitivityBalanced => 'متوازنة';

  @override
  String get skipSilenceSensitivityHigh => 'عالية';

  @override
  String get skipSilenceMinDurationLabel => 'الحد الأدنى لمدة الصمت';

  @override
  String get skipSilenceRetainedPauseLabel => 'الوقفة الطبيعية المحفوظة';

  @override
  String get skipSilenceSpeechPaddingLabel => 'هامش الكلام';

  @override
  String get skipSilenceMusicAwareTitle => 'حماية الموسيقى والخلفيات';

  @override
  String get skipSilenceMusicAwareHint =>
      'يمنع تخطي المقاطع الموسيقية أو الخلفيات الهادئة';

  @override
  String get skipSilenceResetBtn => 'استعادة افتراضيات تخطي الصمت';

  @override
  String get tasksCenterTitle => 'المهام في الخلفية';

  @override
  String get tasksActiveTab => 'النشطة';

  @override
  String get tasksCompletedTab => 'المكتملة';

  @override
  String get tasksClearCompleted => 'مسح المكتملة';

  @override
  String get tasksEmptyTitle => 'لا توجد مهام في الخلفية';

  @override
  String get tasksEmptySubtitle =>
      'ستظهر عمليات التصدير والتحويل والتنزيل هنا.';

  @override
  String get taskStatusQueued => 'في الانتظار';

  @override
  String get taskStatusPreparing => 'جارٍ التجهيز';

  @override
  String get taskStatusRunning => 'قيد التشغيل';

  @override
  String get taskStatusPaused => 'متوقف مؤقتًا';

  @override
  String get taskStatusCompleted => 'مكتمل';

  @override
  String get taskStatusFailed => 'فشل';

  @override
  String get taskStatusCancelled => 'ملغى';

  @override
  String get taskActionPause => 'إيقاف مؤقت';

  @override
  String get taskActionResume => 'استئناف';

  @override
  String get taskActionCancel => 'إلغاء';

  @override
  String get taskActionRetry => 'إعادة المحاولة';

  @override
  String get taskActionDismiss => 'إخفاء';

  @override
  String get updateDownloadPause => 'إيقاف مؤقت';

  @override
  String get updateDownloadResume => 'استئناف';

  @override
  String get updateDownloadSpeed => 'السرعة';

  @override
  String get updateDownloadEta => 'الوقت المتبقي';

  @override
  String get updateStorageRequired => 'المساحة المطلوبة';

  @override
  String get updateDownloadBackgroundHint => 'يستمر التنزيل بأمان في الخلفية';

  @override
  String get updateDownloadInBrowserBtn => 'تنزيل عبر المتصفح';

  @override
  String get updateDownloadInBrowserHint => 'يفتح رابط GitHub الرسمي في متصفحك';

  @override
  String get updateBrowserOpenFailedNotice =>
      'تعذّر فتح المتصفح. جرّب التنزيل داخل التطبيق.';

  @override
  String get updateInsufficientStorageNotice =>
      'لا توجد مساحة تخزين كافية لتنزيل هذا التحديث.';

  @override
  String get updateVerificationFailedNotice =>
      'فشل التحقق من سلامة التحديث. أعد المحاولة أو نزّله عبر المتصفح.';

  @override
  String get themeModeTitle => 'نمط المظهر';

  @override
  String get themeModeSystem => 'النظام';

  @override
  String get themeModeLight => 'فاتح';

  @override
  String get themeModeDark => 'داكن استوديو';

  @override
  String get themeModeAmoled => 'أسود AMOLED';

  @override
  String get themeCustomAccent => 'لون مخصص';

  @override
  String get themeDynamicColor => 'ألوان ديناميكية';

  @override
  String get themeHighContrast => 'تباين عالٍ';

  @override
  String get themeResetBtn => 'استعادة افتراضيات المظهر';

  @override
  String get layoutCustomizationTitle => 'التخطيط والمكتبة';

  @override
  String get layoutViewModeGrid => 'عرض شبكي';

  @override
  String get layoutViewModeList => 'عرض قائمة';

  @override
  String get layoutGridColumns => 'أعمدة الشبكة';

  @override
  String get layoutDensityTitle => 'الكثافة';

  @override
  String get layoutDensityComfortable => 'مريح';

  @override
  String get layoutDensityCompact => 'مضغوط';

  @override
  String get layoutThumbnailSize => 'حجم الصور المصغّرة';

  @override
  String get layoutThumbSmall => 'صغير';

  @override
  String get layoutThumbMedium => 'متوسط';

  @override
  String get layoutThumbLarge => 'كبير';

  @override
  String get layoutMetadataTitle => 'معلومات البطاقة';

  @override
  String get layoutDefaultTab => 'التبويب الافتراضي';

  @override
  String get layoutNavBarStyle => 'نمط شريط التنقل';

  @override
  String get layoutNavFloating => 'كبسولة عائمة';

  @override
  String get layoutNavDocked => 'شريط ثابت';

  @override
  String get layoutResetBtn => 'استعادة افتراضيات التخطيط';

  @override
  String get audioPlayerTitle => 'يعمل الآن';

  @override
  String get audioPlayerLyrics => 'كلمات';

  @override
  String get audioPlayerQueue => 'القائمة';

  @override
  String get audioPlayerShuffle => 'عشوائي';

  @override
  String get audioPlayerRepeat => 'تكرار';

  @override
  String get trashModeNative => 'سلة النظام';

  @override
  String get trashModeAppStaged => 'سلة التطبيق';

  @override
  String get trashModePermanent => 'حذف نهائي';

  @override
  String get settingsCatAppearance => 'المظهر والتخطيط';

  @override
  String get settingsCatPlayback => 'التشغيل والتحكم';

  @override
  String get settingsCatAudio => 'الصوت وتخطي الصمت';

  @override
  String get settingsCatLibrary => 'المكتبة والتخزين';

  @override
  String get settingsCatIntelligence => 'الترجمة وتحويل الكلام';

  @override
  String get settingsCatSystem => 'المهام والخصوصية والتحديثات';

  @override
  String get clipExportFormatGif => 'GIF متحرك';

  @override
  String get clipExportFormatMp4 => 'فيديو MP4';

  @override
  String get clipExportQuality => 'الجودة';

  @override
  String get clipExportFps => 'معدل الإطارات';

  @override
  String get clipExportStartBtn => 'بدء التصدير';

  @override
  String get clipExportBurnSubs => 'دمج الترجمة';

  @override
  String get settingsSectionAppearanceLayout => 'المظهر والتخطيط';

  @override
  String get settingsSectionPlaybackVideo => 'التشغيل والفيديو';

  @override
  String get settingsSectionAudioSkipSilence => 'الصوت وتخطي الصمت';

  @override
  String get settingsSectionMediaLibraryStorage => 'المكتبة والتخزين';

  @override
  String get settingsSectionSystemUpdates => 'النظام والتحديثات';

  @override
  String get settingsSectionStatsDiagnostics => 'الإحصائيات والتشخيص';

  @override
  String get settingsSectionAbout => 'حول التطبيق';

  @override
  String get skipSilenceSettingsTitle => 'إعدادات تخطي الصمت';

  @override
  String get tasksRecentTab => 'الأخيرة';

  @override
  String get tasksOpenOutput => 'فتح الملف';

  @override
  String get appearanceDynamicColorHint => 'تكييف اللون مع خلفية النظام';

  @override
  String get appearanceHighContrastHint =>
      'زيادة تباين الحدود والنصوص في جميع الشاشات';

  @override
  String wcagContrastBadge(String ratio) {
    return 'WCAG $ratio:1';
  }

  @override
  String get colorHueLabel => 'تدرج اللون';

  @override
  String get colorSaturationLabel => 'التشبع';

  @override
  String get colorLightnessLabel => 'الإضاءة';

  @override
  String get colorHexLabel => 'كود Hex';

  @override
  String get layoutDensitySpacious => 'واسع';

  @override
  String get layoutDefaultLibraryView => 'العرض الافتراضي للمكتبة';

  @override
  String get layoutMetaDuration => 'المدة';

  @override
  String get layoutMetaSize => 'حجم الملف';

  @override
  String get layoutMetaResolution => 'الدقة';

  @override
  String get layoutMetaFolder => 'اسم المجلد';

  @override
  String get resetToDefaultsBtn => 'استعادة الافتراضي';

  @override
  String get resetToDefaultsConfirmTitle => 'استعادة الإعدادات الافتراضية؟';

  @override
  String get resetToDefaultsConfirmBody =>
      'سيتم إعادة ضبط إعدادات هذا القسم إلى القيم الافتراضية.';

  @override
  String get skipSilenceEnableTitle => 'تفعيل تخطي الصمت';

  @override
  String get skipSilenceSensitivityConservative => 'متحفظ';

  @override
  String get skipSilenceSensitivityAggressive => 'قوي';

  @override
  String get skipSilenceRetainedNaturalPause => 'الوقفة الطبيعية المحفوظة';

  @override
  String get skipSilenceSpeechPreservationPadding => 'هامش حماية الكلام';

  @override
  String get skipSilenceRestoreDefaultsBtn => 'استعادة الافتراضيات';

  @override
  String get settingsHelp => 'المساعدة والاختصارات';

  @override
  String get settingsGuideHint => 'تعرّف على أدوات التشغيل';

  @override
  String get settingsGestureHint => 'التقديم والصوت والسطوع';

  @override
  String get settingsTasks => 'المهام في الخلفية';

  @override
  String get settingsTasksHint => 'التصدير والتحديثات';

  @override
  String get settingsAppearanceTitle => 'المظهر واللون والتخطيط';

  @override
  String get audioQueuesTitle => 'قوائم انتظار الصوت';

  @override
  String get audioManageQueues => 'إدارة القوائم';

  @override
  String get audioNewQueue => 'قائمة جديدة';

  @override
  String get audioQueueNameHint => 'اسم القائمة';

  @override
  String get audioQueueSwitch => 'تبديل';

  @override
  String get audioQueueRename => 'إعادة تسمية';

  @override
  String get audioQueueMergeInto => 'دمج في...';

  @override
  String get audioQueueReplaceWith => 'استبدال بـ...';

  @override
  String get audioQueueDelete => 'حذف';

  @override
  String get audioQueueDeleteConfirmTitle => 'حذف القائمة؟';

  @override
  String audioQueueDeleteConfirmBody(String name) {
    return 'هل تريد حذف القائمة \"$name\"؟';
  }

  @override
  String get audioQueueLimitReached => 'تم الوصول للحد الأقصى (20/20 قائمة)';

  @override
  String audioQueueCountBadge(int count, int max) {
    return '$count/$max';
  }

  @override
  String get audioQueueActiveBadge => 'نشطة';

  @override
  String get audioQueueEmptyTracks => 'لا توجد مقاطع في هذه القائمة';

  @override
  String audioQueueLastPlayedAt(String title, String position) {
    return 'آخر تشغيل: $title · $position';
  }

  @override
  String get audioQueueMergeTargetTitle => 'دمج في قائمة';

  @override
  String get audioQueueReplaceTargetTitle => 'استبدال بقائمة';

  @override
  String audioQueueMergedNotice(String name) {
    return 'تم الدمج في \"$name\"';
  }

  @override
  String audioQueueReplacedNotice(String name) {
    return 'تم استبدال \"$name\"';
  }

  @override
  String audioQueueCreatedNotice(String name) {
    return 'تم إنشاء القائمة \"$name\"';
  }

  @override
  String get audioQueueNoOtherQueues => 'أنشئ قائمة أخرى أولًا';

  @override
  String get audioTuneTitle => 'ضبط الصوت ومعادلة المستوى';

  @override
  String get audioTransitionSectionTitle => 'التشغيل المتصل والتلاشي المتداخل';

  @override
  String get audioGaplessTitle => 'تشغيل بدون فجوات (Gapless)';

  @override
  String get audioGaplessHint => 'انتقال سلس بدون صمت بين المقاطع المتتالية';

  @override
  String get audioCrossfadeTitle => 'مدة التلاشي المتداخل (Crossfade)';

  @override
  String get audioCrossfadeHint =>
      'مزج نهاية المقطع بسلاسة مع بداية المقطع التالي';

  @override
  String get audioCrossfadeOff => 'إيقاف';

  @override
  String audioCrossfadeSeconds(int seconds) {
    return '$seconds ث';
  }

  @override
  String get audioAbRepeatTitle => 'تكرار A–B';

  @override
  String get audioAbSetA => 'تحديد A';

  @override
  String get audioAbSetB => 'تحديد B';

  @override
  String get audioAbClear => 'مسح A–B';

  @override
  String audioAbBadgeRange(String start, String end) {
    return 'A $start ← B $end';
  }

  @override
  String get audioSleepCustomDuration => 'مدة مخصصة';

  @override
  String get audioSleepHoursLabel => 'ساعات';

  @override
  String get audioSleepMinutesLabel => 'دقائق';

  @override
  String get audioSleepAfterTracks => 'إيقاف بعد عدد مقاطع';

  @override
  String get audioSleepTracksLabel => 'مقاطع';

  @override
  String audioSleepTrackCountUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقطع',
      many: '$count مقطعًا',
      few: '$count مقاطع',
      two: 'مقطعان',
      one: 'مقطع واحد',
    );
    return '$_temp0';
  }

  @override
  String get audioSleepWhenTimerEnds => 'عند انتهاء المؤقت';

  @override
  String get audioSleepActionPause => 'إيقاف مؤقت للتشغيل';

  @override
  String get audioSleepActionStopService => 'إيقاف وإغلاق خدمة الصوت';

  @override
  String audioSleepRemainingLabel(String value) {
    return 'المتبقي: $value';
  }

  @override
  String get audioSpeedPitchTitle => 'السرعة والطبقة وسرعة المجلد';

  @override
  String get audioSpeedLabel => 'سرعة التشغيل';

  @override
  String get audioPitchLabel => 'طبقة الصوت (Pitch)';

  @override
  String audioPitchSemitones(String semitones) {
    return '$semitones نصف نغمة';
  }

  @override
  String get audioPitchReset => 'إعادة ضبط 1.0x';

  @override
  String get audioFolderSpeedSectionTitle => 'سرعة المجلد';

  @override
  String audioFolderSpeedSave(String folder) {
    return 'حفظ السرعة لمجلد \"$folder\"';
  }

  @override
  String get audioFolderSpeedClear => 'مسح سرعة المجلد';

  @override
  String get audioFolderSpeedActiveBadge => 'سرعة المجلد';

  @override
  String get audioFolderSpeedSetBtn => 'سرعة المجلد';

  @override
  String audioFolderSpeedDialogTitle(String folder) {
    return 'سرعة مجلد \"$folder\"';
  }

  @override
  String get audioFolderSpeedDefaultOption => 'افتراضي التطبيق';

  @override
  String get audioDefaultSpeedTitle => 'سرعة الصوت الافتراضية';

  @override
  String get audioDefaultSpeedHint =>
      'تُطبّق عند عدم وجود سرعة مخصصة للمجلد أو المقطع';

  @override
  String get audioNormalizationTitle => 'معادلة مستوى الصوت (ReplayGain)';

  @override
  String get audioNormalizationHint =>
      'توحيد مستوى الصوت بين المقاطع الهادئة والمرتفعة';

  @override
  String get audioNormModeOff => 'إيقاف';

  @override
  String get audioNormModeTrack => 'المقطع';

  @override
  String get audioNormModeAlbum => 'الألبوم';

  @override
  String get audioReplayGainPreamp => 'تضخيم ReplayGain المسبق';

  @override
  String get audioReplayGainFallback => 'كسب احتياطي (بدون وسوم)';

  @override
  String get audioAutoAnalyzeLoudness => 'تحليل مستوى الصوت تلقائيًا';

  @override
  String get audioAutoAnalyzeLoudnessHint =>
      'قياس متوسط جهارة الصوت تلقائيًا عند غياب وسوم ReplayGain';

  @override
  String get audioPreventClipping => 'منع التشويه (Clipping)';

  @override
  String get audioPreventClippingHint =>
      'تقييد الكسب لتجنب التشويه عند القمم الصوتية العالية';

  @override
  String get audioNormBadgeOff => 'المعادلة: إيقاف';

  @override
  String get audioNormBadgeAnalyzing => 'جارٍ تحليل مستوى الصوت...';

  @override
  String audioNormBadgeReplayGain(String gain) {
    return 'ReplayGain $gain';
  }

  @override
  String get watchStatsTabVideo => 'إحصائيات الفيديو';

  @override
  String get watchStatsTabAudio => 'إحصائيات الصوت';

  @override
  String get audioStatsTitle => 'إحصائيات الاستماع للصوت';

  @override
  String get audioStatsTotalTime => 'وقت الاستماع الفعلي';

  @override
  String get audioStatsSubtitle =>
      'وقت التشغيل الفعلي للصوت (باستثناء الإيقاف والتقديم)';

  @override
  String get audioStatsPlayCount => 'مرات التشغيل';

  @override
  String audioStatsPlaysUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مرة',
      few: '$count مرات',
      two: 'مرتان',
      one: 'مرة واحدة',
      zero: '0 تشغيل',
    );
    return '$_temp0';
  }

  @override
  String get audioStatsTracksPlayed => 'المقاطع المُشغّلة';

  @override
  String get audioStatsTopTracks => 'الأكثر استماعاً';

  @override
  String get audioStatsTopFolders => 'أكثر المجلدات استماعاً';

  @override
  String get audioStatsFilterWeek => 'أسبوع';

  @override
  String get audioStatsFilterMonth => 'شهر';

  @override
  String get audioStatsFilterYear => 'سنة';

  @override
  String get audioStatsFilterAll => 'الكل';

  @override
  String get audioStatsExportCsv => 'تصدير CSV';

  @override
  String get audioStatsExportSuccess => 'تم تصدير إحصائيات الصوت بصيغة CSV';

  @override
  String get audioStatsExportFailed => 'تعذر تصدير إحصائيات الصوت';

  @override
  String get audioStatsEmpty =>
      'استمع إلى المقاطع الصوتية لبناء إحصائياتك المحلية';

  @override
  String audioStatsHoursSuffix(String hours) {
    return '$hours س';
  }

  @override
  String get audioFavoriteAdd => 'إضافة إلى المفضلة';

  @override
  String get audioFavoriteRemove => 'إزالة من المفضلة';

  @override
  String get audioFavoritesEmpty =>
      'لا توجد مقاطع مفضلة بعد. اضغط على أيقونة القلب بجانب أي مقطع لإضافته هنا.';

  @override
  String get audioFavoritesCategoryEmpty =>
      'لا توجد مقاطع مفضلة في هذا التصنيف بعد.';

  @override
  String get audioFavoritesAllChip => 'الكل';

  @override
  String get audioFavoritesManageCategories => 'إدارة التصنيفات';

  @override
  String get audioFavoritesNewCategory => 'تصنيف جديد';

  @override
  String updateAvailableToast(String version) {
    return 'يتوفر تحديث جديد v$version';
  }

  @override
  String get audioTabArtists => 'الفنانون';

  @override
  String get audioTabAlbums => 'الألبومات';

  @override
  String get audioTabGenres => 'الأنواع';

  @override
  String get audioTabFavorites => 'المفضلة';

  @override
  String get audioSplitArtistsTitle => 'فصل أسماء الفنانين المتعددين';

  @override
  String get audioSplitArtistsSubtitle =>
      'عرض الفنانين المشاركين بشكل منفصل في تبويب الفنانين';

  @override
  String get audioArtistDelimitersLabel => 'فواصل أسماء الفنانين';

  @override
  String get audioIgnoreArticlesTitle => 'تجاهل أدوات التعريف عند الفرز';

  @override
  String get audioIgnoreArticlesSubtitle =>
      'الفرز مع تجاهل \"ال\" و\"The\" و\"A\" و\"An\" في بداية الاسم';

  @override
  String get audioTagBrowseEmpty => 'لا توجد عناصر مطابقة';

  @override
  String audioArtistsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فنان',
      many: '$count فنانًا',
      few: '$count فنانين',
      two: 'فنانان',
      one: 'فنان واحد',
      zero: '0 فنان',
    );
    return '$_temp0';
  }

  @override
  String audioAlbumsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ألبوم',
      many: '$count ألبومًا',
      few: '$count ألبومات',
      two: 'ألبومان',
      one: 'ألبوم واحد',
      zero: '0 ألبوم',
    );
    return '$_temp0';
  }

  @override
  String audioGenresCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نوع',
      many: '$count نوعًا',
      few: '$count أنواع',
      two: 'نوعان',
      one: 'نوع واحد',
      zero: '0 نوع',
    );
    return '$_temp0';
  }

  @override
  String audioTracksCountSimple(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مقطع',
      many: '$count مقطعًا',
      few: '$count مقاطع',
      two: 'مقطعان',
      one: 'مقطع واحد',
      zero: '0 مقطع',
    );
    return '$_temp0';
  }

  @override
  String get audioAutoPlaylistsSection => 'قوائم تلقائية';

  @override
  String get audioSmartMostPlayed => 'الأكثر استماعًا';

  @override
  String get audioSmartRecentlyPlayed => 'تم تشغيله مؤخرًا';

  @override
  String get audioSmartRecentlyAdded => 'المضاف حديثًا';

  @override
  String get audioSmartNeverPlayed => 'لم يُشغّل من قبل';

  @override
  String get audioSmartSaveAsPlaylist => 'حفظ كقائمة تشغيل';

  @override
  String audioSmartSavedNotice(String name) {
    return 'تم حفظ \"$name\" في قوائم الصوت';
  }

  @override
  String get audioSmartEmptyState =>
      'لا توجد مقاطع مطابقة لهذه القائمة الذكية بعد';

  @override
  String get audioLyricsTitle => 'الكلمات';

  @override
  String get audioLyricsSyncedBadge => 'متزامنة .lrc';

  @override
  String get audioLyricsPlainBadge => 'نص عادي';

  @override
  String get audioLyricsEmpty =>
      'لم يتم العثور على كلمات لهذا المقطع. اضغط تحرير لإضافة الكلمات أو مزامنتها.';

  @override
  String get audioLyricsEditAction => 'تحرير الكلمات';

  @override
  String get audioLyricsSaveAction => 'حفظ';

  @override
  String get audioLyricsExportLrc => 'تصدير .lrc';

  @override
  String get audioLyricsSavedNotice => 'تم حفظ الكلمات';

  @override
  String get audioLyricsStampNow => 'ختم الوقت الآن';

  @override
  String audioLyricsOffsetLabel(String offset) {
    return 'الإزاحة: $offset';
  }

  @override
  String get audioLyricsAbSelectMode => 'تكرار الأسطر A–B';

  @override
  String get audioLyricsAbPickStart => 'اختر سطر البداية (A)';

  @override
  String get audioLyricsAbPickEnd => 'اختر سطر النهاية (B)';

  @override
  String audioLyricsAbActiveLines(int start, int end) {
    return 'تكرار الأسطر $start–$end';
  }

  @override
  String get audioLyricsAbClear => 'مسح A–B';

  @override
  String get audioLyricsTapToSeekHint => 'اضغط على أي سطر للانتقال إليه';

  @override
  String get mediaActionEditTags => 'تعديل الوسوم';

  @override
  String get mediaActionCutAudio => 'قص الصوت';

  @override
  String get mediaActionViewCover => 'عرض الغلاف';

  @override
  String get mediaActionPinShortcut => 'تثبيت اختصار على الشاشة الرئيسية';

  @override
  String get audioTagEditorTitle => 'تعديل وسوم الصوت';

  @override
  String audioTagBatchTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعديل الوسوم ($count مقطع)',
      many: 'تعديل الوسوم ($count مقطعًا)',
      few: 'تعديل الوسوم ($count مقاطع)',
      two: 'تعديل الوسوم (مقطعان)',
      one: 'تعديل الوسوم (مقطع واحد)',
    );
    return '$_temp0';
  }

  @override
  String get audioTagKeepExisting => 'الإبقاء على القيمة الحالية';

  @override
  String get audioTagFieldTitle => 'العنوان';

  @override
  String get audioTagFieldArtist => 'الفنان';

  @override
  String get audioTagFieldAlbum => 'الألبوم';

  @override
  String get audioTagFieldAlbumArtist => 'فنان الألبوم';

  @override
  String get audioTagFieldGenre => 'النوع';

  @override
  String get audioTagFieldYear => 'السنة';

  @override
  String get audioTagFieldTrackNo => 'رقم المقطع';

  @override
  String get audioTagFieldComment => 'ملاحظة';

  @override
  String get audioTagChangeCover => 'تغيير الغلاف';

  @override
  String get audioTagRemoveCover => 'إزالة الغلاف';

  @override
  String get audioTagSaveSuccessFile => 'تم حفظ الوسوم داخل الملف الصوتي';

  @override
  String get audioTagSaveSuccessLibrary => 'تم تحديث الوسوم في المكتبة';

  @override
  String get audioCoverViewerTitle => 'غلاف الألبوم';

  @override
  String get audioCoverSaveGallery => 'حفظ في المعرض';

  @override
  String get audioCoverSavedGallery => 'تم حفظ الغلاف في المعرض';

  @override
  String get audioCoverNoArtwork => 'لا يوجد غلاف مضمّن لهذا المقطع';

  @override
  String get audioCutterTitle => 'قص الصوت';

  @override
  String get audioCutterStartLabel => 'البداية';

  @override
  String get audioCutterEndLabel => 'النهاية';

  @override
  String get audioCutterSelectedDuration => 'المدة المحددة';

  @override
  String get audioCutterPreviewSelection => 'معاينة التحديد';

  @override
  String get audioCutterStopPreview => 'إيقاف المعاينة';

  @override
  String get audioCutterFadeIn => 'تلاشي الدخول';

  @override
  String get audioCutterFadeOut => 'تلاشي الخروج';

  @override
  String get audioCutterFormatLabel => 'صيغة التصدير';

  @override
  String get audioCutterOutputName => 'اسم الملف الناتج';

  @override
  String get audioCutterExportAction => 'تصدير المقطع';

  @override
  String get audioCutterExporting => 'جارٍ تصدير المقطع الصوتي...';

  @override
  String audioCutterExportSuccess(String path) {
    return 'تم حفظ المقطع في $path';
  }

  @override
  String get audioCutterExportFailed => 'تعذر تصدير المقطع الصوتي';

  @override
  String get audioCutterInvalidRange =>
      'يجب أن لا تقل مدة التحديد عن 0.5 ثانية';

  @override
  String get audioFoldersFlatView => 'عرض مسطح';

  @override
  String get audioFoldersTreeView => 'عرض هرمي';

  @override
  String get audioFolderRenameTitle => 'إعادة تسمية مجلد الصوت';

  @override
  String get audioFolderRenameHint => 'اسم المجلد';

  @override
  String audioFolderRenamedSuccess(String name) {
    return 'تمت إعادة تسمية المجلد إلى \"$name\"';
  }

  @override
  String audioFolderSubfoldersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مجلد فرعي',
      many: '$count مجلدًا فرعيًا',
      few: '$count مجلدات فرعية',
      two: 'مجلدان فرعيان',
      one: 'مجلد فرعي واحد',
      zero: '0 مجلد',
    );
    return '$_temp0';
  }

  @override
  String get audioCustomizeTabsTitle => 'تخصيص قسم الصوت';

  @override
  String get audioCustomizeTabsSubtitle =>
      'رتّب أو أخفِ التبويبات وقواعد الوسوم وأزرار الإشعارات';

  @override
  String get audioCustomizeTabsReset => 'استعادة الافتراضي';

  @override
  String get audioCustomizeTabsMinOneError =>
      'يجب إبقاء تبويب واحد على الأقل ظاهرًا';

  @override
  String get audioCustomizeNotificationTitle => 'إشعار الوسائط وشاشة القفل';

  @override
  String get audioNotifShowFavorite => 'إظهار زر المفضلة';

  @override
  String get audioNotifShowShuffle => 'إظهار زر التشغيل العشوائي';

  @override
  String get audioNotifShowRepeat => 'إظهار زر التكرار';

  @override
  String get selectionInvert => 'عكس التحديد';

  @override
  String audioShortcutPinned(String label) {
    return 'تم تثبيت الاختصار \"$label\" على الشاشة الرئيسية';
  }

  @override
  String get audioShortcutUnsupported =>
      'تثبيت الاختصارات غير مدعوم في واجهة هذا الجهاز';

  @override
  String get actionOpenWith => 'فتح بواسطة...';

  @override
  String recycleBinDeletePrompt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نقل $count عنصر إلى سلة المحذوفات؟',
      many: 'نقل $count عنصرًا إلى سلة المحذوفات؟',
      few: 'نقل $count عناصر إلى سلة المحذوفات؟',
      two: 'نقل عنصرين إلى سلة المحذوفات؟',
      one: 'نقل عنصر واحد إلى سلة المحذوفات؟',
    );
    return '$_temp0';
  }

  @override
  String get folderOpenSubfolder => 'فتح المجلد';

  @override
  String get playlistRemoveItem => 'إزالة من القائمة';

  @override
  String get extStorageForwardTooltip => 'للأمام';

  @override
  String get unknownAlbumLabel => 'ألبوم غير معروف';

  @override
  String get unknownGenreLabel => 'نوع غير معروف';

  @override
  String get backgroundTasksTitle => 'المهام في الخلفية';

  @override
  String backgroundTasksActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة نشطة',
      many: '$count مهمة نشطة',
      few: '$count مهام نشطة',
      two: 'مهمتان نشطتان',
      one: 'مهمة واحدة نشطة',
    );
    return '$_temp0';
  }

  @override
  String backgroundTasksTotalCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة',
      many: '$count مهمة',
      few: '$count مهام',
      two: 'مهمتان',
      one: 'مهمة واحدة',
      zero: 'لا توجد مهام',
    );
    return '$_temp0';
  }

  @override
  String get backgroundTasksEmpty => 'لا توجد مهام في الخلفية بعد.';

  @override
  String get backgroundTasksClearCompleted => 'مسح المكتملة';

  @override
  String get taskStatusActive => 'نشطة';

  @override
  String taskEtaSeconds(int seconds) {
    return 'متبقي $seconds ث';
  }

  @override
  String taskEtaMinutesSeconds(int minutes, int seconds) {
    return 'متبقي $minutes د $seconds ث';
  }

  @override
  String get deviceGalleryTrash => 'سلة النظام';

  @override
  String get ohPlayerTrash => 'سلة محذوفات OH Player';

  @override
  String get deleteForeverAction => 'حذف نهائي';

  @override
  String get internalStorageLabel => 'التخزين الداخلي';

  @override
  String get folderNoMediaFiles => 'لا توجد ملفات وسائط في هذا المجلد';

  @override
  String get playlistsLogicalHint =>
      'قوائم التشغيل تنظّم اختصارات فقط — ملفاتك الأصلية لا تتأثر.';

  @override
  String get audioAddFavorite => 'إضافة إلى المفضلة';

  @override
  String get audioRemoveFavorite => 'إزالة من المفضلة';

  @override
  String get audioSetCustomCover => 'تعيين غلاف مخصص';

  @override
  String get audioFavoriteCategoriesTitle => 'تصنيفات المفضلة';

  @override
  String get audioWriteTagsToFile => 'كتابة الوسوم داخل الملف الصوتي';

  @override
  String get audioWriteTagsToFileSubtitle =>
      'يحدّث وسوم ID3 المضمّنة عندما يكون الملف قابلًا للكتابة';

  @override
  String get audioLyricsEditorHint =>
      'الصق أو اكتب الكلمات (يدعم طوابع الوقت [mm:ss.xx])';

  @override
  String get audioCutterErrorRange => 'نطاق القص المحدد غير صالح';

  @override
  String get audioCutterErrorProcess => 'تعذر معالجة هذا الملف الصوتي';

  @override
  String get audioCutterErrorSave => 'تعذر حفظ الملف الصوتي المصدّر';

  @override
  String get audioCoverSaveFailed => 'تعذر حفظ الغلاف في المعرض';

  @override
  String get audioNotifMaxTwoHint =>
      'تعرض إشعارات الوسائط في أندرويد زرّين إضافيين كحد أقصى بجانب السابق / التشغيل / التالي.';

  @override
  String get audioCreateQueueButton => 'إنشاء قائمة';

  @override
  String audioSleepRemainingTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'متبقي $count مقطع',
      many: 'متبقي $count مقطعًا',
      few: 'متبقي $count مقاطع',
      two: 'متبقي مقطعان',
      one: 'متبقي مقطع واحد',
    );
    return '$_temp0';
  }

  @override
  String get lyricsSidecarExportFailed =>
      'تم الحفظ في التطبيق — تعذر كتابة ملف .lrc على التخزين';

  @override
  String get backupRestoreSectionTitle => 'النسخ الاحتياطي والاستعادة محليًا';

  @override
  String get backupExportTitle => 'تصدير نسخة احتياطية (.ohbackup)';

  @override
  String get backupExportSubtitle =>
      'حفظ الإعدادات والقوائم والعلامات والوسوم والكلمات وقوائم الصوت دون إنترنت';

  @override
  String get backupRestoreTitle => 'استعادة نسخة احتياطية';

  @override
  String get backupRestoreSubtitle =>
      'استيراد ملف .ohbackup محفوظ من ذاكرة الجهاز';

  @override
  String get backupExportSuccess => 'تم تصدير النسخة الاحتياطية بنجاح';

  @override
  String get backupRestoreSuccess => 'تمت استعادة النسخة الاحتياطية بنجاح';

  @override
  String get backupInvalidError =>
      'الملف المختار ليس نسخة احتياطية صالحة لـ OH Player';

  @override
  String get backupUnsupportedVersionError =>
      'تم إنشاء هذه النسخة بإصدار أحدث من OH Player';

  @override
  String get settingsAudioCustomizeTitle => 'تخصيص تبويبات وأزرار الصوت';

  @override
  String get settingsAudioCustomizeSubtitle =>
      'ترتيب التبويبات وفصل الفنانين وأزرار إشعار الوسائط';

  @override
  String get audioHomeWidgetTitle => 'ويدجت مشغّل الصوت للشاشة الرئيسية';

  @override
  String get audioHomeWidgetSubtitle =>
      'تحكّم في التشغيل والمفضلة مباشرة من الشاشة الرئيسية';

  @override
  String get addAudioWidgetAction => 'إضافة ويدجت الصوت';

  @override
  String get historyClearedNotice => 'تم مسح سجل المشاهدة';

  @override
  String get appearanceResetNotice => 'تمت استعادة المظهر للافتراضي';

  @override
  String get layoutResetNotice => 'تمت استعادة التخطيط للافتراضي';

  @override
  String get skipSilenceResetNotice =>
      'تمت استعادة إعدادات تخطي الصمت للافتراضي';

  @override
  String get actionBarMinOneNotice =>
      'يجب إبقاء زر واحد على الأقل مفعّلًا في شريط الأدوات';

  @override
  String get invalidHexColorError =>
      'أدخل كود لون Hex صحيحًا من 6 خانات (مثل #2563EB)';

  @override
  String get fieldRequiredError => 'يرجى إدخال قيمة';

  @override
  String get audioConsoleTune => 'الضبط';

  @override
  String get audioConsolePitch => 'النغمة';

  @override
  String get audioConsoleSleep => 'النوم';

  @override
  String get audioConsoleTags => 'الوسوم';

  @override
  String get audioConsoleCut => 'قص';

  @override
  String get updatePerformanceRecommendationShort =>
      'يُفضّل التحديث للحصول على أفضل أداء وتجربة استخدام';

  @override
  String get updatePerformanceRecommendation =>
      'للحصول على أفضل أداء وتشغيل أكثر سلاسة وأحدث التحسينات، نوصي بالتحديث إلى أحدث إصدار.';

  @override
  String get audioLyricsExpandTooltip => 'توسيع الكلمات';

  @override
  String get audioLyricsHideTooltip => 'إخفاء الكلمات عن الغلاف';

  @override
  String get audioLyricsShowTooltip => 'إظهار الكلمات المباشرة على الغلاف';

  @override
  String get audioLyricsShowBadge => 'إظهار الكلمات';

  @override
  String get audioLyricsLiveBadge => 'مباشر';
}
