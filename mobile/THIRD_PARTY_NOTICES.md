# MediaPipe landmark resources

The Android application includes Google's MediaPipe palm and hand-landmark models, handedness labels, and a CPU graph exported from MediaPipe 0.10.21. These extract hand coordinates for the user's own FNN; they do not replace the user's sign classifier.

Source: https://github.com/google-ai-edge/mediapipe/tree/v0.10.21/mediapipe/modules

MediaPipe is distributed under the Apache License 2.0: https://www.apache.org/licenses/LICENSE-2.0

The exported graph changes only asset paths. Resource hashes and original paths are recorded in `../reports/legacy_hands_export.json`. The Android runtime dependency is `com.google.mediapipe:hands:0.10.20`.

Other Flutter/Android dependencies retain their own licenses and notices. The FNN and CNN checkpoints are the user's supplied project resources.
