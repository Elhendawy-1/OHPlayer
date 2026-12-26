<div align="center">

<img src="assets/brand/oh_app_icon.png" alt="OH Player Logo" width="112" />

# OH Player

**Pure `#000000` OLED Local Cinema & Audio Player for Android**  
*Offline Local Playback · Zero Ads · Zero Trackers · Direct GitHub Updates Only*

<p>
  <a href="https://github.com/Elhendawy-1/OHPlayer/releases/latest"><img src="https://img.shields.io/github/v/release/Elhendawy-1/OHPlayer?style=flat-square&label=Latest%20Release&color=F01D3A&logo=github&logoColor=white" height="22" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/Platform-Android%208.0%2B-22C55E?style=flat-square" height="22" alt="Android 8.0+" />
  <img src="https://img.shields.io/badge/Privacy-100%25%20Offline-111827?style=flat-square" height="22" alt="100% Offline" />
  <img src="https://img.shields.io/badge/Engine-libmpv%20%2B%20FFmpeg-4C9AFF?style=flat-square" height="22" alt="libmpv + FFmpeg" />
  <img src="https://img.shields.io/badge/Theme-OLED%20%23000000-000000?style=flat-square" height="22" alt="Pure OLED Black" />
</p>

<p>
  <a href="https://github.com/Elhendawy-1/OHPlayer/releases"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FElhendawy-1%2FOHPlayer%2Fbadges%2Ftotal.json" height="22" alt="Total Downloads" /></a>
  <a href="https://github.com/Elhendawy-1/OHPlayer/releases"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FElhendawy-1%2FOHPlayer%2Fbadges%2Fandroid.json" height="22" alt="Android Downloads (arm64 + Universal)" /></a>
</p>

<p>
  <a href="#download"><strong>Download</strong></a> ·
  <a href="#whats-new-in-v400"><strong>What's New</strong></a> ·
  <a href="#features"><strong>Features</strong></a> ·
  <a href="#supported-formats"><strong>Formats</strong></a> ·
  <a href="#privacy--security"><strong>Privacy</strong></a> ·
  <a href="#installation"><strong>Installation</strong></a> ·
  <a href="#architecture--build"><strong>Build</strong></a> ·
  <a href="#نظرة-شاملة-بالعربية"><strong>العربية</strong></a>
</p>

</div>

---

## Download

Direct downloads always point to the **latest release** — every download automatically increments the live counters below:

<table>
  <thead>
    <tr>
      <th align="left">Platform</th>
      <th align="center">Version</th>
      <th align="center">Direct Download</th>
      <th align="center">Downloads</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Android</strong><br /><sub>arm64-v8a · Recommended · <code>OH-Player.apk</code></sub></td>
      <td align="center">
        <a href="https://github.com/Elhendawy-1/OHPlayer/releases/latest">
          <img src="https://img.shields.io/github/v/release/Elhendawy-1/OHPlayer?style=flat-square&label=Version&color=F01D3A" height="22" alt="Latest Version" />
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/Elhendawy-1/OHPlayer/releases/latest/download/OH-Player.apk">
          <img src="https://img.shields.io/badge/OH%20Player-Download%20APK-4C9AFF?style=for-the-badge&logo=android&logoColor=white" height="30" alt="Download OH Player APK (arm64-v8a)" />
        </a>
      </td>
      <td align="center" rowspan="2">
        <a href="https://github.com/Elhendawy-1/OHPlayer/releases">
          <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2FElhendawy-1%2FOHPlayer%2Fbadges%2Fandroid.json&label=Android" height="22" alt="Android Total Downloads" />
        </a><br />
        <sub>arm64 + Universal</sub>
      </td>
    </tr>
    <tr>
      <td><strong>Android</strong><br /><sub>Universal · All Devices · <code>OH-Player-Universal.apk</code></sub></td>
      <td align="center">
        <a href="https://github.com/Elhendawy-1/OHPlayer/releases/latest">
          <img src="https://img.shields.io/github/v/release/Elhendawy-1/OHPlayer?style=flat-square&label=Version&color=F01D3A" height="22" alt="Latest Version" />
        </a>
      </td>
      <td align="center">
        <a href="https://github.com/Elhendawy-1/OHPlayer/releases/latest/download/OH-Player-Universal.apk">
          <img src="https://img.shields.io/badge/OH%20Player-Universal%20APK-1F2937?style=for-the-badge&logo=android&logoColor=white" height="30" alt="Download OH Player Universal APK" />
        </a>
      </td>
    </tr>
  </tbody>
</table>

<div align="center">
  <a href="https://elhendawy-1.github.io/OHPlayer/"><img src="https://img.shields.io/badge/Mobile%20Download%20Hub-F01D3A?style=for-the-badge" height="28" alt="Mobile Download Hub" /></a>
  <br />
  <sub><a href="https://github.com/Elhendawy-1/OHPlayer/releases">All Releases &amp; Changelogs</a></sub>
</div>

---

## What's New in v4.0.0

> [!TIP]
> **OH Player v4.0.0** introduces **Offline Speech-to-Text (`whisper.cpp` v1.7.6 JNI · English, Modern Standard Arabic & Egyptian Arabic)**, **Intelligent Skip Silence V2 (VAD, adaptive noise floor, music-aware)**, **Global Background Processing (Tasks Center, resumable HTTP Range updates with SHA-256, MediaStore GIF/MP4 exports)**, a **full Light / Dark / AMOLED & Custom Accent redesign with WCAG 2.1 contrast**, **default Audio Library & Full-Screen Audio Player**, **Folders 2×2 + full-width USB OTG redesign**, **native Android 11+ MediaStore Trash integration**, and **complete EN/AR localization**.

## What's New in v3.0.0

> [!TIP]
> **OH Player v3.0.0** is a major upgrade introducing a real **30-Day Recycle Bin**, **SAF External Storage & Live Disconnect Handling**, unified **File/Folder Operations & Native Android Sharesheet**, a full **Audio Library with MediaSession, AudioFocus & Audio Playlists**, unified **Video Collections & Smart Playlists**, **Clip Export V2 (MP4/GIF transcode, progress & cancel)**, a **Multi-Item Video+Audio Continue Watching Widget**, and **faster cold-start performance**.

- **30-Day Real Recycle Bin & Safe Recovery:** All internal & external file/folder deletes stage safely in app-managed trash with restore conflict handling, missing-parent recreation, true permanent delete, and non-blocking 30-day automatic cleanup.
- **SAF External Storage & Zero-Copy Streaming:** Full USB/SD/HDD/MTP discovery via Android SAF/`DocumentFile` with persistable permissions, live connect/disconnect recovery, zero-copy streaming playback, and full browser file management.
- **Unified File Ops, Native Sharing & Stay-Active Multi-Select:** Real on-disk rename/copy/move (preserving DB & widget references), inline **Create New Folder** inside Move/Copy, duplicate-name conflict dialog, 8-field Asc/Desc sorting, stay-active-at-0 multi-selection, and native Android Sharesheet (outgoing single/multi/ZIP + incoming `ACTION_SEND`/`ACTION_SEND_MULTIPLE`).
- **Full Audio Library & Unified Video Collections:** Extended audio discovery, folder include/exclude rules, persistent Audio Playlists, Skip Silence fix, `MediaSessionCompat`/`AudioFocus`/`BECOMING_NOISY`, plus unified Video Folders + Custom Playlists + Smart Playlists + Favorites.
- **Clip Export V2 & Multi-Item Continue Watching Widget:** Transcode fallback for MKV/VP9/OPUS/AC3, Binder-safe GIF encoding, quality/resolution/FPS settings, live progress/ETA, background export service, cancellation, and configurable (`1–10`) Video+Audio Continue Watching widget with Prev/Next navigation and Vault privacy protection.

- **Redesigned OLED Continue Watching Widget:** Cinematic media card matching Android 12–16 system corner radius with a real rounded video frame from your exact playback timestamp, glass Play badge, elapsed time chip, remaining duration, dynamic accent progress bar, crisp **Resume** pill & **Library** shortcut, responsive compact resize layout, live Settings preview, and 1-tap **Add to Home Screen** pinning.
- **Interactive Picture-in-Picture (PiP) Controls:** Native Android `RemoteAction` transport buttons inside the compact PiP window — **Rewind**, **Play / Pause** (live icon sync), **Fast-Forward**, and **Playback Speed (`1x → 1.5x → 2x`)** — plus an upgraded **Floating Mini-Player** with full transport & speed controls and clean pause-on-dismiss lifecycle handling.
- **Swapped Defaults + Full Gesture Customization:** Right swipe controls **Volume & Boost (0–200%)** and Left swipe controls **Brightness (Extra-Dim to 100%)**. Open **Customize Player Gestures** in Settings or the Player's interactive gesture map to **Swap Left ↔ Right** in 1 tap, assign **Zoom (100%–400%)**, **Playback Speed (0.25x–3.0x)**, **Seek**, or **Off** to Left/Right/Horizontal swipes, toggle Double-Tap / Long-Press / Pinch Zoom, or reset to defaults.
- **Folder Long-Press Actions & Actual Watch Time Timer:** Long-press any folder to **Add to Playlist**, **Move**, **Move to Private Vault**, **Pin**, **Hide**, **Rename**, or **Delete** backed by native `MediaStore`, plus Watch Stats tracking **real active viewing seconds only** and top floating OLED toasts.

---

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>Cinema Playback Engine</h3>
      <ul>
        <li><code>libmpv</code> + <code>FFmpeg</code> universal engine</li>
        <li>Live <code>HW+</code> / <code>HW</code> / <code>SW</code> decoder switching</li>
        <li><code>MediaCodec</code> hardware acceleration</li>
        <li><code>4K HDR10+</code> tone-mapping &amp; Force SDR mode</li>
        <li>Single-tap direct seekbar with live thumbnail preview</li>
        <li><code>A–B Repeat</code>, <code>Sleep Timer</code> (10s audio fade-out)</li>
        <li>Offline <strong>MP4 / GIF clip export</strong> &amp; frame capture</li>
        <li>Flip/mirror, pinch zoom (up to 400%), Hold <code>2x</code></li>
        <li>Customizable 5-button player bar &amp; 1-Tap Quick Profiles</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>Audio Library &amp; Podcasts</h3>
      <ul>
        <li><strong>Play Video as Audio-Only</strong> from Home or Folders</li>
        <li><strong>Up-Next Queue</strong> with drag reorder, shuffle &amp; repeat</li>
        <li><strong>Smart Resume</strong> remembers exact podcast position</li>
        <li><strong>Audio Sleep Timer</strong> (<code>15m–60m</code> or End of Track)</li>
        <li><strong>Audio Bookmarks</strong> to save &amp; jump to key moments</li>
        <li><strong>Audio Skip Silence</strong> offline analysis</li>
        <li><strong>Extract Audio (.m4a)</strong> directly from videos offline</li>
        <li><code>Dialogue Boost</code>, <code>Night Mode</code>, <code>200%</code> volume boost</li>
        <li>Per-device Bluetooth A/V sync (<code>±2000ms</code>)</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>Subtitles &amp; Organization</h3>
      <ul>
        <li>Embedded &amp; external <code>.srt / .vtt / .ass</code></li>
        <li><strong>Dual Subtitles</strong> &amp; 1-tap <code>Sync Here</code></li>
        <li>Auto Arabic charset (<code>Windows-1256</code>, <code>UTF-8/16</code>)</li>
        <li><strong>Flat &amp; Tree Folder View</strong> with pin &amp; tags</li>
        <li><strong>Per-Folder Presets</strong> (speed, Skip Silence, langs)</li>
        <li><strong>Course &amp; Series Progress</strong> tracking</li>
        <li><strong>Storage Cleaner</strong> (duplicates, largest, watched)</li>
        <li><strong>7-Day Recycle Bin</strong> &amp; <strong>Universal Search</strong></li>
        <li><strong>Rich Media Info Sheet</strong> &amp; <strong>Smart Library Hints</strong></li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>System, Stats &amp; Privacy</h3>
      <ul>
        <li><strong>USB OTG &amp; SD Card Browser</strong> (direct play)</li>
        <li><strong>OLED Continue Watching Widget</strong> + preview card</li>
        <li><strong>App Icon Quick Shortcuts</strong></li>
        <li><strong>Multi-File Open-In Queue</strong></li>
        <li><strong>Local Watch Stats</strong> &amp; time-saved breakdown</li>
        <li><strong>Interactive Visual Gesture Guide</strong></li>
        <li><strong>Private Vault</strong> (<code>PBKDF2-HMAC-SHA256</code> + Biometrics)</li>
        <li><strong>Locked Folders</strong> &amp; <code>FLAG_SECURE</code> screen protection</li>
        <li><strong>Incognito Mode</strong>, <code>Kids Lock</code> &amp; offline JSON backup</li>
      </ul>
    </td>
  </tr>
</table>

---

## Supported Formats

| Type | Supported Formats |
| :--- | :--- |
| **Video Containers** | `MKV`, `MP4`, `MOV`, `WEBM`, `AVI`, `FLV`, `TS`, `M2TS`, `MTS`, `WMV`, `3GP`, `M4V`, `VOB`, `MPG`, `MPEG`, `OGV`, `DIVX` |
| **Video Codecs** | `H.264 (AVC)`, `H.265 (HEVC)`, `VP8`, `VP9`, `AV1`, `MPEG-4`, `10-bit HDR10 / HDR10+ / HLG` |
| **Audio Formats** | `MP3`, `M4A`, `AAC`, `FLAC`, `WAV`, `OGG`, `OPUS`, `AC3`, `EAC3`, `DTS`, `DTS-HD` |
| **Subtitles** | `SRT`, `VTT`, `ASS`, `SSA`, `PGS` (embedded &amp; external · auto Arabic encoding detection) |

---

## Privacy & Security

| Guarantee | Implementation |
| :--- | :--- |
| **GitHub-Only Updates** | Strict read-only HTTPS allowlist limited exclusively to `Elhendawy-1/OHPlayer` updates (`allowBackup="false"`, zero telemetry, playback remains 100% offline/local). |
| **Zero Ads / Tracking** | No analytics SDKs, no crash reporters, no remote requests, no accounts. |
| **Private Vault** | `PBKDF2-HMAC-SHA256` (65,536 iterations) + `FlutterSecureStorage` + Biometrics + Fail-Closed lock. |
| **Screen Protection** | Android `FLAG_SECURE` prevents screenshots and screen recording of private content. |
| **Local URI Safety** | Strict allowlist blocking network schemes, path traversal (`..`), and app-private storage. |

---

## Installation

1. Click **Download APK** in the table above (`OH-Player.apk` for modern 64-bit phones, or `OH-Player-Universal.apk` for all devices).
2. Open the downloaded file from your browser or **Files / Downloads**.
3. If prompted, allow **Install unknown apps**, then tap **Install**.
4. Open **OH Player** and grant local media access.

---

## Architecture & Build

Built with **Flutter**, **Riverpod 3**, **Drift (SQLite)**, **media_kit (`libmpv` + `FFmpeg`)**, and pure native Android (`Kotlin`) integrations.

```text
lib/
├── core/         # Theme, config, platform bridge, security guards, formatters
├── data/         # Drift DB, prefs, extended metadata, media scanners, stats
├── l10n/         # Full EN (LTR) & AR (RTL) localization
├── player/       # libmpv adapter, QA preview engine, gestures, silence skip, tools
└── ui/           # Home, Folders, USB OTG, Audio/Podcast, Vault, Stats, Settings
```

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

---

## نظرة شاملة بالعربية

**OH Player** هو مشغّل سينما وصوتيات محلي مجاني بالكامل وخالٍ من الإعلانات والتتبع، مصمّم خصيصاً لشاشات **`#000000` OLED** على **Android**. يعمل **بدون إنترنت بنسبة 100%** وبصفر صلاحيات `INTERNET` — ملفاتك وبياناتك وسجل مشاهدتك لا تغادر جهازك أبداً.

### أبرز ما يقدّمه OH Player v4.0.0

- **تحويل الكلام إلى نص أوفلاين (`whisper.cpp` v1.7.6):** دعم الإنجليزية، العربية الفصحى، ووضع مخصص للعامية المصرية مع إدارة النماذج محلياً وبدون رفع أي ملفات.
- **تخطي الصمت الذكي V2:** تحليل صوتي ذكي (`VAD`) مع تتبع مستوى الضوضاء، حماية الموسيقى، وإعدادات كاملة للفيديو والصوت.
- **مركز مهام الخلفية والتحديثات والتصدير:** تحديثات قابلة للإيقاف والاستئناف مع تحقق `SHA-256`، وتصدير `GIF/MP4` مباشر إلى `MediaStore` في الخلفية.
- **إعادة تصميم شاملة وتخصيص متقدم:** ثيمات `Light / Dark / AMOLED / System` مع منتقي ألوان مخصص بمعيار `WCAG 2.1`، تفعيل مكتبة الصوتيات افتراضياً مع مشغّل صوتي كامل، تحسين شاشة المجلدات (`2×2` + بطاقة `USB OTG` كاملة)، وتوطين كامل عربي/إنجليزي.

### أبرز ما يقدّمه OH Player v3.0.0

- **سلة محذوفات حقيقية لمدة 30 يوماً:** نقل كل ملفات ومجلدات الحذف (الداخلية والخارجية) إلى مساحة استرداد آمنة مع معالجة تعارض الأسماء، الحذف النهائي الفعلي، والتنظيف التلقائي بعد 30 يوماً.
- **دعم كامل للتخزين الخارجي SAF والبث بدون نسخ:** اكتشاف فلاشات USB وكروت SD والأقراص الخارجية وأجهزة MTP، متابعة التوصيل والفصل لحظياً، تشغيل مباشر بدون نسخ كامل، وإدارة ملفات كاملة من داخل المتصفح.
- **إدارة ملفات موحّدة ومشاركة أصلية وتحديد متعدد ذكي:** إعادة تسمية ونسخ ونقل حقيقي مع تحديث كل المراجع، إنشاء مجلد جديد مباشرة داخل نافذة النقل/النسخ، حوار تعارض الأسماء، فرز من 8 معايير (تصاعدي/تنازلي)، بقاء التحديد المتعدد مفعّلاً عند 0 عناصر، ومشاركة Android الأصلية (صادر ووارد `ACTION_SEND` / `ACTION_SEND_MULTIPLE`).
- **مكتبة صوتيات متكاملة وقوائم فيديو موحّدة:** فحص كامل للصوتيات، تضمين/استبعاد مجلدات الصوت، قوائم تشغيل صوتية دائمة، إصلاح تخطي الصمت، تحكمات شاشة القفل و`MediaSession`/`AudioFocus`، ودمج مجلدات الفيديو مع القوائم المخصصة والقوائم الذكية والمفضلة في شاشة واحدة.
- **تصدير مقاطع وGIF مطوّر (V2) وويدجت متابعة متعدد العناصر:** دعم التحويل التلقائي لـ MKV/VP9/OPUS، ترميز GIF آمن، إعدادات جودة/دقة/إطارات، شريط تقدم ووقت متبقٍ وإلغاء وتصدير في الخلفية، وويدجت يعرض من 1 إلى 10 عناصر فيديو وصوت مع أزرار السابق/التالي وحماية الخزنة.
- **تحديثات مباشرة من GitHub داخل التطبيق:** إشعار تلقائي عند توفر إصدار جديد مع تمييز **التحديث الضروري** و**الميزات الجديدة**، تحميل مباشر مع شريط تقدم، وفتح مثبّت Android تلقائياً.
- **نافذة PiP موحّدة (16:9) وأزرار متماثلة:** توحيد حجم الأزرار الدائرية الثلاثة (`36×36`) مع تمركز مثالي للفيديو الطولي والعرضي على شاشة OLED سوداء.
- **إصلاح وتطوير تحكمات قسم الصوتيات:** رفع المشغّل المصغّر فوق الشريط السفلي، استجابة فورية لجميع الأزرار، وشريط تمرير سلس بدون ارتداد.
- **رجوع متدرّج داخل شجرة المجلدات وخروج بضغطتين:** الرجوع داخل المجلدات الفرعية خطوة بخطوة وتأكيد الخروج من الرئيسية بضغطتين خلال ثانيتين.
- **عزل تام للبيانات لكل جهاز:** `allowBackup="false"` مع استثناء كامل من النسخ السحابي وقائمة بيضاء صارمة للتحديثات فقط.

- **إعادة تصميم كاملة لويدجت متابعة المشاهدة (OLED Widget):** بطاقة سينمائية أنيقة بحواف دائرية متوافقة مع النظام، تعرض صورة مصغّرة حقيقية من لحظة توقف الفيديو، الوقت المتبقي، شريط تقدم بلونك المختار، زر **استئناف** وزر **المكتبة**، دعم التجاوب مع تصغير الحجم، معاينة حيّة مطابقة في الإعدادات، وزر **إضافة للشاشة الرئيسية** بضغطة واحدة.
- **تحكم كامل في نافذة الصورة داخل صورة (PiP):** أزرار تحكم أصلية مباشرة على نافذة PiP المصغّرة — **رجوع للخلف**، **تشغيل / إيقاف مؤقت** (يتحدث فورياً)، **تقديم للأمام**، وتبديل **سرعة التشغيل (`1x → 1.5x → 2x`)** — بالإضافة إلى تطوير المشغّل العائم بنفس أزرار التحكم الكاملة.
- **تخصيص كامل للإيماءات:** السحب يميناً للصوت والتضخيم (`0–200%`) والسحب يساراً للسطوع افتراضياً، مع التبديل بضغطة واحدة وتخصيص **التكبير والتصغير (`100%–400%`)**، **سرعة التشغيل (`0.25x–3.0x`)**، **التقديم**، أو **التعطيل** لأي منطقة.
- **إجراءات المجلد ومؤقت المشاهدة الفعلي وإشعارات OLED العلوية:** إدارة كاملة للمجلدات بالضغط المطول مع Android `MediaStore`، حساب الوقت الفعلي للمشاهدة فقط، إخفاء تلقائي عند التوقف بعد 2.5ث، وتنبيهات علوية لا تغطي أيقونات الشريط السفلي.

- **تشغيل سينمائي فائق:** محرك `libmpv + FFmpeg` مع تسريع عتادي `HW+ / HW / SW`، دعم `4K HDR10+`، شريط تقديم من أول ضغطة مع معاينة مصغّرة، تكرار `A–B`، مؤقت نوم مع خفض صوت تدريجي، وقص مقاطع `MP4 / GIF` أوفلاين.
- **قسم الصوتيات والبودكاست المتكامل:** تشغيل أي فيديو كصوت فقط، قائمة تشغيل تالية (`Up Next Queue`) مع سحب وإفلات وعشوائي وتكرار، استئناف ذكي، مؤقت نوم للصوت، علامات صوتية، تخطي الصمت، واستخراج مسار الصوت `.m4a` أوفلاين.
- **ترجمة عربية مزدوجة:** دعم `SRT / VTT / ASS` مع كشف تلقائي للترميز العربي (`Windows-1256 / UTF-8 / UTF-16`) ومزامنة فورية.
- **إدارة المجلدات والمساحة:** عرض مسطّح وشجري، تثبيت وتصنيف المجلدات، قواعد تشغيل تلقائية لكل مجلد، منظّف المساحة، سلة محذوفات حقيقية لمدة 30 يوماً، وبحث شامل.
- **تكامل النظام والإحصائيات:** متصفح فلاشة `USB OTG` وكارت الذاكرة بدون نسخ، ويدجت متابعة المشاهدة بتصميم OLED، اختصارات أيقونة التطبيق، فتح عدة ملفات كقائمة تشغيل، إحصائيات المشاهدة المحلية والوقت الموفّر، ودليل الإيماءات التفاعلي.
- **خصوصية مطلقة وخزنة خاصة:** قفل ببصمة الإصبع و`PBKDF2-HMAC-SHA256`، تحقق من الرمز الحالي عند تغييره، قفل مجلدات كاملة داخل الخزنة، حماية الشاشة من التصوير، ووضع التصفح الخفي.

---

<div align="center">
  <sub>Crafted with pure <code>#000000</code> OLED precision · <a href="https://github.com/Elhendawy-1/OHPlayer/releases">Releases</a> · <a href="https://elhendawy-1.github.io/OHPlayer/">Download Hub</a></sub>
</div>
