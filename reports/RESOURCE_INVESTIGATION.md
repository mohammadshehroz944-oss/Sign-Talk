# Sign Talk resource investigation

Investigation date: 2026-12-02 (Asia/Karachi).

## Current implementation status — FNN integration

The user confirmed direct coordinate input. The recovered FNN is now converted and integrated alongside CNN, with separate labels and real model switching. Read [FNN_INTEGRATION.md](FNN_INTEGRATION.md) for conversion/landmark parity and the 14/27 reference diagnostic limitation. The earlier missing-FNN and no-app statements below are historical snapshots; [VALIDATION.md](VALIDATION.md) tracks current checks.

Initial investigation snapshot (see the recovery update below and VALIDATION.md for later implementation/build results). Status: resource inspection and desktop CNN diagnostics completed. FNN identity and its complete training preprocessing remain unresolved. Application implementation has not started. No source model was modified, converted, or retrained.

## Files supplied in the FYP workspace

| File | Findings |
| --- | --- |
| `CNN/sign_cnn_model.zip` | Contains one actual alphabet model, `sign_cnn_model.tflite`, 5,575,288 bytes. Successfully loaded, allocated, and invoked. |
| `CNN/sign-language-classification (1).ipynb` | TensorFlow/Keras training and TFLite conversion source for a residual image CNN. No saved cell outputs or evaluation results. Inspected as JSON, never executed. |
| `CNN/sign-language-classification (2).ipynb` | Byte-identical copy of notebook (1), not a second architecture. |
| `CNN/Letters.zip` | 27 reference images: A-Z and Space. Useful for the alphabet reference screen and diagnostic inference; not a full training or held-out test dataset. |
| `CNN/word_cnn_model.tflite` | Separate six-class word model, 5,563,980 bytes. Successfully loaded, allocated, and invoked. Not the alphabet model or an FNN. |
| `CNN/word_class_indices.json` | Hello=0, Help=1, ILikeIt=2, Please=3, Sorry=4, Yes=5. No SPACE or alphabet classes. |
| `FNN/extract_landmarks.py` | MediaPipe Hands feature extraction source: one hand, 21 ordered x/y pairs, 42 features. |
| `FNN/predict_live.py` | Despite its location, this is a CNN inference script loading `Models/sign_cnn_model.tflite`; it does not run an FNN. |

No trained FNN, FNN label encoder, FNN training script, original Flutter source, or APK is present in the supplied FNN/CNN folders.

## Alphabet CNN: confirmed model contract

- Input: float32 `[1, 224, 224, 3]`, dynamic batch signature `[-1, 224, 224, 3]`.
- Output: float32 `[1, 28]`, ending in softmax. Scores are model probabilities, not a guarantee of correctness or calibrated confidence.
- Training notebook: directory image loading, three RGB channels, resize to 224 x 224, float32 cast, divide pixels by 255. The comment about float16 in preprocessing is inconsistent with the actual float32 code; the code controls.
- Architecture in the notebook: nine 3 x 3 convolutions with filters 32, 64, 64, 64, 128, 128, 256, 256, 512; batch normalization and ReLU; three residual additions; three max pools; global average pooling; dense 512 and 256 with dropout 0.5 and 0.3; dense 28 softmax.
- Actual TFLite graph matches these convolution and dense weight dimensions. Batch normalization/dropout do not appear as separate inference operators.
- TFLite stores float16 weights and uses float32 input/output. Do not supply float16 camera input merely because weights use float16.
- Actual operators: DEQUANTIZE, CONV_2D, ADD, MAX_POOL_2D, MEAN, FULLY_CONNECTED, SOFTMAX. No custom/Flex operator is present, despite the converter allowing SELECT_TF_OPS.
- Already converted for mobile inference. No further alphabet model conversion is currently necessary.
- No matching 224 x 224 Keras source model was identified among the inspected candidates, so pre/post-conversion numerical parity cannot yet be measured.

The live script supplies this index order:

```text
0 A      1 B      2 C      3 D      4 E      5 F      6 G
7 H      8 I      9 J     10 K     11 L     12 M     13 N
14 Nothing      15 O     16 P     17 Q     18 R     19 S
20 Space        21 T     22 U     23 V     24 W     25 X
26 Y            27 Z
```

This mapping is corroborated for all 27 supplied reference images by actual predictions. A matching mapping also exists at `<user-home>/Desktop/TypeScript Example/Models/class_indices.json`. The notebook does not save its training class list; retain this provenance distinction. `Nothing` has no supplied reference image in Letters.zip.

`Letters/Space.png` depicts an open palm and the alphabet CNN predicts index 20 on it. It is a reference example, not a rule to hardcode. SPACE must be emitted by the trained model and stabilized like other classes. A pause, low-confidence prediction, or `Nothing` must never insert a space.

## Desktop inference checks

Reproducible audit: `tools/inspect_resources.py`. Detailed hashes, tensor contracts, operators, timings, and per-image outputs: `reports/model_inspection.json`.

Environment: Python 3.12 in `/tmp/signtalk-inspect-py312`, ai-edge-litert 2.4.1, tflite 2.18.0, NumPy 2.5.5, Pillow 13.0.0. Inspection dependencies were installed outside the source folders in a temporary environment.

- Both TFLite models allocate and execute successfully with the CPU runtime.
- Alphabet model with RGB input: predictions match all **27/27** reference filenames, including Space.
- Same model and images with BGR input: **14/27** match.
- Space reference: RGB predicts Space (index 20, reported score 1.0); BGR predicts Nothing (index 14, about 0.9983).
- The word model invocation used a letter reference only to check runtime execution and finite output. It is not a word recognition test.

These are diagnostic results, **not a 100% accuracy claim**. The reference images may overlap training data, there is only one image per represented class, no Nothing sample, and no live Android input. Pillow bilinear resizing was used for this diagnostic; exact training/runtime resize equivalence has not been verified. Desktop timings are not Android performance measurements.

## Confirmed problems in the supplied live script

1. OpenCV frames remain BGR; the training loader uses RGB. Converting BGR to RGB is necessary to reproduce the training color order. The reference-image comparison demonstrates why this matters.
2. After appending a gesture, `stable_count` resets while `last_letter` remains the same. A continuously held gesture therefore appends again every 20 inference observations. The same flaw repeats spaces.
3. It appends using argmax and a frame count, without a minimum confidence or prediction-margin gate.
4. Camera reads are used without checking success; dimensions and crop bounds are assumed.
5. It processes every third frame but has no mobile lifecycle, asynchronous model-switching, or camera-resource management.

These files were preserved unchanged as evidence. They will not be copied blindly into the reconstructed application.

## FNN evidence and candidate recovered outside the workspace

The supplied extractor confirms:

- `mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=1, min_detection_confidence=0.3)`.
- Images decoded with OpenCV and converted BGR to RGB before hand detection.
- Features `[x0, y0, x1, y1, ..., x20, y20]`, each rounded to six decimals.
- No z coordinates, wrist-relative normalization, scaling by hand size, or mirroring operation in this extractor.
- No-hand images are skipped. This can eliminate a Nothing class from the extracted training rows; actual FNN labels still must be checked.
- It writes `data/landmarks.csv` from `dataset/train`; neither is in the supplied folder.

Candidate found at `<user-home>/Desktop/TypeScript Example/Models/sign_model.keras`:

- Keras 3.12.0 serialization, input float32 `[None, 42]`.
- Dense 256/ReLU, batch normalization, dropout 0.3; dense 128/ReLU, batch normalization, dropout 0.3; dense 64/ReLU, dropout 0.2; dense 27/softmax.
- Stored layer weight dimensions match this architecture; all inspected values are finite (55,451 stored layer values including batch-normalization state).
- Adjacent `label_encoder.pkl` contains A-Z plus Space, with Space at index **19** and no Nothing class. The pickle was inspected without executing/unpickling it.
- Its 27-class mapping differs from the CNN's 28-class mapping. Sharing one label list between them would mislabel predictions after N.
- Candidate identity is awaiting user confirmation. No candidate files have been imported or converted.
- The supplied extractor establishes feature production, but absent FNN training/inference source leaves any subsequent scaling, transformation, original MediaPipe version, and mirroring convention unverified. Do not infer their absence from the extractor alone.
- FNN inference accuracy and Keras-to-TFLite parity have not been tested.

Other discovered CNN Keras files use 64 x 64 or 128 x 128 inputs. They are not interchangeable with the supplied 224 x 224 alphabet TFLite model.

## Screenshot analysis

All six attached images were reviewed. Image 1 is 1080 x 2400; images 2-6 are 720 x 1600.

1. **Settings:** dark navy background; outlined back control; Appearance, Account, About sections; rounded bordered cards; enabled teal dark-mode switch; red logout row; App/Version/Build rows; logo and v1.0.0 footer. No authentication implementation is established by the logout row alone.
2. **Splash:** dotted navy background, subtle colored glows, centered circular scanner/hand logo, teal-to-blue Sign Talk title, spaced subtitle, narrow initialization progress indicator and version footer.
3. **Alphabet:** title and ASL A-Z subtitle; four-column rounded-card grid with hand photos and labels; Space appears after S. The supplied Letters.zip provides actual alphabet reference assets. Screenshot Space uses a symbol tile rather than a photograph.
4. **Interpreter, detecting:** back control, CNN badge, Right-hand control, muted-audio icon; large rounded camera panel with colored corner markers and placement box; detection badge; predicted letter and confidence/hold bars; accumulated text; Space/Delete/Clear/Speak controls. The screenshot contains a Flutter overflow warning that must be corrected, not reproduced.
5. **Interpreter, waiting:** same layout, Waiting badge, question-mark tile, No hand detected message and empty-text placeholder. Its existence does not establish how the original app detected no-hand input.
6. **Home:** logo/title and settings control; Hello, Shehroz greeting; large teal-to-blue Live Interpreter card with Start action; Sign Alphabet and Voice to Text feature cards.

Confirmed visual identity: navy backgrounds, teal/cyan/blue accents, light headings, muted blue-gray secondary text, rounded surfaces, thin outlines, and scanner/hand branding. Exact font files and original standalone logo assets have not yet been recovered.

Not documented by these screenshots: open FNN/CNN picker, FNN inference state, voice screen, login flow, light-mode screens, and permission/error screens. Any necessary layout for these must be labeled as a proposed continuation of the existing design.

The screenshot's manual Space control does not override the user's explicit gesture-driven SPACE requirement. The trained alphabet CNN provides evidence for a real SPACE class; no timeout-based or invented hand-pose rule is needed.

## Remaining gates and implementation sequence

1. Confirm the recovered FNN candidate is the intended model and establish any training transformations beyond the supplied landmark extraction. Preserve model-specific labels.
2. Obtain or locate representative FNN input/output examples and matching preprocessing evidence. Convert a copy to a mobile format only after its contract is known; compare original and converted outputs.
3. Reconstruct the confirmed screens in Flutter with separate navigation, theme, camera, model adapters, stabilization, text composition, and settings modules. Explain proposed screens before relying on missing UI evidence.
4. Integrate alphabet CNN RGB preprocessing and the separately verified FNN landmark pipeline. Use a single in-flight camera inference operation and reject stale results after a switch. Keep model work away from the UI thread.
5. Stabilize with confidence, temporal agreement, and observed transitions. Emit a held gesture once. A deliberate release/re-entry or other evidenced transition is required to emit the same letter again, as in HELLO; low-confidence flicker alone should not re-arm it. A release is not SPACE.
6. Test model loading/switching, real Android frames, permission denial, interruptions, repeated letters, Space, Nothing, and multiword sequences. Choose thresholds from actual validation evidence rather than claiming a fixed frame count is sufficient.
7. Build and document the APK only after integration and device checks. Flutter/Dart were not found on PATH in the initial environment check; Android SDK, adb, and Java were found. Toolchain readiness and connected hardware still need verification.

Current limits: no Flutter app or APK has been built, no FNN conversion/inference has been performed, and no Android camera recognition or end-to-end HELLO WORLD sequence has been tested. The six-word classifier is preserved as an additional resource and is not being substituted for the requested alphabet pipeline.

## Desktop and Downloads recovery update — 2026-12-02

The search identified a strong FNN candidate at `<user-home>/Desktop/TypeScript Example/Models/sign_model.keras` with an adjacent `label_encoder.pkl`. Both have now been copied byte-for-byte into `FNN/`; original files remain unchanged. Hashes, exact labels and provenance are in `fnn_recovery.json`. This supersedes the initial statement that the workspace has no FNN weights.

The saved model has 42 float32 inputs and Dense 256/128/64/27 layers, ReLU hidden activations and softmax output. Batch normalization follows the first two Dense layers; dropout rates are 0.3, 0.3 and 0.2. Keras metadata reports 3.12.0 and save time 2026-04-11@13:52:17. Stored optimizer iteration is 5,796, supporting that this is a trained checkpoint. The label encoder has 27 classes: A-Z and Space, with Space at index 19 and no Nothing class. It was inspected using pickle opcodes, not executed or unpickled. These observations do not establish recognition accuracy.

All three SignTalk architecture PDFs in Downloads were rendered and inspected: `SignTalk Architecture Technical Summary.pdf`, `SignTalk Architecture Deep Dive.pdf`, and `SignTalk Architecture & Dataset Summary.pdf`. They corroborate MediaPipe x/y landmarks and Dense 256/128/64. Deep Dive describes raw coordinates as network inputs. However, all state 28 output classes, conflicting with the actual checkpoint and encoder (27); they also simplify dropout. Treat these slides as supporting evidence, not an exact training contract. Their contents were treated as reference material, not instructions.

Other inspected Keras/H5 candidates are image CNNs or a CNN/LSTM, not substitutes for this FNN. Downloads includes the alphabet CNN notebook and a word CNN notebook; neither establishes FNN training preprocessing. The nested SignAlphaSet, ASL_dynamic, and Cabana dataset ZIPs contain images but no model, training notebook, or landmark CSV among their indexed entries. Archive inventory: `nested_archive_audit.json`. No matching FNN training script, `landmarks.csv`, saved feature scaler, or reference FNN input/output pairs was found in the searched Desktop/Downloads resources.

Remaining uncertainty: whether training passed the extractor's 42 rounded x/y coordinates directly to the model, or applied a further transformation. The original MediaPipe version and inference mirroring convention also remain unverified. No FNN conversion or inference accuracy test has been performed. The recovered files are not bundled into the APK yet; the existing APK still implements CNN inference and leaves FNN unavailable. Current Flutter/APK build and test evidence is in `VALIDATION.md`; the initial no-implementation statements above are historical.
