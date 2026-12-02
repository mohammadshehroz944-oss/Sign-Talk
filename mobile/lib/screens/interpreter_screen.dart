import 'dart:async';
import 'package:camera/camera.dart';
// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../camera/interpreter_session.dart';
import '../recognition/model_worker.dart';
import '../theme/app_theme.dart';
import '../ui/components.dart';

class InterpreterScreen extends StatefulWidget {
  const InterpreterScreen({super.key, this.session});
  final InterpreterSession? session;
  @override
  State<InterpreterScreen> createState() => _InterpreterScreenState();
}

class _InterpreterScreenState extends State<InterpreterScreen>
    with WidgetsBindingObserver {
  late final InterpreterSession _session;
  final _tts = FlutterTts();
  bool _autoSpeak = false;
  int _spokenEvent = 0;
  @override
  void initState() {
    super.initState();
    _session = widget.session ?? InterpreterSession();
    _session.addListener(_onPrediction);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_session.setActive(true));
  }

  void _onPrediction() {
    if (_session.acceptedCount == _spokenEvent) return;
    _spokenEvent = _session.acceptedCount;
    if (_autoSpeak && _session.lastAccepted == 'Space') {
      final word = _session.composer.text.trim().split(' ').last;
      unawaited(_speak(word));
    }
  }

  Future<void> _speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Speech output is unavailable. Check your Android text-to-speech service.',
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(_session.setActive(state == AppLifecycleState.resumed));
    if (state != AppLifecycleState.resumed) unawaited(_tts.stop());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onPrediction);
    _session.dispose();
    unawaited(_tts.stop());
    super.dispose();
  }

  void _chooseModel() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recognition model',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 18),
            for (final kind in ModelKind.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled:
                    _session.status == SessionStatus.ready &&
                    !_session.switchingModel,
                leading: Icon(
                  _session.selectedModel == kind
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: SignColors.teal,
                ),
                title: Text(kind.description),
                subtitle: Text(
                  kind == ModelKind.cnn
                      ? 'Recognizes signs from camera images'
                      : 'Recognizes signs from 21 hand landmarks',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(_session.selectModel(kind));
                },
              ),
            const SizedBox(height: 12),
            const Text('Both models include a trained SPACE class.'),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PageBody(
    child: ListenableBuilder(
      listenable: _session,
      builder: (context, _) => ListView(
        children: [
          PageHeading(
            'Live Interpreter',
            subtitle: _session.selectedModel.description,
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _session.switchingModel ? null : _chooseModel,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: SignColors.purple,
                    side: const BorderSide(color: SignColors.purple),
                  ),
                  label: Text(
                    _session.switchingModel
                        ? 'Loading…'
                        : _session.selectedModel.label,
                  ),
                  icon: const Icon(Icons.expand_more, size: 18),
                ),
                const Chip(
                  avatar: Icon(Icons.back_hand_outlined, size: 17),
                  label: Text('Right'),
                ),
                IconButton.outlined(
                  tooltip: 'Switch camera',
                  onPressed: _session.status == SessionStatus.ready
                      ? _session.flipCamera
                      : null,
                  icon: const Icon(Icons.flip_camera_android_outlined),
                ),
                IconButton.outlined(
                  tooltip: _autoSpeak
                      ? 'Mute completed words'
                      : 'Read completed words aloud',
                  onPressed: () => setState(() => _autoSpeak = !_autoSpeak),
                  icon: Icon(
                    _autoSpeak
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                  ),
                ),
              ],
            ),
          ),
          if (_session.modelError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _session.modelError!,
                style: const TextStyle(color: Color(0xffef5967)),
              ),
            ),
          _CameraPanel(session: _session),
          const SizedBox(height: 16),
          _PredictionCard(session: _session),
          const SizedBox(height: 12),
          SignCard(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 35),
              child: Semantics(
                liveRegion: true,
                label: 'Recognized text',
                child: SelectableText(
                  _session.composer.text.isEmpty
                      ? 'Recognized text will appear here…'
                      : _session.composer.text,
                  style: _session.composer.text.isEmpty
                      ? Theme.of(context).textTheme.bodyMedium
                      : Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: 'Delete',
                  icon: Icons.backspace_outlined,
                  color: const Color(0xffeeb05e),
                  onTap: _session.composer.text.isEmpty
                      ? null
                      : _session.delete,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  label: 'Clear',
                  icon: Icons.clear_all_rounded,
                  color: const Color(0xffef5967),
                  onTap: _session.composer.text.isEmpty ? null : _clear,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  label: 'Speak',
                  icon: Icons.play_circle_outline_rounded,
                  color: SignColors.teal,
                  onTap: _session.composer.text.isEmpty
                      ? null
                      : () => _speak(_session.composer.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Use the SPACE sign to separate words. To repeat a letter, move your hand out of the guide until the model shows no sign, then sign it again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: SignColors.muted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );

  Future<void> _clear() async {
    final clear = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear interpreted text?'),
        content: const Text('This removes the text from the current session.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (clear == true && mounted) _session.clear();
  }
}

class _CameraPanel extends StatelessWidget {
  const _CameraPanel({required this.session});
  final InterpreterSession session;
  @override
  Widget build(BuildContext context) {
    final camera = session.camera;
    if (session.status != SessionStatus.ready ||
        camera == null ||
        !camera.value.isInitialized) {
      return SignCard(
        child: SizedBox(
          height: 260,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (session.status == SessionStatus.loading)
                  const CircularProgressIndicator()
                else
                  Icon(
                    session.status == SessionStatus.error
                        ? Icons.videocam_off_outlined
                        : Icons.pause_circle_outline,
                    size: 36,
                    color: SignColors.muted,
                  ),
                const SizedBox(height: 20),
                Text(
                  session.error ??
                      (session.status == SessionStatus.loading
                          ? 'Preparing camera and model…'
                          : 'Camera paused'),
                  textAlign: TextAlign.center,
                ),
                if (session.status == SessionStatus.error)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FilledButton(
                      onPressed: () => session.setActive(true, force: true),
                      child: const Text('Retry'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final p = session.prediction;
    final detecting =
        p != null && p.label != 'Nothing' && session.stabilizer.accepts(p);
    final ratio = camera.value.aspectRatio > 1
        ? 1 / camera.value.aspectRatio
        : camera.value.aspectRatio;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(camera),
            IgnorePointer(child: CustomPaint(painter: _GuidePainter())),
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: detecting
                      ? SignColors.teal
                      : SignColors.navy.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 6, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      detecting ? 'DETECTING' : 'WAITING',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final rect = Rect.fromLTWH(
      (size.width - side) / 2,
      (size.height - side) / 2,
      side,
      side,
    );
    final paint = Paint()
      ..color = SignColors.teal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(rect.deflate(1), paint);
    final text = TextPainter(
      text: const TextSpan(
        text: 'Place hand here',
        style: TextStyle(
          color: SignColors.teal,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(8, (rect.top - 23).clamp(8, double.infinity)));
    final path = Path()
      ..moveTo(12, 35)
      ..lineTo(12, 12)
      ..lineTo(35, 12)
      ..moveTo(size.width - 35, 12)
      ..lineTo(size.width - 12, 12)
      ..lineTo(size.width - 12, 35)
      ..moveTo(12, size.height - 35)
      ..lineTo(12, size.height - 12)
      ..lineTo(35, size.height - 12)
      ..moveTo(size.width - 35, size.height - 12)
      ..lineTo(size.width - 12, size.height - 12)
      ..lineTo(size.width - 12, size.height - 35);
    canvas.drawPath(
      path,
      paint
        ..strokeWidth = 3
        ..shader = SignColors.gradient.createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({required this.session});
  final InterpreterSession session;
  @override
  Widget build(BuildContext context) {
    final p = session.prediction;
    final accepted = p != null && session.stabilizer.accepts(p);
    final noSign = session.noHandDetected || (accepted && p.label == 'Nothing');
    final symbol = p == null || noSign || !accepted
        ? '?'
        : p.label == 'Space'
        ? '␣'
        : p.label;
    final title = noSign
        ? 'No sign detected'
        : p == null
        ? 'Waiting for a sign'
        : !accepted
        ? 'Hold your sign steadily'
        : p.label == 'Space'
        ? 'SPACE gesture'
        : p.label;
    return SignCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accepted && !noSign
                  ? SignColors.teal.withValues(alpha: 0.12)
                  : Theme.of(context).scaffoldBackgroundColor,
              border: Border.all(
                color: accepted && !noSign
                    ? SignColors.teal
                    : Theme.of(context).colorScheme.outlineVariant,
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: accepted && p.label == 'Space'
                ? const Icon(
                    Icons.space_bar_rounded,
                    color: SignColors.teal,
                    size: 40,
                  )
                : Text(
                    symbol,
                    style: TextStyle(
                      fontSize: 40,
                      color: accepted && !noSign
                          ? SignColors.teal
                          : SignColors.muted,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                if (p != null && !noSign) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Confidence ${(p.confidence * 100).toStringAsFixed(1)}%',
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: p.confidence,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Text(
                        session.stabilizer.latched == p.label
                            ? 'Accepted '
                            : 'Hold ',
                        style: const TextStyle(fontSize: 11),
                      ),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: session.stabilizer.progress,
                          color: SignColors.blue,
                          minHeight: 3,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Show your hand inside the guide',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: 0.07),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      padding: const EdgeInsets.symmetric(vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: onTap,
    child: Column(
      children: [Icon(icon, size: 23), const SizedBox(height: 5), Text(label)],
    ),
  );
}
