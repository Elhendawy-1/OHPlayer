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

## Remaining release checks

Verify a production-signed upgrade over the existing public package on a dedicated test device. Repeat on low-memory ARMv7 hardware. Measure long, noisy, mixed-language lectures against human transcripts before drawing accuracy conclusions. The repeated five-minute sample contains long silences and provides no estimate of worst-case continuous speech performance. Verify fast and accurate profiles on-device, interruption by calls, Bluetooth route changes, thermal throttling, large libraries and background restrictions. The UI review covers selected flows. A complete manual pass over every control, permission state and device size remains open.
