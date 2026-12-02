"""Compare legacy Python Hands with the Android-selected Tasks model on references."""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import json
import os
os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")
import cv2
import mediapipe as mp
import numpy as np
import tensorflow as tf

ROOT = Path(__file__).resolve().parents[1]
# Rejected comparison candidate, not bundled in the app.
task_path = Path(os.environ.get('SIGNTALK_TASK_CANDIDATE', '/tmp/signtalk-hand_landmarker.task'))
labels = json.loads((ROOT / 'mobile/assets/models/fnn_labels.json').read_text())
lite = tf.lite.Interpreter(model_path=str(ROOT / 'mobile/assets/models/alphabet_fnn.tflite'), num_threads=2)
lite.allocate_tensors()
inp, out = lite.get_input_details()[0], lite.get_output_details()[0]

def scores(points):
    data = np.array([[round(v, 6) for p in points for v in (p.x, p.y)]], np.float32)
    lite.set_tensor(inp['index'], data)
    lite.invoke()
    values = lite.get_tensor(out['index'])[0]
    return data, {'label': labels[int(values.argmax())], 'confidence': float(values.max())}

options = mp.tasks.vision.HandLandmarkerOptions(
    base_options=mp.tasks.BaseOptions(model_asset_path=str(task_path)),
    running_mode=mp.tasks.vision.RunningMode.IMAGE,
    num_hands=1, min_hand_detection_confidence=0.3, min_hand_presence_confidence=0.5)
rows = []
with mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=1,
                              min_detection_confidence=0.3) as legacy, \
        mp.tasks.vision.HandLandmarker.create_from_options(options) as tasks:
    with ZipFile(ROOT / 'CNN/Letters.zip') as z:
        for name in sorted(z.namelist()):
            if not name.endswith('.png'): continue
            bgr = cv2.imdecode(np.frombuffer(z.read(name), np.uint8), cv2.IMREAD_COLOR)
            rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
            a = legacy.process(rgb)
            b = tasks.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb))
            row = {'asset': name, 'dimensions': list(rgb.shape),
                   'legacy_hand': bool(a.multi_hand_landmarks), 'tasks_hand': bool(b.hand_landmarks)}
            if a.multi_hand_landmarks and b.hand_landmarks:
                av, row['legacy_prediction'] = scores(a.multi_hand_landmarks[0].landmark)
                bv, row['tasks_prediction'] = scores(b.hand_landmarks[0])
                row['max_coordinate_difference'] = float(np.max(np.abs(av - bv)))
            rows.append(row)
report = {'mediapipe_python': mp.__version__,
          'candidate_dependency': 'com.google.mediapipe:tasks-vision:0.10.21',
          'selected_for_app': False,
          'task_sha256': hashlib.sha256(task_path.read_bytes()).hexdigest(),
          'task_source': 'https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task',
          'rows': rows,
          'limitations': 'CPU Python comparison only. Tasks and legacy graphs are not identical. Android native results and live camera performance still require device validation.'}
(ROOT / 'reports/landmark_pipeline_comparison.json').write_text(json.dumps(report, indent=2)+'\n')
for row in rows: print(Path(row['asset']).stem, row.get('legacy_prediction'), row.get('tasks_prediction'), row.get('max_coordinate_difference'))
