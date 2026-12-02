// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app.dart';
import '../theme/app_theme.dart';
import '../ui/brand.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.preferences});
  final AppPreferences preferences;
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String? _error;
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await Future.wait([
        rootBundle.loadString('assets/models/alphabet_labels.json'),
        Future<void>.delayed(const Duration(milliseconds: 1100)),
      ]);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => HomeScreen(preferences: widget.preferences),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'App resources could not be loaded. Please reinstall Sign Talk.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: SignColors.navy,
    body: Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _DotsPainter()),
        SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const SignLogo(size: 128, circle: true),
              const SizedBox(height: 32),
              const GradientText('Sign Talk', size: 38),
              const SizedBox(height: 14),
              const Text(
                'SIGN LANGUAGE · INTERPRETER',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 3,
                  color: SignColors.muted,
                ),
              ),
              const SizedBox(height: 65),
              if (_error == null) ...[
                const SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: SignColors.teal,
                    backgroundColor: Color(0xff1c263a),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'INITIALIZING',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 2.5,
                    color: SignColors.muted,
                  ),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              const Spacer(flex: 4),
              const Padding(
                padding: EdgeInsets.only(bottom: 22),
                child: Text(
                  'v1.0.0',
                  style: TextStyle(
                    color: SignColors.muted,
                    fontSize: 11,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              SignColors.teal.withValues(alpha: 0.07),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: const Offset(65, 40), radius: 150),
          );
    canvas.drawRect(Offset.zero & size, glow);
    final paint = Paint()
      ..color = const Color(0xff283349).withValues(alpha: 0.42);
    for (double x = 0; x < size.width; x += 24) {
      for (double y = 0; y < size.height; y += 24) {
        canvas.drawCircle(Offset(x, y), 0.8, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
