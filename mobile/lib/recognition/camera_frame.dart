import 'dart:math' as math;
import 'dart:typed_data';

class FramePlane {
  const FramePlane(this.bytes, this.rowStride, this.pixelStride);
  final Uint8List bytes;
  final int rowStride;
  final int pixelStride;
}

/// Serializable camera data. RGB conversion, orientation and resize run in the
/// inference isolate. The displayed guide is the same centered square crop.
class CameraFrame {
  const CameraFrame({
    required this.width,
    required this.height,
    required this.rotation,
    required this.mirror,
    required this.format,
    required this.planes,
  });
  final int width;
  final int height;
  final int rotation;
  final bool mirror;
  final String format;
  final List<FramePlane> planes;

  Float32List toRgbInput({int size = 224}) {
    if (width <= 0 ||
        height <= 0 ||
        size <= 0 ||
        ![0, 90, 180, 270].contains(rotation)) {
      throw const FormatException('Invalid camera dimensions or rotation.');
    }
    if (!((format == 'yuv420' && planes.length == 3) ||
        (format == 'nv21' && planes.length == 1) ||
        (format == 'bgra8888' && planes.length == 1))) {
      throw FormatException(
        'Unsupported camera frame: $format/${planes.length} planes.',
      );
    }
    final rotated = rotation == 90 || rotation == 270;
    final uprightWidth = rotated ? height : width;
    final uprightHeight = rotated ? width : height;
    final side = math.min(uprightWidth, uprightHeight).toDouble();
    final left = (uprightWidth - side) / 2;
    final top = (uprightHeight - side) / 2;
    final output = Float32List(size * size * 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        var ux = (left + (x + 0.5) * side / size - 0.5).clamp(
          0.0,
          uprightWidth - 1.0,
        );
        final uy = (top + (y + 0.5) * side / size - 0.5).clamp(
          0.0,
          uprightHeight - 1.0,
        );
        if (mirror) ux = uprightWidth - 1 - ux;
        final (sx, sy) = switch (rotation) {
          90 => (uy, height - 1 - ux),
          180 => (width - 1 - ux, height - 1 - uy),
          270 => (width - 1 - uy, ux),
          _ => (ux, uy),
        };
        final x0 = sx.floor(), y0 = sy.floor();
        final x1 = math.min(x0 + 1, width - 1);
        final y1 = math.min(y0 + 1, height - 1);
        final a = _rgb(x0, y0), b = _rgb(x1, y0);
        final c = _rgb(x0, y1), d = _rgb(x1, y1);
        final dx = sx - x0, dy = sy - y0;
        for (var ch = 0; ch < 3; ch++) {
          output[(y * size + x) * 3 + ch] =
              ((a[ch] * (1 - dx) + b[ch] * dx) * (1 - dy) +
                  (c[ch] * (1 - dx) + d[ch] * dx) * dy) /
              255;
        }
      }
    }
    return output;
  }

  List<double> _rgb(int x, int y) {
    if (format == 'bgra8888') {
      final p = planes[0];
      final i = y * p.rowStride + x * p.pixelStride;
      return [
        p.bytes[i + 2].toDouble(),
        p.bytes[i + 1].toDouble(),
        p.bytes[i].toDouble(),
      ];
    }
    double yy, u, v;
    if (format == 'nv21') {
      final p = planes[0];
      yy = p.bytes[y * p.rowStride + x].toDouble();
      final uv = p.rowStride * height + (y ~/ 2) * p.rowStride + (x ~/ 2) * 2;
      v = p.bytes[uv] - 128.0;
      u = p.bytes[uv + 1] - 128.0;
    } else {
      final yp = planes[0], up = planes[1], vp = planes[2];
      yy = yp.bytes[y * yp.rowStride + x * yp.pixelStride].toDouble();
      u = up.bytes[(y ~/ 2) * up.rowStride + (x ~/ 2) * up.pixelStride] - 128.0;
      v = vp.bytes[(y ~/ 2) * vp.rowStride + (x ~/ 2) * vp.pixelStride] - 128.0;
    }
    // Standard limited-range BT.601 camera YUV conversion. Device validation is
    // required, particularly for vendor-specific color-range implementations.
    final luminance = 1.164383 * (yy - 16);
    return [
      (luminance + 1.596027 * v).clamp(0.0, 255.0),
      (luminance - 0.391762 * u - 0.812968 * v).clamp(0.0, 255.0),
      (luminance + 2.017232 * u).clamp(0.0, 255.0),
    ];
  }
}
