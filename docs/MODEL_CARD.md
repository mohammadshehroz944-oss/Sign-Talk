# Model card and measured limitations

## Intended use

Academic reconstruction of Sign Talk's alphabet-to-text pipeline on Android. The app recognizes individual classes supported by the supplied models. It does not implement full grammatical sign-language translation or infer missing letters with a language model.

## Preserved models

- **Alphabet CNN:** supplied `CNN/sign_cnn_model.zip`; deployed as `mobile/assets/models/alphabet_cnn.tflite`. RGB 224 × 224, float32 / 255; 28 classes with Nothing=14 and Space=20. SHA-256: `522ded722607070c158dff13328a43a93bd2031cbc572498bb93bdd57ea0139a`.
- **FNN:** recovered `FNN/sign_model.keras`, with `FNN/label_encoder.pkl`. 42 float32 inputs, Dense 256/128/64 hidden layers, 27 softmax outputs, Space=19, no Nothing class. Original checkpoint SHA-256: `0d6e35d203d74953b759845fddba8845a571694ebb6b57e5df8c21730cb23320`.
- **FNN mobile conversion:** float32 TFLite, no quantization or retraining; SHA-256: `c62717f5b4cc497b1eb88b6e48d096a6349f0330283a08c9a5dc9e93838fcd67`.

The user confirmed direct training input from the extracted coordinates. MediaPipe supplies 21 ordered x/y pairs, rounded to six decimals. No extra scaler, wrist subtraction, hand-size normalization, or z coordinate is introduced. Coordinates depend on hand position and framing, so camera composition can affect this model.

## Evaluation evidence

| Check | Observed result | What it establishes |
| --- | --- | --- |
| FNN Keras/TFLite comparison | 1,053/1,053 matching argmax; max score error 0.00000473857 | Numerical conversion fidelity on the tested vectors |
| Legacy graph export | Identical rounded coordinates for 27 pictures; blank image has no hand | Python CPU equivalence of the exported graph |
| CNN reference pictures | 27/27 matching filenames with RGB preprocessing | Limited reference diagnostic |
| Original FNN reference pictures | 14/27 matching filenames, including SPACE | Limited reference diagnostic; substantial errors remain |
| Live Android gestures | Not tested | No claim of device recognition accuracy |

The reference set has one supplied picture per alphabet letter plus SPACE, no Nothing image, and no proven independence from training. It is not an accuracy benchmark. Several FNN errors have high softmax confidence, so the displayed score is not a guarantee of correctness. Do not describe the app as “100% accurate” based on the CNN reference result.

The original FNN training script, exact training dataset/split, and training MediaPipe version remain unavailable. Python MediaPipe 0.10.21 reproduces the supplied extraction API. Android uses the exported legacy graph with byte-identical model resources from MediaPipe 0.10.20. Native Android execution and the camera adaptation still require device validation.

## FNN reference outputs

These are outputs of the original Keras FNN using the original coordinate extraction method, before conversion:

| Reference label | Predicted label | Softmax score | Match |
| --- | --- | ---: | --- |
| A | A | 0.9993 | Yes |
| B | B | 0.9968 | Yes |
| C | C | 0.6960 | Yes |
| D | O | 0.9859 | No |
| E | O | 0.5289 | No |
| F | F | 1.0000 | Yes |
| G | A | 0.9843 | No |
| H | C | 0.7576 | No |
| I | I | 1.0000 | Yes |
| J | J | 1.0000 | Yes |
| K | R | 0.9907 | No |
| L | L | 0.9999 | Yes |
| M | S | 0.9785 | No |
| N | A | 0.9952 | No |
| O | E | 0.5897 | No |
| P | N | 0.9996 | No |
| Q | N | 0.9999 | No |
| R | R | 1.0000 | Yes |
| S | A | 0.9994 | No |
| Space | Space | 1.0000 | Yes |
| T | A | 0.7747 | No |
| U | R | 0.9204 | No |
| V | V | 0.9899 | Yes |
| W | W | 1.0000 | Yes |
| X | X | 0.9940 | Yes |
| Y | Y | 0.9997 | Yes |
| Z | Z | 1.0000 | Yes |

## Known boundaries

- No learned Nothing class exists in the FNN. Detector-confirmed absence is handled separately to release held letters; absence never creates SPACE.
- Repeated letters require an observed release or transition. Holding the same static sign continuously cannot indicate whether the user intends one or two copies.
- Motion-dependent signs are represented only as the supplied classifier learned them; there is no newly trained temporal model.
- Live thresholds, performance, lighting, handedness, and sensor color/orientation behavior remain uncalibrated on a physical phone.
- The six-word CNN is a separate preserved resource and is not used to fabricate alphabet output.

## What remains for accuracy improvement

Obtain the original FNN training notebook/CSV, exact extraction-library version, and a representative labeled validation set. Compare the recovered checkpoint on those samples and investigate framing/version effects before proposing changes. Any retraining, replacement classifier, or preprocessing modification requires a separate decision; none was performed for repository preparation.

Reproducible scripts and per-sample records: [FNN integration](../reports/FNN_INTEGRATION.md), [conversion results](../reports/fnn_conversion.json), [legacy graph comparison](../reports/legacy_graph_parity.json), and [CNN diagnostics](../reports/model_inspection.json).
