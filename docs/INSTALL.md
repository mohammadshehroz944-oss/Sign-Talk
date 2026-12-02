# Install the Android test build

The prepared file is `sign-talk-arm64-debug.apk`, for ARM64 phones running Android 8.0/API 26 or later. It is a debug build for local installation and testing.

1. Download the APK from the project's GitHub Release, or copy the local `dist/sign-talk-arm64-debug.apk` to your phone.
2. Open it using your phone's file manager. If Android asks, allow that file manager to install the APK.
3. Open Sign Talk, choose Start, and allow camera permission.

For USB installation, enable USB debugging, accept the phone's authorization prompt, and run:

```bash
adb devices -l
adb install -r sign-talk-arm64-debug.apk
```

Do not uninstall a previous project copy just to resolve a signing conflict without first preserving any recoverable data.

## Using Sign Talk

- CNN is selected initially. Tap the model button to select FNN or CNN.
- Place your hand inside the guide and hold a sign steadily.
- The trained SPACE gesture separates words. Pausing never inserts a space.
- To repeat a letter, remove your hand until “No sign detected” appears, then sign it again.
- Delete and Clear edit the accumulated text. Speak reads it aloud.

The app's model pipelines are implemented, but physical-phone testing was deferred. The recovered FNN correctly identified 14 of the 27 supplied reference pictures, including SPACE. See [the model card](MODEL_CARD.md) for the measured limitations.

Native smoke tests, once a phone is available:

```bash
cd mobile
flutter test integration_test/cnn_model_test.dart -d DEVICE_ID
flutter test integration_test/fnn_model_test.dart -d DEVICE_ID
```

These tests use actual native models and reference pictures; they still do not replace testing live gestures through the camera.
