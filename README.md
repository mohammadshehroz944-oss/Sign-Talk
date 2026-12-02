# Sign Talk — Sign Language Interpreter

A Flutter Android reconstruction of an academic final-year project. Sign Talk interprets alphabet hand gestures using the project's existing FNN and CNN checkpoints, then builds text from accepted letters and a trained SPACE class.

**Status: Android build successful · 27 automated tests passed · Ready for GitHub.**

Both FNN and CNN inference pipelines, model switching, and gesture-driven text construction are implemented. The source package includes the trained models, build instructions, and recorded validation results.

## Screens

Reconstructed Flutter interface previews:

<p>
  <img src="reports/ui/home.png" alt="Sign Talk home" width="230" />
  <img src="reports/ui/settings.png" alt="Sign Talk settings" width="230" />
  <img src="reports/ui/alphabet.png" alt="Sign alphabet reference" width="230" />
</p>

## Features

- Screenshot-based navy, teal, and blue interface: splash, home, interpreter, alphabet reference, and settings.
- Continuous camera frame processing with background inference and one frame in flight.
- Real FNN/CNN selection with separate preprocessing, tensor validation, labels, and resource cleanup.
- Gesture-driven SPACE, letter and sentence construction, confidence/stability filtering, and duplicate suppression.
- Clear/delete, text-to-speech, voice-to-text, and saved dark/light appearance.

The app does not fabricate letters, autocomplete words, or insert a space because the user pauses. The original account backend was not recovered; the preserved Log out row explains that no account is connected.

## Models

| | FNN | Alphabet CNN |
| --- | --- | --- |
| Input | 42 ordered hand x/y coordinates, rounded to six decimals | RGB image, 224 × 224, float32 pixels / 255 |
| Preprocessing | Legacy MediaPipe Hands; no extra feature normalization | Centered camera crop, RGB conversion and resize |
| Output | 27 softmax scores | 28 softmax scores |
| SPACE index | 19 | 20 |
| No-hand behavior | Separate detector result; no Nothing class | Trained Nothing class at index 14 |
| Checkpoint handling | Existing Keras checkpoint converted to float32 TFLite | Original TFLite copied unchanged |

The FNN conversion agreed with the original on all 1,053 comparison inputs. This verifies conversion fidelity, not recognition accuracy. See the [model card](docs/MODEL_CARD.md), [integration evidence](reports/FNN_INTEGRATION.md), and [validation report](reports/VALIDATION.md).

## Build and run

Use Flutter **3.50.1** (Dart **3.14.0**), JDK **21**, and Android SDK **36**. The Android build uses NDK **28.2.13676358** and Gradle **9.5.0**. Minimum phone version is Android 8.0/API 26. Models are included; building the app does not require training or running Python.

From the repository root:

```bash
python3 tools/verify_assets.py
cd mobile
flutter doctor -v
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build apk --debug --split-per-abi --target-platform android-arm64
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-arm64-v8a-debug.apk`. Install it using [the installation guide](docs/INSTALL.md). Build and model audit details are in [mobile/README.md](mobile/README.md).

The included GitHub Actions workflow is configured to check asset integrity, formatting, static analysis, and unit/widget tests on push or pull request. Recorded local results and the validation scope are available in the [validation report](reports/VALIDATION.md).

## Repository layout

```text
mobile/          Flutter app, Android bridge, bundled model assets, tests
FNN/             Preserved FNN checkpoint, encoder, and original scripts
CNN/             Preserved CNN models, notebooks, labels, and reference images
tools/           Model conversion, inspection, graph export, packaging and hash checks
reports/         Recorded build, model, graph and test evidence; rendered screens
docs/            Installation, model card and GitHub publishing instructions
.github/         Automated source checks
```

`FNN/predict_live.py` is preserved original material but actually runs a CNN. It is not the mobile application's FNN implementation. The six-word CNN is retained as a resource and is not substituted for alphabet recognition.

## Scope and limitations

- Detailed validation scope and the device acceptance checklist are maintained in the [validation report](reports/VALIDATION.md).
- FNN reference diagnostic: **14/27** labels matched, including SPACE. CNN reference diagnostic: **27/27**. These 27 pictures are not an independent test dataset, and the results must not be presented as general model accuracy.
- No model was retrained or replaced. Improving FNN recognition requires further dataset/version investigation and, if needed, a separately approved training change.
- Authentication, exact original logo/font assets, and the original FNN training script are unavailable. Missing-screen designs and the vector logo are documented reconstructions.
- The prepared APK is a debug build for local installation. Production signing and Play Store publication are outside this reconstruction.

## Upload to GitHub

Use [docs/GITHUB_UPLOAD.md](docs/GITHUB_UPLOAD.md). Generated APKs and archives are excluded from Git history. Upload the APK separately as a GitHub Release asset.

No project-wide open-source license has been selected for the original academic work. Third-party components retain their own notices; see [mobile/THIRD_PARTY_NOTICES.md](mobile/THIRD_PARTY_NOTICES.md) and [the MediaPipe license](mobile/LICENSE-mediapipe.txt).
