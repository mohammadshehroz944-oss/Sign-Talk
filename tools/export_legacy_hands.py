"""Export the supplied extractor's resolved MediaPipe CPU graph for Android.

Only resource paths change. Graph options and model bytes are preserved.
MediaPipe 0.10.21 is the recovered validation version; original training version
was not recorded in the supplied source.
"""
from pathlib import Path
import hashlib
import json
import re
import mediapipe as mp
from google.protobuf import text_format
from mediapipe.framework import calculator_pb2

ROOT = Path(__file__).resolve().parents[1]
assets = ROOT / 'mobile/android/app/src/main/assets'
models = assets / 'legacy_models'
models.mkdir(parents=True, exist_ok=True)
package_root = Path(mp.__file__).parent.parent
with mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=1,
                              min_detection_confidence=0.3) as hands:
    original = hands._graph.text_config
    (ROOT / 'reports/legacy_hands_original.pbtxt').write_text(original)
paths = sorted(set(re.findall(r'"(mediapipe/[^"\n]+\.(?:tflite|txt))"', original)))
converted = original
resources = []
for path in paths:
    data = (package_root / path).read_bytes()
    name = Path(path).name
    (models / name).write_bytes(data)
    converted = converted.replace(path, 'legacy_models/' + name)
    resources.append({'source': path, 'asset': 'legacy_models/' + name,
                      'sha256': hashlib.sha256(data).hexdigest()})
config = text_format.Parse(converted, calculator_pb2.CalculatorGraphConfig())
data = config.SerializeToString()
(assets / 'legacy_hands.binarypb').write_bytes(data)
(ROOT / 'reports/legacy_hands_android.pbtxt').write_text(converted)
report = {'python_mediapipe': mp.__version__, 'android_mediapipe': '0.10.20',
          'graph_sha256': hashlib.sha256(data).hexdigest(), 'resources': resources,
          'options': {'static_image_mode': True, 'max_num_hands': 1,
                      'model_complexity': 1, 'min_detection_confidence': 0.3},
          'changes': 'Only model and label asset paths changed; no graph thresholds, model weights, or feature normalization changed.',
          'limitations': 'Original training MediaPipe version unknown. Android native graph must still be tested on a device.'}
(ROOT / 'reports/legacy_hands_export.json').write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report, indent=2))
