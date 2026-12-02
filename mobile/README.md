# Sign Talk - Flutter Android reconstruction

This project reconstructs the supplied Sign Talk screens and integrates the **original alphabet CNN** from `../CNN/sign_cnn_model.zip` plus the recovered **42-input FNN** from `../FNN/sign_model.keras`. It contains real camera-frame processing and TFLite inference, with no dummy predictions. The original model is copied byte-for-byte and has not been retrained or replaced.

The prepared ARM64 debug APK is available separately as `sign-talk-arm64-debug.apk`; the local reconstruction workspace stores it at `../dist/sign-talk-arm64-debug.apk`. Generated APKs are excluded from Git history. Install this prepared artifact with `adb install -r ../dist/sign-talk-arm64-debug.apk`. Its signature and packaged model were checked; running it on a physical phone remains necessary. See `../reports/VALIDATION.md` for actual test results.

**Both model pipelines and live switching are implemented; physical-device acceptance is still pending.** The user confirmed that FNN training used extracted x/y coordinates directly. Its float32 TFLite conversion passed numerical comparison with the original Keras checkpoint. MediaPipe extracts landmarks; the recovered FNN performs classification. The FNN's limited reference-image diagnostic matched 14/27 labels, including SPACE; do not interpret conversion parity as recognition accuracy. Original authentication remains unrecovered. See `../reports/FNN_INTEGRATION.md` and `../reports/VALIDATION.md`.

## Implemented code

- Navy/teal/blue splash, home, settings, alphabet reference, and interpreter screens reconstructed from the six screenshots.
- Original supplied A-Z reference images, with the real Space reference available by opening its tile.
- Camera permission through the camera plugin, preview, front/rear camera selection, portrait orientation, frame streaming, and interruption/retry handling.
- CPU inference in a persistent background Dart isolate. Only one frame is processed at a time; incoming frames are dropped while busy.
- YUV420/NV21/BGRA-to-RGB conversion, row/pixel stride handling, sensor rotation, front-camera mirroring, centered square crop, bilinear resize, and float32 pixel normalization.
- Actual FNN/CNN model switching without restarting the camera; failed switches retain the previous worker and current text.
- Legacy MediaPipe CPU graph running on an Android executor, producing 21 x/y pairs rounded to six decimals with no additional feature scaling.
- Model-specific decoding (FNN: 27 classes, Space=19, no Nothing; CNN: 28 classes, Space=20, Nothing=14).
- Actual 28-class CNN output decoding, confidence/margin filtering, consecutive stable observations, held-gesture suppression, and stable Nothing release for repeated letters.
- Trained Space output inserts one separator. Pausing or removing a hand never inserts a space. There is no manual Space button.
- Text accumulation, Delete, Clear, and Android text-to-speech; optional reading of completed words when SPACE is accepted.
- Persistent dark/light preference, defaulting to dark.
- Android voice-to-text screen using the device speech service. This screen is a proposed continuation of the visual identity because only its home card was pictured.
- Native Android launch background and a vector approximation of the scanner/hand logo.

Code implementation does not establish live-camera accuracy. Device camera alignment, color conversion, thresholds, and performance still require the manual checks below.

## Requirements and dependencies

Developed using Flutter **3.50.1**, Dart **3.14.0**, Android compile/target SDK **36**, and minimum Android API **26** (Android 8). Use the tested Flutter 3.50.1 SDK. The project includes `pubspec.lock` to reproduce resolved dependencies.

| Dependency | Purpose |
| --- | --- |
| [camera](https://pub.dev/packages/camera) 0.12.2 | Preview, permissions, camera selection and image stream; lifecycle is handled in this app. |
| [tflite_flutter](https://pub.dev/packages/tflite_flutter) 0.12.1 | Native TFLite interpreter; the interpreter is created and used in a dedicated isolate. |
| [shared_preferences](https://pub.dev/packages/shared_preferences) 2.5.6 | Save appearance preference using the async API. |
| [flutter_tts](https://pub.dev/packages/flutter_tts) 4.2.5 | Read recognized text with Android text-to-speech. |
| [speech_to_text](https://pub.dev/packages/speech_to_text) 7.5.0 | Optional voice feature; Android's speech service may use the network. |

Sign interpretation itself uses the bundled model on-device. Camera frames are not sent to a server or saved by this app. Microphone permission is requested only when using Voice to Text; camera audio recording is disabled.

Voice recognition uses the phone microphone; Bluetooth microphone support is disabled so that unrelated Bluetooth permissions are not requested.

## Run and build

Install Flutter and Android Studio/SDK, then from this directory:

```bash
flutter doctor -v
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run
```

Build an APK:

```bash
flutter build apk --debug --split-per-abi --target-platform android-arm64
# Optional optimized APK for local testing:
flutter build apk --release
```

The ARM64 debug output is `build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk`; the optional release output above is `app-release.apk`. The provided debug APK is for ARM64 phones. Use a matching `--target-platform` and `--split-per-abi` for other architectures. The release build currently uses a debug signing key for local USB installation; configure a private release signing key before distribution. Never commit signing credentials.

Install Flutter persistently and add its `bin` directory to PATH. No `/tmp` SDK or original developer home path is required.

`android/local.properties` is machine-specific and ignored. Flutter regenerates it from the installed SDKs. Keep Java compatible with the selected Android Gradle Plugin; this environment's Flutter build selected Android Studio's JDK 21.

The root Android Gradle script aligns `tflite_flutter`'s Kotlin bytecode target with that plugin's declared Java 11 target. This fixes its compatibility mismatch under JDK 21 without disabling Gradle's validation or editing the installed package cache.

## USB installation

1. Enable Developer options and USB debugging on the Android phone.
2. Connect a data-capable USB cable and accept the phone's debugging authorization prompt.
3. Run `adb devices -l`; the phone must show `device`, not `unauthorized`.
4. Run `flutter run -d DEVICE_ID`, or install the built APK:

```bash
adb -s DEVICE_ID install -r build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk
adb -s DEVICE_ID shell am start -n com.signtalk.sign_talk/.MainActivity
```

Do not uninstall an older copy automatically to solve a signing conflict; it may contain recoverable project data.

## Code layout

```text
lib/
  main.dart                     Startup and portrait orientation
  app.dart                      App theme state and navigation root
  theme/app_theme.dart          Shared visual tokens and dark/light themes
  ui/brand.dart                 Vector logo and gradient title
  ui/components.dart            Shared cards and page layout
  screens/                      Splash, home, settings, alphabet, interpreter, voice
  camera/interpreter_session.dart
                                Camera lifecycle, backpressure, retry, accepted text
  recognition/
    camera_frame.dart           RGB preprocessing and crop/orientation transform
    model_worker.dart           FNN/CNN loading, native landmark bridge and inference isolate
    prediction.dart             Probability validation and label decoding
    gesture_stabilizer.dart     Confidence, temporal agreement and transition detection
    text_composer.dart          Letters and trained SPACE semantics
assets/models/                  Original CNN, converted FNN, separate labels and test fixture
assets/letters/                 Supplied reference images
test/                           Recognition, preprocessing, model switching and screen tests
integration_test/               Native CNN/FNN and landmark smoke tests for Android
android/                        Manifest, app branding, Gradle and Kotlin landmark bridge
android/app/src/main/assets/    Exported legacy MediaPipe graph and landmark/palm models
```

## Model contract and preservation

Alphabet model SHA-256:

```text
522ded722607070c158dff13328a43a93bd2031cbc572498bb93bdd57ea0139a
```

Input is float32 `[1,224,224,3]`, RGB, pixels divided by 255. Output is float32 `[1,28]` softmax. Its float16 weight storage does **not** mean camera inputs should use float16. `alphabet_labels.json` preserves the supplied live script's class mapping: Nothing=14, Space=20. The separate six-word CNN is not bundled or substituted for alphabet recognition.

The supplied desktop script uses BGR while the notebook trains with RGB. The reconstruction uses RGB deliberately to match training. Reference-image diagnostics gave 27/27 matching labels with RGB versus 14/27 with BGR; these reference checks are not a held-out accuracy estimate.

The crop is the centered square shown by the guide. Android frames are converted using limited-range BT.601 YUV coefficients and bilinear sampling. This is an explicit camera adapter choice, not a claim that the training notebook specified sensor colorimetry. Validate color range, orientation, crop and TensorFlow resize equivalence on the target phone before claiming parity or accuracy. The app is portrait-only so rotation compensation remains deterministic.

Initial stabilization parameters are deliberately documented, not presented as experimentally validated values: confidence >=0.85 and top-two margin >=0.20 for letters, >=0.94 and >=0.30 for Space/Nothing; at least 4 consecutive observations over 350 ms, or 6 over 550 ms for Space. A gap over 900 ms resets pending evidence. Low confidence does not release a latched letter. A stable different letter is a transition; a stable Nothing releases the current letter in CNN mode. In FNN mode, consecutive detector-confirmed no-hand observations release it; this is not a synthetic FNN output class. Thresholds need camera-data calibration.

A repeated L cannot be distinguished from an unchanged static L without an observed transition. Sign L, move out of the crop until Nothing is recognized consistently, then sign L again. Text is generated only from accepted model classes, without autocomplete or a language model.

## Reproduce FNN conversion and landmark export

The APK build uses already bundled assets; these Python tools are only needed to reproduce the audit or conversion. From the project root, use Python 3.12 in a virtual environment:

```bash
python3.12 -m venv /tmp/sign-talk-model-tools
/tmp/sign-talk-model-tools/bin/pip install -r tools/requirements-fnn.txt
/tmp/sign-talk-model-tools/bin/python tools/convert_fnn.py
/tmp/sign-talk-model-tools/bin/python tools/export_legacy_hands.py
/tmp/sign-talk-model-tools/bin/python tools/verify_legacy_graph.py
```

The conversion script validates the original checkpoint hash and refuses to publish a converted model if its numerical comparison exceeds tolerance or changes any tested argmax. No script trains the FNN. Full conversion and landmark evidence is in `../reports/FNN_INTEGRATION.md`.

## Validation and device checklist

Automated tests cover held-letter/held-space duplication, HELLO WORLD with a release between Ls, flicker, confidence margins, sparse frames, lifecycle evidence resets, clear/delete, probability validation, YUV/NV21 strides, RGB channel ordering, rotation/mirroring, centered crop, bilinear resize, unsupported formats, navigation, theme changes, narrow layouts and enlarged text.

`flutter test` also renders screens into `../reports/ui/` for visual review. The paused camera in that test is an explicitly named presentation test double; no test predictions or fake camera source are included in the app.

With a phone connected, run the real model smoke test:

```bash
flutter test integration_test/cnn_model_test.dart -d DEVICE_ID
flutter test integration_test/fnn_model_test.dart -d DEVICE_ID
```

These tests invoke native CNN inference, FNN numerical parity, legacy landmark extraction on A/Space references, no-hand behavior, and resource reloads. It still does not validate live camera recognition. Record results for these manual checks separately:

- Allow and deny camera permission; retry after granting permission in Android settings.
- Verify the visible guide corresponds to the exact inference crop on rear and front cameras.
- Check A-Z, Space and background/Nothing in varied lighting. Record errors, not only successful signs.
- Hold one letter and Space for several seconds; neither should repeat.
- Sign `H E L [release] L O Space W O R L D`; verify `HELLO WORLD` exactly.
- Test brief uncertainty and pauses: neither should add a letter or space.
- Switch FNN → CNN → FNN while the camera stays visible; verify the selected model really changes results and text is retained.
- Switch cameras, background/resume, lock/unlock, and reopen the interpreter. Retain current-session text across camera interruptions.
- Check permission failures, camera errors, model load failures, output speech availability, microphone access, CPU load and temperature.

## Remaining limitations

- FNN reference diagnostics matched 14/27 labels with the original extraction pipeline. Misclassifications exist before conversion; no model was retrained or replaced. Device accuracy, Android JNI graph execution, and camera orientation remain to be verified.
- Training's exact MediaPipe version is unknown. The recovered extractor was reproduced with Python 0.10.21; Android uses the exported graph and byte-identical models from the available 0.10.20 Android runtime.
- The original account backend, login screens, exact logo source and font files were not supplied. Log out explains that no account is connected; it does not invent an authentication session. The settings Build value is `Reconstructed`, not an unverified `Stable` claim.
- The vector logo is a reconstruction. Supplied alphabet photos differ from those pictured in the original screenshot and are used intact.
- Light theme, model-picker layout, voice screen and error states are proposed designs consistent with the confirmed screens. The interpreter header wraps controls to correct the original overflow. The manual Space control was removed to honor gesture-only word separation.
- No live Android recognition or phone performance result should be claimed until device testing is recorded. See the validation report for the actual build/test outcome of this reconstruction session.
