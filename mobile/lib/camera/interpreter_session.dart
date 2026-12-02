import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../recognition/camera_frame.dart';
import '../recognition/model_worker.dart';
import '../recognition/gesture_stabilizer.dart';
import '../recognition/prediction.dart';
import '../recognition/text_composer.dart';

enum SessionStatus { loading, ready, paused, error }

class InterpreterSession extends ChangeNotifier {
  InterpreterSession({
    Future<RecognitionModel> Function(ModelKind)? modelLoader,
  }) : _loadModel = modelLoader ?? ((kind) => ModelWorker.load(kind: kind));
  final Future<RecognitionModel> Function(ModelKind) _loadModel;
  CameraController? camera;
  RecognitionModel? _model;
  ModelKind selectedModel = ModelKind.cnn;
  bool switchingModel = false;
  bool noHandDetected = false;
  String? modelError;
  final stabilizer = GestureStabilizer();
  final composer = TextComposer();
  final Stopwatch _clock = Stopwatch()..start();
  Prediction? prediction;
  SessionStatus status = SessionStatus.loading;
  String? error;
  String? lastAccepted;
  int acceptedCount = 0;
  int _generation = 0;
  bool _active = false, _closed = false;
  bool _front = false;
  bool get front => _front;
  Future<void> _operations = Future.value();
  Future<void>? _inFlight;
  Duration _lastFrame = Duration.zero;

  void _notify() {
    if (!_closed) notifyListeners();
  }

  Future<void> setActive(bool active, {bool force = false}) {
    if (_closed || (_active == active && !force)) return _operations;
    _active = active;
    final generation = ++_generation;
    stabilizer.interrupt();
    prediction = null;
    noHandDetected = false;
    modelError = null;
    status = active ? SessionStatus.loading : SessionStatus.paused;
    error = null;
    _notify();
    _operations = _operations.then((_) async {
      await _release();
      if (_closed || !_active || generation != _generation) return;
      CameraController? next;
      RecognitionModel? model;
      try {
        model = await _loadModel(selectedModel);
        if (_closed || !_active || generation != _generation) {
          await model.close();
          return;
        }
        final descriptions = await availableCameras();
        if (descriptions.isEmpty) {
          throw StateError('No camera is available on this device.');
        }
        final desired = _front
            ? CameraLensDirection.front
            : CameraLensDirection.back;
        final description = descriptions.firstWhere(
          (c) => c.lensDirection == desired,
          orElse: () => descriptions.first,
        );
        _front = description.lensDirection == CameraLensDirection.front;
        next = CameraController(
          description,
          ResolutionPreset.medium,
          enableAudio: false,
          imageFormatGroup: ImageFormatGroup.yuv420,
        );
        await next.initialize();
        await next.lockCaptureOrientation(DeviceOrientation.portraitUp);
        if (_closed || !_active || generation != _generation) {
          await next.dispose();
          await model.close();
          return;
        }
        camera = next;
        _model = model;
        next.addListener(_cameraChanged);
        await next.startImageStream((image) => _frame(image, generation));
        if (_closed || !_active || generation != _generation) return;
        status = SessionStatus.ready;
        _notify();
      } catch (e) {
        if (camera == next) camera = null;
        if (_model == model) _model = null;
        try {
          await next?.dispose();
        } catch (_) {
          /* Initialization may have failed. */
        }
        await model?.close();
        if (_closed || generation != _generation) return;
        status = SessionStatus.error;
        error = _friendlyError(e);
        _notify();
      }
    });
    return _operations;
  }

  Future<void> flipCamera() {
    if (status != SessionStatus.ready) return Future.value();
    _front = !_front;
    return setActive(true, force: true);
  }

  /// Swap the real inference worker while preserving the running camera/text.
  /// Initialization failure retains the previous worker and selected model.
  Future<void> selectModel(ModelKind kind) {
    if (_closed ||
        switchingModel ||
        kind == selectedModel ||
        status != SessionStatus.ready) {
      return Future.value();
    }
    switchingModel = true;
    modelError = null;
    prediction = null;
    noHandDetected = false;
    stabilizer.interrupt();
    final generation = _generation;
    _notify();
    _operations = _operations.then((_) async {
      RecognitionModel? next;
      try {
        await _inFlight;
        if (_closed || !_active || generation != _generation) return;
        next = await _loadModel(kind);
        if (_closed || !_active || generation != _generation) {
          await next.close();
          return;
        }
        final previous = _model;
        _model = next;
        selectedModel = kind;
        await previous?.close();
      } catch (e) {
        if (!_closed && generation == _generation) {
          modelError = 'Could not load ${kind.label}: $e';
        }
      } finally {
        switchingModel = false;
        _notify();
      }
    });
    return _operations;
  }

  void _cameraChanged() {
    final current = camera;
    if (_closed ||
        !_active ||
        current == null ||
        !current.value.hasError ||
        status == SessionStatus.error) {
      return;
    }
    _generation++;
    status = SessionStatus.error;
    error =
        'Camera interrupted: ${current.value.errorDescription ?? 'Please retry.'}';
    prediction = null;
    stabilizer.interrupt();
    _notify();
  }

  void _frame(CameraImage image, int generation) {
    final model = _model, currentCamera = camera;
    if (_closed ||
        !_active ||
        generation != _generation ||
        status != SessionStatus.ready ||
        switchingModel ||
        model == null ||
        currentCamera == null ||
        _inFlight != null ||
        model.busy ||
        _clock.elapsed - _lastFrame < const Duration(milliseconds: 100)) {
      return;
    }
    _lastFrame = _clock.elapsed;
    final format =
        image.format.group == ImageFormatGroup.yuv420 &&
            image.planes.length == 1 &&
            image.format.raw == 17
        ? 'nv21'
        : image.format.group.name;
    final frame = CameraFrame(
      width: image.width,
      height: image.height,
      rotation: currentCamera.description.sensorOrientation,
      mirror: _front,
      format: format,
      planes: image.planes
          .map(
            (p) => FramePlane(
              Uint8List.fromList(p.bytes),
              p.bytesPerRow,
              p.bytesPerPixel ?? 1,
            ),
          )
          .toList(),
    );
    _inFlight = _predict(
      frame,
      model,
      generation,
    ).whenComplete(() => _inFlight = null);
  }

  Future<void> _predict(
    CameraFrame frame,
    RecognitionModel model,
    int generation,
  ) async {
    try {
      final result = await model.predict(frame);
      if (_closed ||
          !_active ||
          generation != _generation ||
          switchingModel ||
          model != _model) {
        return;
      }
      prediction = result;
      noHandDetected = result == null;
      if (result == null) stabilizer.observeNoHand(_clock.elapsed);
      final gesture = result == null
          ? null
          : stabilizer.observe(result, _clock.elapsed);
      if (gesture != null && composer.append(gesture)) {
        lastAccepted = gesture;
        acceptedCount++;
      }
      _notify();
    } catch (e) {
      if (_closed ||
          !_active ||
          generation != _generation ||
          switchingModel ||
          model != _model) {
        return;
      }
      status = SessionStatus.error;
      error = _friendlyError(e);
      prediction = null;
      noHandDetected = false;
      stabilizer.interrupt();
      _notify();
    }
  }

  void clear() {
    composer.clear();
    _notify();
  }

  void delete() {
    composer.delete();
    _notify();
  }

  Future<void> _release() async {
    final previous = camera;
    camera = null;
    previous?.removeListener(_cameraChanged);
    try {
      if (previous != null && previous.value.isStreamingImages) {
        await previous.stopImageStream();
      }
    } catch (_) {
      /* The OS may already have released an interrupted camera. */
    }
    try {
      await previous?.dispose();
    } catch (_) {
      /* Best-effort cleanup. */
    }
    await _inFlight;
    final model = _model;
    _model = null;
    await model?.close();
  }

  static String _friendlyError(Object error) {
    if (error is CameraException) {
      if (error.code.toLowerCase().contains('accessdenied')) {
        return 'Camera permission is needed to interpret signs. Allow Camera in Android app settings, then retry.';
      }
      return 'Camera unavailable: ${error.description ?? error.code}';
    }
    return 'Recognition could not start: $error';
  }

  @override
  void dispose() {
    _closed = true;
    _active = false;
    _generation++;
    _operations = _operations.then((_) => _release());
    super.dispose();
  }
}
