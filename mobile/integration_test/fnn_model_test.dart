import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:sign_talk/recognition/camera_frame.dart';
import 'package:sign_talk/recognition/model_worker.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android FNN output preserves the Keras landmark fixture', (
    _,
  ) async {
    final fixture =
        jsonDecode(
              await rootBundle.loadString(
                'assets/models/fnn_parity_fixture.json',
              ),
            )
            as Map;
    final input = (fixture['input'] as List)
        .cast<num>()
        .map((n) => n.toDouble())
        .toList();
    final expected = (fixture['scores'] as List).cast<num>();
    final interpreter = await Interpreter.fromAsset(
      'assets/models/alphabet_fnn.tflite',
    );
    try {
      final output = [List<double>.filled(27, 0)];
      interpreter.run([input], output);
      for (var i = 0; i < 27; i++) {
        expect(output[0][i], closeTo(expected[i].toDouble(), 0.0001));
      }
    } finally {
      interpreter.close();
    }
  });

  testWidgets(
    'real native landmark graph and FNN recognize A/SPACE and no hand',
    (_) async {
      final worker = await ModelWorker.load(kind: ModelKind.fnn);
      try {
        for (final label in ['A', 'Space']) {
          final data = await rootBundle.load('assets/letters/$label.png');
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          final image = (await codec.getNextFrame()).image;
          try {
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            final bytes = Uint8List.fromList(rgba.buffer.asUint8List());
            for (var i = 0; i < bytes.length; i += 4) {
              final red = bytes[i];
              bytes[i] = bytes[i + 2];
              bytes[i + 2] = red;
            }
            final result = await worker.predict(
              CameraFrame(
                width: image.width,
                height: image.height,
                rotation: 0,
                mirror: false,
                format: 'bgra8888',
                planes: [FramePlane(bytes, image.width * 4, 4)],
              ),
            );
            expect(result?.label, label);
            expect(result!.confidence, greaterThan(0.85));
          } finally {
            image.dispose();
            codec.dispose();
          }
        }
        final black = Uint8List(224 * 224 * 4);
        for (var i = 3; i < black.length; i += 4) {
          black[i] = 255;
        }
        expect(
          await worker.predict(
            CameraFrame(
              width: 224,
              height: 224,
              rotation: 0,
              mirror: false,
              format: 'bgra8888',
              planes: [FramePlane(black, 224 * 4, 4)],
            ),
          ),
          isNull,
        );
      } finally {
        await worker.close();
      }
      // Ensure closing the native FNN resources does not prevent loading CNN.
      final cnn = await ModelWorker.load(kind: ModelKind.cnn);
      await cnn.close();
    },
  );
}
