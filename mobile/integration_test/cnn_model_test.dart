import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sign_talk/recognition/camera_frame.dart';
import 'package:sign_talk/recognition/model_worker.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual Android CNN predicts supplied A and SPACE reference assets',
    (_) async {
      final worker = await ModelWorker.load();
      try {
        for (final label in ['A', 'Space']) {
          final data = await rootBundle.load('assets/letters/$label.png');
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          final image = (await codec.getNextFrame()).image;
          final rgba = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final bgra = Uint8List.fromList(rgba.buffer.asUint8List());
          for (var i = 0; i < bgra.length; i += 4) {
            final red = bgra[i];
            bgra[i] = bgra[i + 2];
            bgra[i + 2] = red;
          }
          final prediction = await worker.predict(
            CameraFrame(
              width: image.width,
              height: image.height,
              rotation: 0,
              mirror: false,
              format: 'bgra8888',
              planes: [FramePlane(bgra, image.width * 4, 4)],
            ),
          );
          expect(prediction?.label, label);
          expect(prediction!.confidence, greaterThan(0.85));
          image.dispose();
          codec.dispose();
        }
      } finally {
        await worker.close();
      }
    },
  );
}
