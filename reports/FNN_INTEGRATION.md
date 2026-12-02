# FNN integration evidence

Date: 2026-12-02 (Asia/Karachi).

## Confirmed training contract

The user confirmed that the 42 extracted x/y coordinates were used directly for FNN training. `FNN/extract_landmarks.py` establishes the feature order `[x0,y0,...,x20,y20]`, six-decimal rounding, RGB conversion before MediaPipe Hands, static-image mode, one hand, and detection confidence 0.3. No wrist subtraction, hand-size scaling, z coordinates, or StandardScaler is applied in the reconstruction.

The recovered checkpoint is `FNN/sign_model.keras`, SHA-256 `0d6e35d203d74953b759845fddba8845a571694ebb6b57e5df8c21730cb23320`. The saved encoder has 27 classes, A-Z and Space; Space is index 19 and there is no Nothing class. CNN uses a separate 28-class mapping. Original checkpoint and encoder bytes remain unchanged.

## Conversion and diagnostic results

Android's existing inference runtime consumes TFLite models, so a copy of the Keras checkpoint was converted with TensorFlow's [Keras-to-TFLite converter](https://www.tensorflow.org/api_docs/python/tf/lite/TFLiteConverter). No training, quantization, replacement classifier, or changes to learned weights were requested. Standard inference conversion folds operations such as batch normalization and omits training-only dropout; numerical comparison verifies the resulting function on the recorded inputs.

- Float32 input `[1,42]`, output `[1,27]`.
- Converted file: `mobile/assets/models/alphabet_fnn.tflite`, 218,296 bytes.
- 1,053 comparison inputs: 1,024 seeded synthetic vectors, all-zero/all-one vectors, and 27 real landmark vectors from supplied reference pictures.
- Argmax agreement: **1,053/1,053**.
- Maximum absolute score difference: **0.00000473857** (tolerance 0.0001).
- Mean absolute score difference: about **0.00000001963**.
- Both source and converted models execute successfully on the desktop CPU.
- Original FNN predictions match **14/27 reference filenames**, including Space. Several wrong predictions have high confidence. This is a material limitation of the recovered checkpoint/pipeline, not a conversion improvement opportunity. No attempt was made to hide errors through remapping, fabricated words, lowered thresholds, or retraining.

These images are CNN reference assets and may differ from the FNN's training distribution. They are not a held-out validation dataset. Therefore 14/27 is a reference diagnostic, not an estimate of general FNN accuracy. The exact training MediaPipe version and complete original dataset have not been recovered.

Reproduce using `tools/requirements-fnn.txt` and `tools/convert_fnn.py`. Details: `fnn_conversion.json`; the original model hash is checked before and after conversion. `mobile/assets/models/fnn_parity_fixture.json` stores an actual landmark vector and Keras output for device verification, not for application predictions.

## Landmark extraction on Android

A comparison with the newer MediaPipe Tasks hand-landmarker bundle changed three reference predictions and produced different coordinates. It was rejected and is not bundled. Diagnostic evidence remains in `landmark_pipeline_comparison.json`; its tool accepts the external candidate path via `SIGNTALK_TASK_CANDIDATE`.

Instead, `tools/export_legacy_hands.py` exports the resolved CPU graph from the original `mp.solutions.hands.Hands(...)` API using MediaPipe Python 0.10.21. Only asset paths are rewritten for Android packaging. Graph settings and model bytes remain unchanged. Android uses `com.google.mediapipe:hands:0.10.20`, whose palm/landmark models and handedness file are byte-identical to those exported from Python 0.10.21. The native graph/packet API follows the [official MediaPipe source](https://github.com/google-ai-edge/mediapipe/tree/v0.10.20/mediapipe/java/com/google/mediapipe/framework).

`tools/verify_legacy_graph.py` compares the exported graph with Python Hands: **all 27 reference images have exactly equal rounded x/y coordinates**, and a blank image has no detected hand in either pipeline. See `legacy_graph_parity.json` and `legacy_hands_export.json`. This is Python CPU evidence; it does not prove Android JNI execution before a phone test.

The Android bridge performs frame conversion, orientation, and landmark extraction on a single background executor. It processes the upright central square shown by the camera guide, at camera resolution; this adapts a camera region to the extractor's image coordinate system. It does not normalize coordinates relative to the hand. The full-resolution square and camera color/orientation conventions need device validation because the original training script only processes still images.

The native detector returns 42 values or a distinct no-hand result. No-hand is not passed into the FNN as zero coordinates and is not a fabricated Nothing prediction. Stable detector absence releases a latched letter so it can be repeated. It never inserts SPACE. SPACE can only come from the FNN's trained class at index 19 or the CNN's class at index 20.

## Switching and acceptance

`model_worker.dart` runs either actual TFLite model in a persistent isolate with its own labels and tensor validation. FNN additionally initializes the native legacy landmark graph. `interpreter_session.dart` waits for in-flight work, loads the next model, commits selection only after successful initialization, then closes the previous worker. Camera preview and accumulated text are retained. Failed loads keep the previous worker. Backgrounding invalidates pending swaps and discards late results.

Automated tests verify switching lifecycle, loading failure rollback, text preservation, detector release, held-letter/SPACE suppression, and existing UI/preprocessing behavior. Native tests are prepared in `mobile/integration_test/fnn_model_test.dart`: Keras fixture parity, actual landmark/FNN A and Space inference, blank-image no-hand behavior, resource close, and subsequent CNN load.

The user chose to receive the APK and test on a phone later. No phone was connected, so Android graph execution, real camera recognition, FNN/CNN switching on a device, and sentence construction from actual gestures remain unverified. Do not present the APK as having passed these acceptance checks.
