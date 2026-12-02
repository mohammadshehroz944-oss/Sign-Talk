import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'camera_frame.dart';
import 'prediction.dart';

enum ModelKind { cnn, fnn }

extension ModelKindLabel on ModelKind {
  String get label => this == ModelKind.cnn ? 'CNN' : 'FNN';
  String get description =>
      this == ModelKind.cnn ? 'CNN · Image Model' : 'FNN · Landmark Model';
}

abstract interface class RecognitionModel {
  bool get busy;
  Future<Prediction?> predict(CameraFrame frame);
  Future<void> close();
}

class ModelWorker implements RecognitionModel {
  ModelWorker._(
    this._isolate,
    this._port,
    this._replies,
    this._subscription,
    this.labels,
    this.kind,
  );
  final Isolate _isolate;
  final SendPort _port;
  final ReceivePort _replies;
  final StreamSubscription<dynamic> _subscription;
  final List<String> labels;
  final ModelKind kind;
  static const _landmarks = MethodChannel('sign_talk/landmarks');
  bool _extracting = false;
  Completer<Prediction>? _pending;
  final Completer<void> _shutdown = Completer<void>();
  bool _closed = false;
  bool _failed = false;
  @override
  bool get busy => _pending != null || _extracting;

  static Future<ModelWorker> load({ModelKind kind = ModelKind.cnn}) async {
    final fnn = kind == ModelKind.fnn;
    final model = await rootBundle.load(
      fnn
          ? 'assets/models/alphabet_fnn.tflite'
          : 'assets/models/alphabet_cnn.tflite',
    );
    final labels =
        (jsonDecode(
                  await rootBundle.loadString(
                    fnn
                        ? 'assets/models/fnn_labels.json'
                        : 'assets/models/alphabet_labels.json',
                  ),
                )
                as List)
            .cast<String>();
    final count = fnn ? 27 : 28;
    if (labels.length != count ||
        labels.toSet().length != count ||
        labels[fnn ? 19 : 20] != 'Space' ||
        (fnn ? labels.contains('Nothing') : labels[14] != 'Nothing')) {
      throw const FormatException(
        'Model labels do not match their saved mapping.',
      );
    }
    final replies = ReceivePort();
    final ready = Completer<SendPort>();
    ModelWorker? worker;
    final subscription = replies.listen((dynamic message) {
      if (message is SendPort) {
        if (!ready.isCompleted) ready.complete(message);
      } else if (message == 'closed') {
        final shutdown = worker?._shutdown;
        if (shutdown != null && !shutdown.isCompleted) shutdown.complete();
      } else if (message is List && message.first == 'result') {
        final pending = worker?._pending;
        worker?._pending = null;
        try {
          pending?.complete(
            Prediction.fromScores((message[1] as List).cast<double>(), labels),
          );
        } catch (e, st) {
          pending?.completeError(e, st);
        }
      } else {
        final error = StateError(
          message is List
              ? message.last.toString()
              : 'Inference worker stopped.',
        );
        if (!ready.isCompleted) ready.completeError(error);
        worker?._failed = true;
        if (message == null &&
            worker != null &&
            !worker._shutdown.isCompleted) {
          worker._shutdown.complete();
        }
        final pending = worker?._pending;
        worker?._pending = null;
        pending?.completeError(error);
      }
    });
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn(
        _workerMain,
        (
          replies.sendPort,
          model.buffer.asUint8List(model.offsetInBytes, model.lengthInBytes),
          kind,
        ),
        onError: replies.sendPort,
        onExit: replies.sendPort,
      );
      final port = await ready.future.timeout(const Duration(seconds: 30));
      worker = ModelWorker._(
        isolate,
        port,
        replies,
        subscription,
        labels,
        kind,
      );
      if (fnn) {
        await _landmarks
            .invokeMethod<void>('initialize')
            .timeout(const Duration(seconds: 30));
      }
      return worker;
    } catch (_) {
      if (worker != null) {
        await worker.close();
      } else {
        isolate?.kill(priority: Isolate.immediate);
        await subscription.cancel();
        replies.close();
      }
      if (fnn && worker == null) {
        try {
          await _landmarks
              .invokeMethod<void>('close')
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Null means the landmark detector saw no hand; it is not an FNN class.
  @override
  Future<Prediction?> predict(CameraFrame frame) async {
    if (_closed || _failed) {
      throw StateError('Model is unavailable. Please retry.');
    }
    if (busy) throw StateError('Inference already in progress.');
    if (kind == ModelKind.cnn) return _infer(frame);
    _extracting = true;
    try {
      final values = await _landmarks
          .invokeListMethod<double>('extract', {
            'width': frame.width,
            'height': frame.height,
            'rotation': frame.rotation,
            'mirror': frame.mirror,
            'format': frame.format,
            'planes': frame.planes
                .map(
                  (p) => {
                    'bytes': p.bytes,
                    'rowStride': p.rowStride,
                    'pixelStride': p.pixelStride,
                  },
                )
                .toList(),
          })
          .timeout(const Duration(seconds: 15));
      if (_closed) throw StateError('Model was closed.');
      if (values == null) return null;
      return await predictFeatures(values);
    } finally {
      _extracting = false;
    }
  }

  /// Also used to verify native TFLite parity with a saved real landmark vector.
  Future<Prediction> predictFeatures(List<double> values) {
    if (kind != ModelKind.fnn ||
        values.length != 42 ||
        values.any((v) => !v.isFinite)) {
      throw const FormatException(
        'Expected 42 finite x/y coordinates for FNN.',
      );
    }
    return _infer(Float32List.fromList(values));
  }

  Future<Prediction> _infer(Object input) {
    if (_closed || _failed) {
      return Future.error(StateError('Model is unavailable.'));
    }
    if (_pending != null) {
      return Future.error(StateError('Inference already in progress.'));
    }
    final pending = Completer<Prediction>();
    _pending = pending;
    _port.send(input);
    return pending.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        // Do not reuse a worker whose native invocation may still be running.
        unawaited(close());
        throw TimeoutException(
          'Model inference timed out. Restart the camera to retry.',
        );
      },
    );
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (kind == ModelKind.fnn) {
      try {
        await _landmarks
            .invokeMethod<void>('close')
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    _port.send('close');
    final pending = _pending;
    _pending = null;
    pending?.completeError(StateError('Model closed.'));
    // The close message runs after an in-flight invocation and frees tensors.
    try {
      await _shutdown.future.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      // A stuck native call cannot be reused. End the worker as a last resort.
    }
    await _subscription.cancel();
    _replies.close();
    _isolate.kill(priority: Isolate.beforeNextEvent);
  }
}

void _workerMain((SendPort, Uint8List, ModelKind) args) {
  final (reply, model, kind) = args;
  final fnn = kind == ModelKind.fnn;
  final count = fnn ? 27 : 28;
  Interpreter? interpreter;
  final inbox = ReceivePort();
  try {
    final options = InterpreterOptions()..threads = 2;
    try {
      interpreter = Interpreter.fromBuffer(model, options: options);
    } finally {
      options.delete();
    }
    final input = interpreter.getInputTensor(0);
    final output = interpreter.getOutputTensor(0);
    if (input.shape.join(',') != (fnn ? '1,42' : '1,224,224,3') ||
        output.shape.join(',') != '1,$count' ||
        input.type != TensorType.float32 ||
        output.type != TensorType.float32) {
      throw const FormatException('Unexpected model tensor shapes or types.');
    }
    reply.send(inbox.sendPort);
    inbox.listen((dynamic request) {
      if (request == 'close') {
        interpreter!.close();
        reply.send('closed');
        inbox.close();
        return;
      }
      try {
        final input = fnn
            ? request as Float32List
            : (request as CameraFrame).toRgbInput();
        final result = [List<double>.filled(count, 0)];
        interpreter!.run(input.buffer, result);
        reply.send(['result', result[0]]);
      } catch (error) {
        reply.send(['error', error.toString()]);
      }
    });
  } catch (error) {
    interpreter?.close();
    inbox.close();
    reply.send(['error', error.toString()]);
  }
}
