import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:sign_talk/recognition/camera_frame.dart';
import 'package:sign_talk/recognition/gesture_stabilizer.dart';
import 'package:sign_talk/recognition/prediction.dart';
import 'package:sign_talk/recognition/text_composer.dart';

void main() {
  group('Gesture-driven text', () {
    late GestureStabilizer stabilizer;
    late TextComposer composer;
    late int milliseconds;
    void hold(
      String label, {
      int frames = 10,
      double confidence = 0.99,
      double margin = 0.9,
    }) {
      for (var i = 0; i < frames; i++) {
        final emitted = stabilizer.observe(
          Prediction(label, confidence, margin),
          Duration(milliseconds: milliseconds),
        );
        milliseconds += 100;
        if (emitted != null) composer.append(emitted);
      }
    }

    setUp(() {
      stabilizer = GestureStabilizer();
      composer = TextComposer();
      milliseconds = 0;
    });
    test('a long held letter and a long held Space emit only once', () {
      hold('A', frames: 100);
      hold('Space', frames: 100);
      expect(composer.text, 'A ');
    });
    test('HELLO WORLD requires a release for the second L', () {
      for (final sign in [
        'H',
        'E',
        'L',
        'Nothing',
        'L',
        'O',
        'Space',
        'W',
        'O',
        'R',
        'L',
        'D',
      ]) {
        hold(sign);
      }
      expect(composer.text, 'HELLO WORLD');
    });
    test(
      'detector absence permits repeated letters but never creates spaces',
      () {
        hold('L');
        // A single missed detection cannot re-arm a held gesture.
        stabilizer.observeNoHand(Duration(milliseconds: milliseconds));
        milliseconds += 100;
        hold('L');
        expect(composer.text, 'L');
        for (var i = 0; i < 8; i++) {
          stabilizer.observeNoHand(Duration(milliseconds: milliseconds));
          milliseconds += 100;
        }
        expect(composer.text, 'L');
        hold('L');
        expect(composer.text, 'LL');
        hold('Space');
        hold('Space');
        expect(composer.text, 'LL ');
      },
    );
    test(
      'low-confidence flicker cannot release a letter or insert a space',
      () {
        hold('L');
        hold('Nothing', confidence: 0.6);
        hold('L');
        hold('Space', confidence: 0.8);
        hold('Space', frames: 2);
        hold('L');
        expect(composer.text, 'L');
      },
    );
    test(
      'brief high-confidence transition cannot add an accidental letter',
      () {
        hold('H');
        hold('B', frames: 2);
        hold('H');
        expect(composer.text, 'H');
      },
    );
    test('confidence without class separation is not accepted', () {
      hold('A', margin: 0.1);
      expect(composer.text, isEmpty);
    });
    test('a pause does not produce a space or duplicate the held letter', () {
      hold('A');
      milliseconds += 10000;
      hold('A');
      expect(composer.text, 'A');
    });
    test('sparse samples cannot accumulate stability across long gaps', () {
      for (var i = 0; i < 10; i++) {
        hold('A', frames: 1);
        milliseconds += 1000;
      }
      expect(composer.text, isEmpty);
    });
    test(
      'stable no-sign release re-arms same letter without inserting text',
      () {
        hold('A');
        hold('Nothing');
        hold('A');
        expect(composer.text, 'AA');
      },
    );
    test('clear and lifecycle interruption do not re-emit a held sign', () {
      hold('A');
      composer.clear();
      stabilizer.interrupt();
      hold('A');
      expect(composer.text, isEmpty);
    });
    test('text ignores leading, repeated spaces, and unknown labels', () {
      for (final label in [
        'Space',
        'Nothing',
        'Hello',
        'A',
        'Space',
        'Space',
        'B',
      ]) {
        composer.append(label);
      }
      expect(composer.text, 'A B');
      composer.delete();
      expect(composer.text, 'A ');
      composer.clear();
      composer.delete();
      expect(composer.text, '');
    });
  });

  test(
    'probability decoding preserves label order and rejects malformed output',
    () {
      final p = Prediction.fromScores([0.1, 0.9], ['A', 'Space']);
      expect(p.label, 'Space');
      expect(p.margin, closeTo(0.8, 1e-6));
      for (final scores in [
        [double.nan, 0.9],
        [1.0],
        [0.2, 0.2],
        [-0.1, 1.1],
      ]) {
        expect(
          () => Prediction.fromScores(scores, ['A', 'Space']),
          throwsFormatException,
        );
      }
    },
  );

  group('Camera preprocessing', () {
    CameraFrame bgra({int rotation = 0, bool mirror = false}) => CameraFrame(
      width: 2,
      height: 2,
      rotation: rotation,
      mirror: mirror,
      format: 'bgra8888',
      planes: [
        FramePlane(
          Uint8List.fromList([
            0,
            0,
            255,
            255,
            0,
            255,
            0,
            255,
            99,
            99,
            99,
            99,
            255,
            0,
            0,
            255,
            255,
            255,
            255,
            255,
            99,
            99,
            99,
            99,
          ]),
          12,
          4,
        ),
      ],
    );
    test('RGB channel order, normalization, and padded row strides', () {
      expect(
        bgra().toRgbInput(size: 2),
        orderedEquals([1, 0, 0, 0, 1, 0, 0, 0, 1, 1, 1, 1]),
      );
    });
    test('90-degree orientation and mirroring', () {
      expect(
        bgra(rotation: 90).toRgbInput(size: 2),
        orderedEquals([0, 0, 1, 1, 0, 0, 1, 1, 1, 0, 1, 0]),
      );
      expect(
        bgra(rotation: 90, mirror: true).toRgbInput(size: 2),
        orderedEquals([1, 0, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1]),
      );
    });
    test('180 and 270 degree sensor orientations', () {
      expect(
        bgra(rotation: 180).toRgbInput(size: 2),
        orderedEquals([1, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0]),
      );
      expect(
        bgra(rotation: 270).toRgbInput(size: 2),
        orderedEquals([0, 1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 1]),
      );
    });
    test('bilinear resize averages actual image colors', () {
      expect(bgra().toRgbInput(size: 1), orderedEquals([0.5, 0.5, 0.5]));
    });
    test(
      'YUV420 and NV21 give black and white with correct chroma strides',
      () {
        final y = Uint8List.fromList([16, 235, 99, 99, 235, 16, 99, 99]);
        final frame = CameraFrame(
          width: 2,
          height: 2,
          rotation: 0,
          mirror: false,
          format: 'yuv420',
          planes: [
            FramePlane(y, 4, 1),
            FramePlane(Uint8List.fromList([128, 77]), 2, 2),
            FramePlane(Uint8List.fromList([128, 66]), 2, 2),
          ],
        );
        final out = frame.toRgbInput(size: 2);
        expect(out[0], 0);
        expect(out[3], closeTo(1, 1e-5));
        expect(out[9], 0);
        final nv21 = CameraFrame(
          width: 2,
          height: 2,
          rotation: 0,
          mirror: false,
          format: 'nv21',
          planes: [
            FramePlane(Uint8List.fromList([...y, 128, 128, 0, 0]), 4, 1),
          ],
        );
        expect(nv21.toRgbInput(size: 2), orderedEquals(out));
      },
    );
    test('portrait frame crops the center square', () {
      final pixels = <int>[];
      for (final value in [0, 80, 160, 255]) {
        for (var x = 0; x < 2; x++) {
          pixels.addAll([value, value, value, 255]);
        }
      }
      final frame = CameraFrame(
        width: 2,
        height: 4,
        rotation: 0,
        mirror: false,
        format: 'bgra8888',
        planes: [FramePlane(Uint8List.fromList(pixels), 8, 4)],
      );
      final out = frame.toRgbInput(size: 2);
      expect(out[0], closeTo(80 / 255, 1e-6));
      expect(out[6], closeTo(160 / 255, 1e-6));
    });
    test('unsupported frames fail explicitly', () {
      const frame = CameraFrame(
        width: 2,
        height: 2,
        rotation: 0,
        mirror: false,
        format: 'jpeg',
        planes: [],
      );
      expect(frame.toRgbInput, throwsFormatException);
    });
  });
}
