# دليل العمل على OH Player

[قياسات واختبارات نسخة التجربة](verification.md) ومراجع الكود بعد إعادة ترتيب الاختبارات. التطبيق الأساسي Flutter لأندرويد. الموقع صفحة تنزيل مستقلة.

- [فهرس الملفات والتعريفات والاختبارات](source-map.md) يشمل Dart وKotlin وواجهة JNI، ويستثني مصدر مكتبة Whisper المورّدة. غياب رابط اختبار مباشر لا ينفي وجود تغطية غير مباشرة.
- [تحليل المنافسين وتجارب الواجهة والصوت والوقت](product.md)
- [سجل المتطلبات التاريخي](archive/IMPLEMENTATION_TRACKER.md) يحتفظ بنتائج المراحل القديمة. بعض الشاشات المسجلة فيه بحالة Not Started موجودة بالفعل.

## من فتح التطبيق إلى أول إطار

1. [main.dart](../lib/main.dart) يحد كاش الصور عند 150 صورة و48 MiB، ويهيئ MediaKit خارج الويب ثم ProviderScope. عند ضغط الذاكرة ينظف كاش الصور والمصغرات. اختيار خصائص المظهر واللغة فقط يحصر إعادة بناء MaterialApp. التعديلات البصرية المشتركة تبدأ من [الثيم](../lib/core/theme/oh_theme.dart) و[القيم المشتركة](../lib/core/theme/oh_design_tokens.dart). عدّل ملفات ARB في lib/l10n ثم شغّل `flutter gen-l10n`.
2. [OHMainShell](../lib/ui/navigation/oh_main_shell.dart) يستقبل وسائط الفتح البارد والاختصارات، ثم يستمع لأحداث externalUri وexternalUriQueue وquickAction. يتولى التبويبات والرجوع وفتح المشغّل. يبدأ تنظيف المحذوفات المنتهية بعد أول إطار. اختبر الفتح من أيقونة التطبيق ومن مشاركة ملف ومن الودجت كلًّا على حدة.
3. [LibraryNotifier](../lib/ui/library/library_notifier.dart) يفحص الإذن ويستدعي [MediaSourceService](../lib/data/media/media_source_service.dart). فصل صلاحية الصوت عن الفيديو مهم عند اختبار الرفض الجزئي. على Android تتبع المسح عبر LocalMediaScanner.kt. تُبنى الفئات والحلقات وشجرة المجلدات والبحث من نماذج المكتبة. راجع [معالجة الاستعلام](../lib/data/media/library_query_processor.dart) قبل إضافة فلتر في الشاشة.
4. [الرئيسية](../lib/ui/library/home_library_screen.dart) تجمع الاستكمال والتصنيفات والعرض الشبكي والقائمة. [الصوتيات](../lib/ui/audio/audio_section_screen.dart) تقسم المقاطع والمجلدات والقوائم، وتشمل عمليات نقل وحذف وتحديد ونسخ الكلام. عند فصلها ابدأ بعرض التبويبات وأبقِ التحديد في مالك واحد مرتبط بـ ActiveSelectionHost. راجع اختبارات test/ui/navigation عند تغيير الشريط السفلي.

## بيانات المستخدم

| المسؤول | ما يجب الحفاظ عليه |
|---|---|
| [OHDatabase](../lib/data/db/oh_database.dart) و[العقد](../lib/data/db/oh_data_store.dart) | Drift بإصدار مخطط 4 يضم 13 جدولًا، منها سجل موحّد للصوت والفيديو وقوائم وعلامات وخزنة ومحذوفات ومهام ونصوص. راجع الترقية ومتجر الذاكرة مع أي تغيير، ثم ولّد ملف g.dart عبر build_runner. |
| [نقل المراجع](../lib/data/media/file_reference_migrator.dart) | افحص أثر تغيير URI بعد النقل أو إعادة التسمية على التاريخ والمفضلة والقوائم والودجت. اختبر الفشل الجزئي وفصل USB أثناء العملية بملفات تجريبية. |
| [البيانات الإضافية](../lib/data/store/extended_metadata_store.dart) | حالة Riverpod تُحفظ في SharedPreferences تحت oh_extended_metadata_v1 بتأخير 1500 مللي ثانية. راجع toBackupJson والاستعادة عند إضافة عدادات، وتحقق من عدم خلط الوقت بآخر موضع تشغيل. |
| [تفضيلات المستخدم](../lib/data/prefs/user_preferences.dart) | راجع القيم الافتراضية والتوافق مع الإعدادات القديمة، خصوصًا ظهور تبويب الصوت والثيم واللغة. جلسة الصوت لها مفتاح منفصل. |

## مساران للتشغيل

**الفيديو** يربط [PlayerScreen](../lib/ui/player/player_screen.dart) الواجهة ونداءات الحفظ بـ [PlayerController](../lib/ui/player/player_controller.dart). عند البداية تُقرأ السرعة وتأخير الترجمة والموضع للملف غير المكتمل بعد خمس ثوانٍ. راجع الانتقال للملف التالي أيضًا. تمر الإيماءات وشريط التقدم والطبقات عبر lib/ui/player، بينما حسابات الإيماءات والتكرار والترجمة والمصغرات والمؤقت في lib/player. راقب تحرير الاشتراكات والمؤقتات عند التصغير والخروج والعودة من PiP.

**الصوت** يملك [AudioPlaybackNotifier](../lib/ui/audio/audio_playback_notifier.dart) المحرك والطابور والخلط والتكرار ومؤقت النوم وأوامر الوسائط. تتعامل معه [الشاشة الكاملة](../lib/ui/audio/full_audio_player_sheet.dart) و[الطابور](../lib/ui/audio/audio_queue_sheet.dart). يُحفظ التاريخ دوريًا كل 15 ثانية أثناء التشغيل وعند انتقالات أخرى. يعتبر الموضع عند 95% مكتملًا. حفظ الجلسة تحت oh_audio_session_v2 مستقل عن التاريخ ويستعيد الحالة دون تشغيل تلقائي. اختبر التحويل من فيديو إلى صوت والعكس واتساق إشعار النظام مع العنصر النشط.

**المحرك المشترك** يعرّف [PlayerEngineAdapter](../lib/player/engine/player_engine_adapter.dart) حدود التحكم. تنفيذ mpv وبديل المعاينة منفصلان. [MpvAudioPipeline](../lib/player/audio/mpv_audio_pipeline.dart) يكتب af وad-lavc-o ويضبط تأخير Bluetooth ضمن ±2000 مللي ثانية. الوضع العادي يزيل الفلاتر، والحوار يغيّر الترددات، والليلي يضيف خيار ضغط للمفكك. تخطي الصمت له [متحكم مستقل](../lib/player/audio/silence_skip_controller.dart) وتحليل NativeSilenceAnalyzer.kt. راجع سرعة التشغيل عند الخروج من فترة صمت وتغيير المقطع، وتحقق من تزامن الشفاه على جهاز.

## البحث داخل الكلام

- [اختيار الملفات](../lib/ui/search/speech_files_sheet.dart) يمرر عناوين الملفات المحددة فقط لخدمة التفريغ. اختيار المجلد يضم الملفات الظاهرة فيه وقت التحديد. اللغة لمجموعة الملفات الواحدة.
- [فهرس الكلام](../lib/data/search/speech_index.dart) يبني نسخة في الذاكرة من النصوص المحفوظة عند فتح البحث. يطبّع الألف والهمزات والتشكيل وحالة الحروف ويربط النتائج بالملفات المتاحة حاليًا. توقيت الكلمة تقريبي، وعند غياب بياناتها يُستخدم توقيت بداية المقطع. يتقدم موضع نتيجة البحث على استئناف التشغيل.
- النماذج السريع والمتوازن والدقيق تحتاج تنزيلًا أوليًا. المعالجة محلية. مدة التفريغ تعتمد على الجهاز والنموذج واللغة وطول الكلام.

## حدود أندرويد والنشر

- قارن أسماء الرسائل وحمولاتها في [الجسر](../lib/core/platform/oh_platform_bridge.dart) و[MainActivity](../android/app/src/main/kotlin/com/ohplayer/app/MainActivity.kt). افحص [Manifest](../android/app/src/main/AndroidManifest.xml) عند تغيير خدمة. BackgroundPlaybackService للتشغيل، وخدمات التصدير والنسخ والتحديث مستقلة. [مركز المهام](../lib/data/tasks/background_task_manager.dart) موضع مراجعة تقدم العمليات وإلغائها.
- [TranscriptionService](../lib/data/transcription/transcription_service.dart) يدير النماذج والدفعات والحفظ. تتبع NativeSpeechTranscriber ثم WhisperLib و[JNI](../android/app/src/main/cpp/whisper_jni.cpp). [CMake](../android/app/src/main/cpp/CMakeLists.txt) يستطيع بناء بديل عند غياب المكتبة، فنجاح البناء وحده لا يثبت عمل النسخ. احتفظ بمصدر whisper.cpp ورخصته. اختبر وجود المحرك فعليًا، وملفًا مصريًا قصيرًا، وإلغاء دفعة ثم فتح نص محفوظ دون شبكة.
- [صفحة التحميل](../docs/index.html) تبدأ بالعربية وتبدّل الاتجاه واللغة. رابط APK موحّد يشير إلى latest، والشارة تقرأ docs/update.json. [سكربت المزامنة](../scripts/sync_release_docs.py) يحدّث README وصفحة التحميل ونسختي بيانات الإصدار عبر [سير النشر](../.github/workflows/sync-docs.yml). نسخة المصدر 4.1.0+12، والملفان يعرضان 4.1.0 في هذه اللقطة. تحقق من الإصدار المنشور قبل المزامنة. لا تستنتج من رقم المصدر أن APK منشور.
- أبقِ ملفات الهندسة خارج docs حتى تظل صفحة التنزيل منفصلة. اختبارات التطبيق الشاملة في test/app، واختبارات المراحل المتعددة في test/regression، والاختبارات المتخصصة بجانب مجموعاتها تحت test/ui. من الجذر شغّل `flutter analyze --no-pub` ثم `flutter test --no-pub --concurrency=4` بعد توافر الحزم. على نسخة جديدة ابدأ بـ `flutter pub get` و`flutter gen-l10n`.
