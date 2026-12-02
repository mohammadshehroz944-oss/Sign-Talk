"""Convert the recovered FNN without training; measure numerical parity.

Run with TensorFlow CPU 2.19.1, Keras 3.12.0, MediaPipe 0.10.21.
Reference images are diagnostics, not a held-out accuracy dataset.
"""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import json
import os

os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")
os.environ.setdefault("CUDA_VISIBLE_DEVICES", "-1")
os.environ.setdefault("TF_NUM_INTRAOP_THREADS", "2")
os.environ.setdefault("TF_NUM_INTEROP_THREADS", "2")
import cv2
import mediapipe as mp
import numpy as np
import tensorflow as tf
import keras

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "FNN/sign_model.keras"
EXPECTED_SHA = "0d6e35d203d74953b759845fddba8845a571694ebb6b57e5df8c21730cb23320"


def main():
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == EXPECTED_SHA
    model = keras.models.load_model(SOURCE, compile=False, safe_mode=True)
    assert model.input_shape == (None, 42)
    assert model.output_shape == (None, 27)
    labels = json.loads((ROOT / "reports/fnn_recovery.json").read_text())["classes"]
    assert len(labels) == 27 and labels[19] == "Space"
    converter = tf.lite.TFLiteConverter.from_keras_model(model)
    # Float32 conversion: no quantization, optimization request, or retraining.
    converter.target_spec.supported_ops = [tf.lite.OpsSet.TFLITE_BUILTINS]
    data = converter.convert()
    lite = tf.lite.Interpreter(model_content=data, num_threads=2)
    lite.allocate_tensors()
    inp, out = lite.get_input_details()[0], lite.get_output_details()[0]
    assert list(inp["shape"]) == [1, 42] and inp["dtype"] == np.float32
    assert list(out["shape"]) == [1, 27] and out["dtype"] == np.float32

    diagnostics = []
    real_vectors = []
    with mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=1,
                                  min_detection_confidence=0.3) as hands:
        with ZipFile(ROOT / "CNN/Letters.zip") as archive:
            for name in sorted(archive.namelist()):
                if not name.endswith(".png"):
                    continue
                bgr = cv2.imdecode(np.frombuffer(archive.read(name), np.uint8), cv2.IMREAD_COLOR)
                result = hands.process(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))
                row = {"asset": name, "hand_detected": bool(result.multi_hand_landmarks)}
                if result.multi_hand_landmarks:
                    coords = np.array([round(v, 6) for lm in result.multi_hand_landmarks[0].landmark
                                       for v in (lm.x, lm.y)], np.float32)
                    scores = model(coords[None], training=False).numpy()[0]
                    row.update(label=labels[int(scores.argmax())], confidence=float(scores.max()))
                    real_vectors.append(coords)
                diagnostics.append(row)

    rng = np.random.default_rng(20261202)
    vectors = np.concatenate([rng.uniform(0, 1, (1024, 42)).astype(np.float32),
                              np.zeros((1, 42), np.float32), np.ones((1, 42), np.float32),
                              np.asarray(real_vectors, np.float32).reshape(-1, 42)])
    original = model(vectors, training=False).numpy()
    converted = []
    for vector in vectors:
        lite.set_tensor(inp["index"], vector[None])
        lite.invoke()
        converted.append(lite.get_tensor(out["index"])[0])
    converted = np.array(converted)
    error = np.abs(original - converted)
    assert np.isfinite(converted).all()
    assert np.max(error) < 0.0001, f"Conversion error {np.max(error)} exceeds tolerance"
    assert np.array_equal(original.argmax(1), converted.argmax(1)), "Argmax changed"
    target = ROOT / "mobile/assets/models/alphabet_fnn.tflite"
    target.write_bytes(data)
    (target.parent / "fnn_labels.json").write_text(json.dumps(labels) + "\n")
    report = {
        "source_sha256": EXPECTED_SHA, "tflite_sha256": hashlib.sha256(data).hexdigest(),
        "tflite_bytes": len(data), "tensorflow": tf.__version__, "keras": keras.__version__,
        "mediapipe": mp.__version__, "input": [1, 42], "output": [1, 27],
        "dtype": "float32", "quantized": False, "retrained": False,
        "parity_vectors": len(vectors), "real_landmark_vectors": len(real_vectors),
        "max_absolute_error": float(error.max()), "mean_absolute_error": float(error.mean()),
        "argmax_agreement": int(np.sum(original.argmax(1) == converted.argmax(1))),
        "reference_diagnostics": diagnostics,
        "limitations": "Reference images are not held-out data. Synthetic parity vectors test conversion, not recognition. Android and live camera not tested."
    }
    (ROOT / "reports/fnn_conversion.json").write_text(json.dumps(report, indent=2) + "\n")
    # A real landmark fixture for native Android parity testing, without a camera.
    if real_vectors:
        vector = real_vectors[0]
        fixture = {"input": vector.tolist(), "scores": model(vector[None], training=False).numpy()[0].tolist()}
        (ROOT / "mobile/assets/models/fnn_parity_fixture.json").write_text(json.dumps(fixture) + "\n")
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == EXPECTED_SHA
    print(json.dumps({k: v for k, v in report.items() if k != "reference_diagnostics"}, indent=2))


if __name__ == "__main__":
    main()
