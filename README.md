<div align="center">

<img src="assets/brand/oh_app_icon.png" alt="OH Player Logo" width="112" />

# OH Player

**Pure `#000000` OLED Local Cinema & Audio Player for Android**  
*100% Offline · Zero Ads · Zero Trackers · Zero `INTERNET` Permission*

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
  <a href="#whats-new-in-v230"><strong>What's New</strong></a> ·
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

## What's New in v2.3.0

> [!TIP]
> **OH Player v2.3.0** swaps the default vertical gestures (**Right = Volume & Boost**, **Left = Brightness**) and introduces **Fully Customizable Player Gestures** — swap sides in 1 tap or assign **Zoom In / Out**, **Playback Speed**, **Brightness**, **Volume & Boost**, **Seek**, or **Off** to any swipe zone.

- **Swapped Defaults + Full Gesture Customization:** Right swipe now controls **Volume & Boost (0–200%)** and Left swipe controls **Brightness (Extra-Dim to 100%)**. Open **Customize Player Gestures** in Settings or the Player's interactive gesture map to **Swap Left ↔ Right** in 1 tap, assign **Zoom (100%–400%)**, **Playback Speed (0.25x–3.0x)**, **Seek**, or **Off** to Left/Right/Horizontal swipes, toggle Double-Tap / Long-Press / Pinch Zoom, or reset to defaults.
- **Smooth Zoom & Speed Gesture HUDs:** Live OLED progress bars for Zoom and Playback Speed gestures, committed automatically on release.

- **Folder Long-Press Actions:** Long-press any folder (or tap `⋮`) to **Add to Playlist**, **Move Folder**, **Move to Private Vault**, **Pin/Unpin**, **Hide/Show**, **Rename**, open **Settings**, or **Delete Folder** from a pure OLED sheet backed by native Android `MediaStore` move/delete flows.
- **Actual Watch Time Timer:** Watch Stats now track **real active viewing time only** — strictly excluding skipped segments, pauses, backgrounded time, Vault playback, and Incognito mode.
- **Overhauled Cinema Player & Clean Pause:** 50/50 double-tap (**right `+10s`** / **left `-10s`**), vertical drag (**right Brightness** / **left Volume 0–200%**), long-press **`2x` speed**, **2.5s auto-hide on pause** for a clean video frame, tuned `libmpv` playback properties, and complete removal of the intrusive Next-Video popup.
- **Top Floating OLED Toast:** Smooth top pill notifications replace bottom snackbars so bottom dock icons are never covered or blocked.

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
| **Zero Internet** | `android.permission.INTERNET` is **absent** — enforced automatically in CI on every push. |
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

### أبرز ما يقدّمه OH Player v2.3.0

- **تبديل الافتراضي + تخصيص كامل للإيماءات:** السحب يميناً أصبح للصوت والتضخيم (`0–200%`) والسحب يساراً للسطوع، مع إمكانية التبديل بضغطة واحدة أو تخصيص **التكبير والتصغير (`100%–400%`)**، **سرعة التشغيل (`0.25x–3.0x`)**، **التقديم**، أو **التعطيل** لأي منطقة من الإعدادات أو داخل المشغّل.

- **إجراءات المجلد بالضغط المطول:** اضغط مطولاً على أي مجلد (أو زر `⋮`) لإضافته إلى قائمة تشغيل، أو نقله، أو نقله إلى الخزنة الخاصة، أو تثبيته/إخفائه/إعادة تسميته/حذفه مع دعم Android `MediaStore`.
- **مؤقت وقت المشاهدة الفعلي:** يحسب الوقت الفعلي للمشاهدة فقط مع استبعاد التخطي والتوقف المؤقت والخلفية والخزنة والتصفح الخفي.
- **تطوير تجربة المشاهدة والإيماءات:** ضغطتان يمين `+10ث` / يسار `-10ث`، سحب يمين للإضاءة / يسار للصوت، ضغط مطول لسرعة `2x`، إخفاء تلقائي لعناصر الشاشة بعد 2.5ث عند التوقف، تحسين `libmpv`، وإزالة نافذة الفيديو التالي المزعجة.
- **إشعارات OLED علوية سلسة:** تنبيهات عائمة من الأعلى لا تغطي أيقونات الشريط السفلي ولا تعيق اللمس.

- **تشغيل سينمائي فائق:** محرك `libmpv + FFmpeg` مع تسريع عتادي `HW+ / HW / SW`، دعم `4K HDR10+`، شريط تقديم من أول ضغطة مع معاينة مصغّرة، تكرار `A–B`، مؤقت نوم مع خفض صوت تدريجي، وقص مقاطع `MP4 / GIF` أوفلاين.
- **قسم الصوتيات والبودكاست المتكامل:** تشغيل أي فيديو كصوت فقط، قائمة تشغيل تالية (`Up Next Queue`) مع سحب وإفلات وعشوائي وتكرار، استئناف ذكي، مؤقت نوم للصوت، علامات صوتية، تخطي الصمت، واستخراج مسار الصوت `.m4a` أوفلاين.
- **ترجمة عربية مزدوجة:** دعم `SRT / VTT / ASS` مع كشف تلقائي للترميز العربي (`Windows-1256 / UTF-8 / UTF-16`) ومزامنة فورية.
- **إدارة المجلدات والمساحة:** عرض مسطّح وشجري، تثبيت وتصنيف المجلدات، قواعد تشغيل تلقائية لكل مجلد، منظّف المساحة، سلة محذوفات 7 أيام، وبحث شامل.
- **تكامل النظام والإحصائيات:** متصفح فلاشة `USB OTG` وكارت الذاكرة بدون نسخ، ويدجت متابعة المشاهدة بتصميم OLED، اختصارات أيقونة التطبيق، فتح عدة ملفات كقائمة تشغيل، إحصائيات المشاهدة المحلية والوقت الموفّر، ودليل الإيماءات التفاعلي.
- **خصوصية مطلقة وخزنة خاصة:** قفل ببصمة الإصبع و`PBKDF2-HMAC-SHA256`، تحقق من الرمز الحالي عند تغييره، قفل مجلدات كاملة داخل الخزنة، حماية الشاشة من التصوير، ووضع التصفح الخفي.

---

<div align="center">
  <sub>Crafted with pure <code>#000000</code> OLED precision · <a href="https://github.com/Elhendawy-1/OHPlayer/releases">Releases</a> · <a href="https://elhendawy-1.github.io/OHPlayer/">Download Hub</a></sub>
</div>
