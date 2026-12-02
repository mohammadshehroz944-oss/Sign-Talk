"""Read-only model audit. Does not train, convert, or execute supplied notebooks.

Run with Python 3.12 and numpy, pillow, tflite, ai-edge-litert installed.
Writes inspection results to reports/model_inspection.json.
Reference images are UI assets, NOT an independent test dataset.
"""
from collections import Counter
from hashlib import sha256
from io import BytesIO
import json
from pathlib import Path
import time
from zipfile import ZipFile

import numpy as np
from PIL import Image
import tflite
from ai_edge_litert.interpreter import Interpreter


ROOT = Path(__file__).resolve().parents[1]
OP_NAMES = {v: k for k, v in vars(tflite.BuiltinOperator).items() if isinstance(v, int)}
TYPE_NAMES = {v: k for k, v in vars(tflite.TensorType).items() if isinstance(v, int)}


def tensor_details(tensor):
    return {
        "name": tensor["name"],
        "shape": tensor["shape"].tolist(),
        "shape_signature": tensor["shape_signature"].tolist(),
        "dtype": np.dtype(tensor["dtype"]).name,
        "quantization": list(tensor["quantization"]),
    }


def inspect_model(data):
    model = tflite.Model.GetRootAsModel(data, 0)
    graph = model.Subgraphs(0)
    codes = [OP_NAMES.get(model.OperatorCodes(i).BuiltinCode(), "UNKNOWN")
             for i in range(model.OperatorCodesLength())]
    operations = [codes[graph.Operators(i).OpcodeIndex()]
                  for i in range(graph.OperatorsLength())]
    interpreter = Interpreter(model_content=data, num_threads=2)
    interpreter.allocate_tensors()
    result = {
        "sha256": sha256(data).hexdigest(), "bytes": len(data),
        "inputs": [tensor_details(t) for t in interpreter.get_input_details()],
        "outputs": [tensor_details(t) for t in interpreter.get_output_details()],
        "operators": dict(Counter(operations)),
        "tensor_types": dict(Counter(TYPE_NAMES[graph.Tensors(i).Type()]
                                     for i in range(graph.TensorsLength()))),
        "metadata_names": [model.Metadata(i).Name().decode()
                           for i in range(model.MetadataLength())],
        "weight_shapes": {},
        "load_and_allocate": "passed",
    }
    for kind in ("CONV_2D", "FULLY_CONNECTED"):
        result["weight_shapes"][kind] = [
            graph.Tensors(graph.Operators(i).Inputs(1)).ShapeAsNumpy().tolist()
            for i, op in enumerate(operations) if op == kind
        ]
    return interpreter, result


def predict(interpreter, pixels):
    input_info = interpreter.get_input_details()[0]
    output_info = interpreter.get_output_details()[0]
    interpreter.set_tensor(input_info["index"], pixels[None, ...])
    start = time.perf_counter()
    interpreter.invoke()
    elapsed = (time.perf_counter() - start) * 1000
    scores = interpreter.get_tensor(output_info["index"])[0]
    if not np.isfinite(scores).all():
        raise ValueError("Non-finite model output")
    return {
        "argmax": int(scores.argmax()), "score": float(scores.max()),
        "sum": float(scores.sum()), "invoke_ms": elapsed,
    }


def main():
    inventory = {
        str(p.relative_to(ROOT)): {"bytes": p.stat().st_size,
                                   "sha256": sha256(p.read_bytes()).hexdigest()}
        for folder in ("CNN", "FNN")
        for p in sorted((ROOT / folder).iterdir()) if p.is_file()
    }
    with ZipFile(ROOT / "CNN/sign_cnn_model.zip") as archive:
        letter_data = archive.read("sign_cnn_model.tflite")
    letter, letter_result = inspect_model(letter_data)
    word, word_result = inspect_model((ROOT / "CNN/word_cnn_model.tflite").read_bytes())

    # Read the label list from the supplied source without executing it.
    import ast
    tree = ast.parse((ROOT / "FNN/predict_live.py").read_text())
    labels = next(ast.literal_eval(node.value) for node in tree.body
                  if isinstance(node, ast.Assign)
                  and any(isinstance(t, ast.Name) and t.id == "label" for t in node.targets))
    if len(labels) != letter.get_output_details()[0]["shape"][-1]:
        raise ValueError("Live script label count does not match letter model")
    letter_result["labels_from_live_script"] = labels
    letter_result["label_binding_status"] = "Script evidence; not embedded training class metadata"
    word_result["class_indices"] = json.loads((ROOT / "CNN/word_class_indices.json").read_text())

    diagnostics = []
    with ZipFile(ROOT / "CNN/Letters.zip") as archive:
        for name in sorted(archive.namelist()):
            if not name.lower().endswith(".png"):
                continue
            with Image.open(BytesIO(archive.read(name))) as source:
                # Diagnostic resize only; this is not a validation of training resize parity.
                pixels = np.asarray(source.convert("RGB").resize(
                    (224, 224), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0
            row = {"reference_asset": name}
            for channel_order, sample in (("RGB", pixels), ("BGR", pixels[..., ::-1].copy())):
                result = predict(letter, sample)
                result["predicted_label_using_script_mapping"] = labels[result["argmax"]]
                row[channel_order] = result
            diagnostics.append(row)
            if Path(name).stem == "A":
                word_result["invocation_smoke_test"] = predict(word, pixels)
                word_result["smoke_test_limit"] = "Letter A UI asset; no word recognition accuracy claim"

    letter_result["reference_diagnostics"] = diagnostics
    letter_result["diagnostic_limit"] = (
        "UI reference assets with Pillow bilinear resizing. Not held-out accuracy, "
        "not camera validation, not proof of exact TensorFlow resize parity. "
        "BGR comparison investigates supplied live script's RGB/BGR discrepancy."
    )
    report = {"source_files": inventory, "letter_cnn": letter_result, "word_cnn": word_result}
    destination = ROOT / "reports/model_inspection.json"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(report, indent=2) + "\n")
    print(f"Saved {destination}")
    for order in ("RGB", "BGR"):
        matches = sum(Path(r["reference_asset"]).stem ==
                      r[order]["predicted_label_using_script_mapping"] for r in diagnostics)
        print(f"{order}: {matches}/{len(diagnostics)} reference filenames matched (diagnostic only)")
    print("Space asset:", next(r for r in diagnostics if Path(r["reference_asset"]).stem == "Space"))


if __name__ == "__main__":
    main()
