"""Verify the exported graph against legacy Hands on real reference images."""
from pathlib import Path
from zipfile import ZipFile
import json
import cv2
import mediapipe as mp
import numpy as np
from mediapipe.framework import calculator_pb2

ROOT = Path(__file__).resolve().parents[1]
assets = ROOT / 'mobile/android/app/src/main/assets'
samples = []
with mp.solutions.hands.Hands(static_image_mode=True, max_num_hands=1,
                              min_detection_confidence=0.3) as hands:
    with ZipFile(ROOT / 'CNN/Letters.zip') as archive:
        for name in sorted(archive.namelist()):
            if not name.endswith('.png'): continue
            bgr = cv2.imdecode(np.frombuffer(archive.read(name), np.uint8), cv2.IMREAD_COLOR)
            rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
            result = hands.process(rgb)
            points = None if not result.multi_hand_landmarks else [
                round(v, 6) for p in result.multi_hand_landmarks[0].landmark for v in (p.x, p.y)]
            samples.append((name, rgb, points))
samples.append(('black_no_hand', np.zeros((224, 224, 3), np.uint8), None))
mp.resource_util.set_resource_dir(str(assets))
config = calculator_pb2.CalculatorGraphConfig()
config.ParseFromString((assets / 'legacy_hands.binarypb').read_bytes())
graph = mp.CalculatorGraph(graph_config=config)
received = []
def receive(stream, packet):
    if not packet.is_empty():
        received.extend(mp.packet_getter.get_proto_list(packet))
graph.observe_output_stream('multi_hand_landmarks', receive)
graph.start_run({'num_hands': mp.packet_creator.create_int(1),
                 'model_complexity': mp.packet_creator.create_int(1),
                 'use_prev_landmarks': mp.packet_creator.create_bool(False)})
rows = []
try:
    for i, (name, rgb, expected) in enumerate(samples):
        received.clear()
        packet = mp.packet_creator.create_image_frame(image_format=mp.ImageFormat.SRGB, data=rgb)
        graph.add_packet_to_input_stream('image', packet.at((i + 1) * 33333))
        graph.wait_until_idle()
        actual = None if not received else [round(v, 6) for p in received[0].landmark for v in (p.x, p.y)]
        assert (expected is None) == (actual is None), name
        diff = 0.0 if actual is None else float(np.max(np.abs(np.array(expected)-actual)))
        assert diff <= 0.00001, (name, diff)
        rows.append({'asset': name, 'max_coordinate_difference': diff, 'hand_detected': actual is not None})
finally:
    graph.close()
report = {'reference_images': 27, 'no_hand_samples': 1, 'rows': rows,
          'max_coordinate_difference': max(row['max_coordinate_difference'] for row in rows),
          'result': 'passed', 'limitation': 'Python CPU graph parity, not proof of Android JNI or camera behavior.'}
(ROOT / 'reports/legacy_graph_parity.json').write_text(json.dumps(report, indent=2)+'\n')
print(json.dumps(report, indent=2))
