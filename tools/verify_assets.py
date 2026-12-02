"""Verify published model/graph assets using only Python's standard library.

Does not execute pickle data, models, notebooks, or training scripts.
Run from any directory: python3 tools/verify_assets.py
"""
import ast
from hashlib import sha256
import json
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]


def read_json(path):
    return json.loads((ROOT / path).read_text())


def check_hash(path, expected):
    actual = sha256((ROOT / path).read_bytes()).hexdigest()
    if actual != expected:
        raise ValueError(f"Asset hash mismatch: {path}")


def verify():
    count = 0
    # Original resources are immutable evidence, including their line endings.
    for path, evidence in read_json('reports/model_inspection.json')['source_files'].items():
        check_hash(path, evidence['sha256'])
        count += 1
    recovery = read_json('reports/fnn_recovery.json')
    for evidence in recovery['files']:
        path = Path('FNN') / Path(evidence['recovered']).name
        check_hash(path, evidence['sha256'])
        count += 1
    with ZipFile(ROOT / 'CNN/sign_cnn_model.zip') as archive:
        original = archive.read('sign_cnn_model.tflite')
    if original != (ROOT / 'mobile/assets/models/alphabet_cnn.tflite').read_bytes():
        raise ValueError('Bundled CNN differs from the original archive')
    count += 1
    check_hash('mobile/assets/models/alphabet_fnn.tflite',
               read_json('reports/fnn_conversion.json')['tflite_sha256'])
    count += 1
    graph = read_json('reports/legacy_hands_export.json')
    check_hash('mobile/android/app/src/main/assets/legacy_hands.binarypb', graph['graph_sha256'])
    count += 1
    for resource in graph['resources']:
        check_hash(Path('mobile/android/app/src/main/assets') / resource['asset'], resource['sha256'])
        count += 1

    # Read the original CNN label literal without running its camera script.
    tree = ast.parse((ROOT / 'FNN/predict_live.py').read_text())
    cnn_labels = next(ast.literal_eval(node.value) for node in tree.body
                      if isinstance(node, ast.Assign) and any(
                          isinstance(t, ast.Name) and t.id == 'label' for t in node.targets))
    if read_json('mobile/assets/models/alphabet_labels.json') != cnn_labels:
        raise ValueError('CNN labels differ from the preserved mapping')
    fnn_labels = read_json('mobile/assets/models/fnn_labels.json')
    if fnn_labels != recovery['classes']:
        raise ValueError('FNN labels differ from the recovered encoder mapping')
    if not (len(fnn_labels) == 27 and fnn_labels[19] == 'Space' and
            'Nothing' not in fnn_labels and len(cnn_labels) == 28 and
            cnn_labels[20] == 'Space' and cnn_labels[14] == 'Nothing'):
        raise ValueError('Invalid SPACE/Nothing class contract')
    return {'hash_verified_files': count, 'label_mappings': 2, 'result': 'passed'}


if __name__ == '__main__':
    print(json.dumps(verify(), indent=2))
