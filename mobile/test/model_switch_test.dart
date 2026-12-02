import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_talk/camera/interpreter_session.dart';
import 'package:sign_talk/recognition/camera_frame.dart';
import 'package:sign_talk/recognition/model_worker.dart';
import 'package:sign_talk/recognition/prediction.dart';

// Resource lifecycle test double. It never produces a recognition prediction.
class TrackedModel implements RecognitionModel {
  int closes = 0;
  @override
  bool get busy => false;
  @override
  Future<Prediction?> predict(CameraFrame frame) => throw UnimplementedError();
  @override
  Future<void> close() async {
    closes++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<InterpreterSession> readySession(
    Future<RecognitionModel> Function(ModelKind) loader,
  ) async {
    var first = true;
    final session = InterpreterSession(
      modelLoader: (kind) {
        if (first) {
          first = false;
          // Enter active lifecycle without needing a device camera in this test.
          throw StateError('No hardware in unit test');
        }
        return loader(kind);
      },
    );
    await session.setActive(true);
    session.status = SessionStatus.ready;
    return session;
  }

  test(
    'switch waits for loading, preserves text, and closes replaced workers',
    () async {
      final pending = Completer<RecognitionModel>();
      final fnn = TrackedModel(), cnn = TrackedModel();
      final session = await readySession(
        (kind) => kind == ModelKind.fnn ? pending.future : Future.value(cnn),
      );
      session.composer.append('H');
      final switching = session.selectModel(ModelKind.fnn);
      expect(session.switchingModel, isTrue);
      expect(session.selectedModel, ModelKind.cnn);
      pending.complete(fnn);
      await switching;
      expect(session.selectedModel, ModelKind.fnn);
      expect(session.composer.text, 'H');
      await session.selectModel(ModelKind.cnn);
      expect(fnn.closes, 1);
      expect(session.selectedModel, ModelKind.cnn);
      await session.setActive(false);
      expect(cnn.closes, 1);
      session.dispose();
    },
  );

  test('failed switch preserves current worker and selected model', () async {
    final fnn = TrackedModel();
    final session = await readySession((kind) async {
      if (kind == ModelKind.cnn) throw StateError('Cannot load model');
      return fnn;
    });
    await session.selectModel(ModelKind.fnn);
    await session.selectModel(ModelKind.cnn);
    expect(session.selectedModel, ModelKind.fnn);
    expect(session.status, SessionStatus.ready);
    expect(session.switchingModel, isFalse);
    expect(session.modelError, contains('Cannot load model'));
    expect(fnn.closes, 0);
    await session.setActive(false);
    expect(fnn.closes, 1);
    session.dispose();
  });

  test('backgrounding during loading discards the late worker', () async {
    final pending = Completer<RecognitionModel>();
    final started = Completer<void>();
    final fnn = TrackedModel();
    final session = await readySession((kind) {
      started.complete();
      return pending.future;
    });
    final switching = session.selectModel(ModelKind.fnn);
    await started.future;
    final paused = session.setActive(false);
    pending.complete(fnn);
    await switching;
    await paused;
    expect(fnn.closes, 1);
    expect(session.selectedModel, ModelKind.cnn);
    expect(session.status, SessionStatus.paused);
    session.dispose();
  });
}
