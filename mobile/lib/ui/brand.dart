// Keep the SDK Material import compatible with Flutter 3.38+ installations.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SignLogo extends StatelessWidget {
  const SignLogo({super.key, this.size = 64, this.circle = false});
  final double size;
  final bool circle;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Sign Talk logo',
    child: Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.10),
      decoration: BoxDecoration(
        color: SignColors.navy,
        borderRadius: BorderRadius.circular(circle ? size / 2 : size * 0.22),
        border: circle
            ? Border.all(color: SignColors.teal.withValues(alpha: 0.22))
            : null,
      ),
      child: CustomPaint(painter: _LogoPainter()),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final corners = Paint()
      ..shader = SignColors.gradient.createShader(
        const Rect.fromLTWH(0, 0, 100, 100),
      )
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(7, 25)
      ..lineTo(7, 7)
      ..lineTo(25, 7)
      ..moveTo(75, 7)
      ..lineTo(93, 7)
      ..lineTo(93, 25)
      ..moveTo(93, 75)
      ..lineTo(93, 93)
      ..lineTo(75, 93)
      ..moveTo(25, 93)
      ..lineTo(7, 93)
      ..lineTo(7, 75);
    canvas.drawPath(path, corners);
    canvas.drawCircle(
      const Offset(73, 21),
      24,
      Paint()..color = SignColors.teal.withValues(alpha: 0.06),
    );
    canvas.drawCircle(
      const Offset(24, 79),
      24,
      Paint()..color = SignColors.blue.withValues(alpha: 0.07),
    );
    final hand = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final fist = Path()
      ..moveTo(29, 65)
      ..lineTo(29, 44)
      ..cubicTo(29, 36, 37, 36, 37, 43)
      ..lineTo(37, 50)
      ..lineTo(37, 34)
      ..cubicTo(37, 27, 45, 27, 45, 34)
      ..lineTo(45, 48)
      ..lineTo(45, 32)
      ..cubicTo(45, 25, 54, 25, 54, 32)
      ..lineTo(54, 49)
      ..lineTo(54, 35)
      ..cubicTo(54, 28, 62, 28, 62, 35)
      ..lineTo(62, 51)
      ..lineTo(62, 41)
      ..cubicTo(62, 34, 71, 34, 71, 41)
      ..lineTo(71, 57)
      ..cubicTo(71, 78, 46, 78, 29, 65)
      ..close();
    canvas.drawPath(fist, hand);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class GradientText extends StatelessWidget {
  const GradientText(this.text, {super.key, this.size = 36});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) => ShaderMask(
    shaderCallback: SignColors.gradient.createShader,
    child: Text(
      text,
      style: TextStyle(
        color: Colors.white,
        fontSize: size,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
