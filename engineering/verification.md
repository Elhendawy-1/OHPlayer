# Student playback and search trial

## Build and isolation

Use Flutter with the project's Android SDK and NDK. Run `flutter pub get`, `flutter gen-l10n`, `flutter analyze --no-pub` and `flutter test --no-pub --concurrency=3`. Use separate shells for the two trials and leave OH_PLAYER_TRIAL unset for normal builds.

- Set `OH_PLAYER_TRIAL=preview` in the build process environment. Run `flutter build apk --release --target-platform android-arm,android-arm64,android-x64`. Check the manifest with aapt before installing. The expected package is `com.ohplayer.app.preview` and the launcher label is OH Player Preview. A locally debug-signed release build is for trial only.
- Set `OH_PLAYER_TRIAL=medialab` and run `flutter build apk --debug --target-platform android-arm64 -t test/device/media_lab.dart`. Install this temporary fixture runner only under `com.ohplayer.app.medialab`. It refuses to run outside its own external files directory. It mutes its own player and requests no media library access.
- Launch the runner and wait for MEASURE READY in the app process log. Within four minutes, place ggml-base-q5_1.bin in the created whisper_models directory, place the five media files directly under the app's external files directory, then create an empty file named go there. Collect MEASURE entries for this process through END. Use a fresh runner install per trial. Remove only the temporary runner when finished.

## Fixtures and checks

- Physics.m4a repeats the synthetic English sentence “Welcome to the physics lecture. Today we will study gravity and the motion of planets.” with five seconds of inserted silence. Lecture.mp4 uses the same audio. FiveMinutes.m4a loops the test material to 300 seconds. Cairo.m4a repeats “إزيك النهاردة؟ في المحاضرة دي هنتعلم أساسيات الفيزياء وحركة الكواكب.” with four seconds of inserted silence. Voices used were en-US-AriaNeural and ar-EG-SalmaNeural. No user recordings were supplied.
- The [public JFK speech excerpt](https://github.com/ggml-org/whisper.cpp/blob/master/samples/jfk.wav) checks recognition on a human voice. Use the [multilingual quantized base model](https://huggingface.co/ggerganov/whisper.cpp/blob/main/ggml-base-q5_1.bin). Select English for all samples except Cairo, which uses Egyptian Arabic.
- For skip verification compare elapsed time with playhead time, using FFmpeg silencedetect at −50 dB for at least 400 ms as a separate reference. Check both words bordering a pause. For speech search enter gravity and إزيك, check repeated occurrences, open a later result, then re-open after saving a different playback position. Also test cancellation and old transcripts without word timings.

## Evidence

The API 35 x86_64 emulator debug run skipped 5.25 seconds of a 6.018 second reference gap (5.585 to 11.603 seconds). The audio position advanced from 5.50 to 11.30 seconds over 0.50 seconds of wall time. The base model completed Physics in 17.20 seconds, Lecture in 41.47 seconds, Cairo in 32.12 seconds and JFK in 26.64 seconds. Lecture returned gravity at 4.03 and 15.14 seconds. Cairo retained both repetitions of إزيك. Some Egyptian words were still mistranscribed.

Automated widget tracing recorded 457 pointer-down events across a run of 214 passing tests. This includes repeated targets and drag starts. It cannot establish a count of visually verified controls.

Flutter analysis reported no issues and all 438 tests passed. The widget tracing run overlaps this suite.

### Galaxy S23 Ultra · Android ARM64

Isolated debug fixture runner with native compiler optimizations and the balanced base-q5_1 model. Elapsed time includes the transcription service call through completion. The model was already present locally. One run per file.

| Fixture | Duration (s) | Elapsed (s) | Segments |
|---|---:|---:|---:|
| Physics.m4a | 17.816 | 2.321 | 4 |
| Cairo.m4a | 19.504 | 3.468 | 2 |
| Lecture.mp4 | 17.816 | 2.229 | 4 |
| jfk.wav | 11 | 1.532 | 3 |
| FiveMinutes.m4a | 300.032 | 65.131 | 88 |

The audio playhead jumped from 5.750 to 11.297 seconds over 258 ms with 5.250 seconds reported saved. During the video ramp it advanced from 5.933 to 10.666 seconds over 1.507 seconds. The ramp flag was off again at 11.933 seconds. These measurements verify changes in playback position and speed. They do not establish perceptual quality at every boundary. The phone recognized إزيك at 0.120 and 11.790 seconds but transcribed الكواكب as الكواكبي. Timestamps are model estimates.

### Visual review on the physical phone

The preview runs alongside the original application. In Arabic, checked appearance, layout, quick tips, gesture guide, update grouping and the release sheet. The first review exposed English appearance controls, an audio permission button referring to videos and a stale release version. Corrected the strings and read the version from AppConstants. The localized appearance and version views were rechecked on the phone. An automated test exercises a 320 logical pixel width and scrolls through the Arabic layout controls.

Selected the trial folder and deselected Cairo, then transcribed the video and audio in English. The gravity query showed four hits across two files at 00:04 and 00:15. Filtering by media type reduced the list to two matching results for each type. Opening the second video result launched the test video in landscape. A separate Egyptian Arabic run indexed Cairo. Typing ازيك without the hamza matched both إزيك occurrences at 00:00 and 00:11. Timestamps in this UI truncate to seconds.

The first audio session reported zero on initial launch from a timed hit. The revised engine receives the start offset at open, and the notifier ignores stale zero ticks during initial loading. A follow-up on the S23 Ultra confirmed a PLAYING session at 15,140 ms for the second English audio hit. A regression test checks the engine argument, stale event handling and reselecting another result on the same track.

### PiP, playback speed and activity lifecycle

The test source used a two-minute 1280×720 H.264 MP4 at 30 frames per second with an embedded presentation timestamp and the English fixture as audio. Samsung's Android 17 PiP menu was checked on the physical phone. Pausing at 01:08.333, tapping right, then tapping left gave 01:18.333 and 01:08.333. Play resumed the counter and expanding restored the same video. The system chooses final button coordinates. On this Samsung RTL system the play button sits between the two skip actions but slightly to the right of the window center. The in-app mini-player controls use a centered left-to-right row, 44 logical pixel targets and 10-second icons independent of locale. The full player retains its own configurable skip intervals. On the English app UI with an Arabic system locale, the native controls moved 25.100 → 35.100 → 25.100 seconds. To exercise the Flutter fallback on the same device, the preview package alone briefly had Android PiP disallowed, then the previous allow mode was restored. In the fallback, rewind moved 85.400 → 75.400 and forward moved 75.400 → 85.400. Tested pause, resume, the rate cycle and expand. Local screenshots are kept out of git.

Use a timestamped screen recording to compare transitions. Start at normal speed, wait two seconds, press the video for 3.3 seconds, release, then watch the remaining normal-speed portion. Compare the embedded time with recording timestamps and check the timecode region with FFmpeg freezedetect at −43 dB and 130 ms minimum duration. Before tuning, the two runs showed 225 ms and 192 ms stalls on acceleration. With a shorter minimum audio buffer the two measured stalls were 133 ms and 242 ms. Neither run met the 130 ms freeze threshold on release. The 2× indicator disappeared after approximately 1.5 seconds while the timecode kept advancing at double speed. A five-step rate ramp produced a 258 ms stall and was discarded. These runs do not demonstrate a reliable speed-transition improvement across devices. A screen recording can itself affect timing. Also check the 3× and 1× presets by tapping the speed menu.

A cold launch immediately after reinstall produced an Android ImageReader callback after FlutterJNI detach. SessionVideoPlugin tracks create/dispose calls and releases outstanding media_kit_video producers before engine detach. Three subsequent open/back cycles and a PiP dismissal did not produce another crash. A separate test encountered an audio decoding message while the video continued. The player now keeps the error visible until the timeline advances and retains fatal errors. Review this adapter when upgrading media_kit_video from 2.0.1. Re-test a cold launch with ACTION_VIEW, repeated player dismissal and PiP close on hardware after upgrades.

### Final phone check

Installed the locally signed preview and verified that the device APK and local file both have SHA-256 768d2a3a46ffa091cf27c610f4ce9157abd522457af3421f7aedd59b410935c9. Reopened the Arabic silence settings after changing sensitivity and music protection. Confirmed the prior settings were restored. On a final 3.3-second hold the banner disappeared as intended, with 01:47.767 to 01:48.767 covering half a second of recording after the banner disappeared. The 130 ms freeze detector measured 225 ms on acceleration and no qualifying stall on release.

## Remaining release checks

Verify a production-signed upgrade over the existing public package on a dedicated test device. Repeat on low-memory ARMv7 hardware. Measure long, noisy, mixed-language lectures against human transcripts before drawing accuracy conclusions. The repeated five-minute sample contains long silences and provides no estimate of worst-case continuous speech performance. Verify fast and accurate profiles on-device, interruption by calls, Bluetooth route changes, thermal throttling, large libraries and background restrictions. The UI review covers selected flows. A complete manual pass over every control, permission state and device size remains open.
