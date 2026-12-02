import 'prediction.dart';

/// Initial conservative thresholds; must be calibrated with real Android input.
/// Time alone cannot emit a gesture: confidence, margin, consecutive observations
/// and a transition away from the last emitted gesture are all required.
class GestureStabilizer {
  GestureStabilizer({
    this.minFrames = 4,
    this.spaceFrames = 6,
    this.hold = const Duration(milliseconds: 350),
    this.spaceHold = const Duration(milliseconds: 550),
    this.maxGap = const Duration(milliseconds: 900),
  });
  final int minFrames;
  final int spaceFrames;
  final Duration hold;
  final Duration spaceHold;
  final Duration maxGap;
  String? _candidate;
  String? _latched;
  Duration? _started;
  Duration? _lastSample;
  int _count = 0;
  double progress = 0;

  String? get latched => _latched;

  bool accepts(Prediction p) {
    final special = p.label == 'Space' || p.label == 'Nothing';
    return p.confidence >= (special ? 0.94 : 0.85) &&
        p.margin >= (special ? 0.30 : 0.20);
  }

  /// Clear pending evidence without re-arming a held sign after a lifecycle gap.
  void interrupt() {
    _candidate = null;
    _started = null;
    _lastSample = null;
    _count = 0;
    progress = 0;
  }

  String? observe(Prediction p, Duration now) {
    return _observe(p.label, accepts(p), now);
  }

  /// Detector-confirmed absence, distinct from low classifier confidence.
  /// It must remain stable before a repeated letter is permitted.
  void observeNoHand(Duration now) => _observe('Nothing', true, now);

  String? _observe(String label, bool accepted, Duration now) {
    if (_lastSample != null &&
        (now < _lastSample! || now - _lastSample! > maxGap)) {
      interrupt();
    }
    _lastSample = now;
    if (!accepted) {
      _candidate = null;
      _count = 0;
      progress = 0;
      return null; // Uncertainty is not a release and never inserts a space.
    }
    if (_candidate != label) {
      _candidate = label;
      _started = now;
      _count = 0;
    }
    _count++;
    final needed = label == 'Space' ? spaceFrames : minFrames;
    final duration = label == 'Space' ? spaceHold : hold;
    final frameProgress = _count / needed;
    final timeProgress =
        (now - _started!).inMicroseconds / duration.inMicroseconds;
    progress = (frameProgress < timeProgress ? frameProgress : timeProgress)
        .clamp(0.0, 1.0);
    if (_count < needed || now - _started! < duration) return null;
    if (label == 'Nothing') {
      _latched = null; // Stable release permits a second L, for example.
      return null;
    }
    if (_latched == label) return null;
    _latched = label;
    return label;
  }
}
