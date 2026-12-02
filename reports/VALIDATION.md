# Sign Talk implementation validation

Date: 2026-12-02, Asia/Karachi.

## Verified

- Flutter 3.50.1 / Dart 3.14.0 static analysis: **no issues found**.
- Automated suite: **27 tests passed** (19 recognition/preprocessing tests, 3 model-switch lifecycle tests, and 5 screen/navigation/render tests). Screen tests were rerun after visual refinements and passed.
- Simulated prediction sequence `H E L Nothing L O Space W O R L D` produces exactly `HELLO WORLD` through the same stabilizer/composer used by the application. This is a software logic test, not a live-camera demonstration.
- Tests exercise held letters, held spaces, stable release, low-confidence fluctuations, transient wrong classes, confidence margins, observation gaps, and lifecycle evidence resets.
- Camera conversion tests cover RGB channel order, pixel normalization, padded rows, chroma pixel strides, YUV420, NV21, 90/180/270-degree rotations, mirroring, center crop, bilinear resize, and unsupported formats.
- Screen tests cover navigation, the appearance toggle, 320/360 logical-pixel widths, 1.4x text size, and both model choices (disabled while the camera session is paused).
- Rendered splash, home, settings, alphabet, and paused interpreter screens were visually inspected. Renders are in `reports/ui/`. These are Flutter widget renders without Android system status/navigation bars, not phone screenshots.
- The packaged alphabet CNN is byte-identical to the model in the original ZIP. All eight supplied FNN/CNN source files still match their recorded SHA-256 hashes.
- Earlier Python native-runtime diagnostics loaded both original CNN models. Alphabet predictions matched 27/27 supplied reference images with RGB preprocessing, including Space. This is not an independent accuracy estimate. See `model_inspection.json` and `RESOURCE_INVESTIGATION.md`.

## Earlier CNN-only Android build

Android package: `com.signtalk.sign_talk`, version 1.0.0+1, minSdk 26, targetSdk 36.

The first build exposed a Java 11 / Kotlin 21 target mismatch in `tflite_flutter` 0.12.1. `mobile/android/build.gradle.kts` now explicitly aligns that dependency's Kotlin target to Java 11. JVM compatibility validation remains enabled. Source models and dependency-cache source were not patched.

The toolchain emits a compatibility warning about `flutter_tts` still using the Kotlin Gradle Plugin. This is a future-Flutter migration concern; preserve the tested toolchain and review the plugin before upgrading.

**Earlier result: CNN-only ARM64 debug APK built successfully.** That generated artifact has been replaced by the two-model APK described below.

- APK signature verification passed.
- APK contains the unchanged original CNN and the correct 28-label mapping.
- Native libraries are restricted to ARM64 and include the TFLite C symbols used by the Dart inference worker.
- Manifest checks confirm the Sign Talk label, application ID, minimum/target SDKs, and launcher activity. Unneeded inherited storage and phone-state permissions were removed.
- Exact APK size, SHA-256, package metadata and build command are recorded in `android_build_cnn_only.json`; the saved build log is `android_build.log`.
- Generated build intermediates and obsolete APKs were removed after copying and verifying the deliverable, to recover workstation disk space. Future builds regenerate `mobile/build/`.

A debug build is for local installation and testing, not a published or release-certified application. Signature and package inspection do not substitute for running it on a phone.

## FNN conversion and landmark parity

- Direct x/y coordinate preprocessing was confirmed by the user; no extra feature normalization is applied.
- Keras-to-float32-TFLite comparison: **1,053/1,053** argmax agreement; maximum score error **0.00000473857**. Inputs include 27 real reference-image landmark vectors.
- FNN reference predictions: **14/27** filename matches, including Space. Errors are also present in the unconverted Keras model. These reference images are not a held-out accuracy dataset.
- Exported legacy MediaPipe graph compared with the Python Hands API: exactly equal rounded coordinates for all 27 reference images; blank-image no-hand behavior also passed.
- Exported landmark/palm models and handedness file match the Android 0.10.20 package bytes.
- All eight original supplied files plus the recovered FNN checkpoint/encoder retain their original hashes.
- The newer MediaPipe Tasks pipeline changed three reference predictions and was rejected. It is not used in the app.
- Details and reproducible scripts: `FNN_INTEGRATION.md`, `fnn_conversion.json`, `legacy_graph_parity.json`, `legacy_hands_export.json`.

## Updated two-model Android build

**Build succeeded.** The updated two-model APK is `dist/sign-talk-arm64-debug.apk` (139,758,949 bytes). SHA-256: `40d34a988ed485a18caff97959a618f2c16a5289d50ad85bdbd325749fb0447c`.

- APK v2 signature verification passed.
- Both classifier files, separate label mappings, exported graph and five legacy landmark resource files match the source asset hashes.
- The native MediaPipe library and Kotlin landmark bridge are present. The rejected Tasks bundle is absent.
- All 17 current Dart source files are embedded exactly in the debug kernel, confirming the build includes the final model-switching and cleanup changes.
- Package `com.signtalk.sign_talk`, version 1.0.0, ARM64, minimum Android API 26, target API 36. No new permissions beyond the earlier CNN build.
- Final analyzer: no issues. Final automated suite: 27 passed. Saved logs: `flutter_analyze.log`, `flutter_tests.log`.
- Build log: `android_build_fnn.log`; package details: `android_build.json`. Earlier CNN-only package metadata is retained as `android_build_cnn_only.json`.
- Physical-device acceptance was deferred at the user's request. Build/package checks do not prove Android native graph execution or camera accuracy.

## Not yet verified or implemented

- **No Android phone or emulator was connected** (`adb devices -l` returned no devices).
- Camera permission behavior, image-stream format on the target handset, crop/preview alignment, sensor color range, lighting robustness, throughput, battery/thermal behavior, and real-world recognition remain untested on Android.
- `mobile/integration_test/cnn_model_test.dart` is ready to execute the actual native CNN on the A and Space assets. It has not been run on a device. Run `flutter test integration_test/cnn_model_test.dart -d DEVICE_ID` after connecting one.
- FNN conversion and both inference paths are now implemented. Real native Android FNN/landmark execution and switching still require a phone; the user chose to test the APK later. `mobile/integration_test/fnn_model_test.dart` covers native FNN parity, A/SPACE landmark recognition, blank-frame no-hand behavior, and reopening CNN.
- Original authentication has not been recovered; Log out explains that no account is connected.
- Text-to-speech, microphone recognition, lifecycle recovery and camera switching are implemented but require physical-device validation.

The source implements both recovered model pipelines; it does not establish that the two-model FYP has passed live-device acceptance testing.
