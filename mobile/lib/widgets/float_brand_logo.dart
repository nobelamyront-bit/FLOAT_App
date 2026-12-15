import 'package:material_ui/material_ui.dart';

class FloatBrandLogo extends StatelessWidget {
  final double width;
  final double height;
  final bool glow;

  const FloatBrandLogo({
    super.key,
    this.width = 40,
    this.height = 48,
    this.glow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: glow
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF5D4A6).withValues(alpha: 0.28),
                  blurRadius: 36,
                  spreadRadius: 2,
                ),
              ],
            )
          : null,
      child: CustomPaint(
        painter: _FloatLogoPainter(),
      ),
    );
  }
}

class _FloatLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 200.0;
    final sy = size.height / 260.0;
    canvas.save();
    canvas.scale(sx, sy);

    final innerPath = Path()
      ..moveTo(84, 148)
      ..cubicTo(74, 128, 78, 104, 102, 92)
      ..cubicTo(122, 82, 146, 82, 166, 85)
      ..cubicTo(144, 90, 120, 97, 105, 112)
      ..cubicTo(94, 123, 92, 138, 98, 156)
      ..close();

    final innerPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFBE9364), Color(0xFFE6C59C), Color(0xFFFFF4E4)],
      ).createShader(const Rect.fromLTWH(65, 80, 95, 65));
    canvas.drawPath(innerPath, innerPaint);

    final topPath = Path()
      ..moveTo(72, 132)
      ..cubicTo(54, 104, 62, 72, 92, 56)
      ..cubicTo(120, 41, 156, 44, 174, 22)
      ..cubicTo(173, 48, 152, 65, 118, 74)
      ..cubicTo(88, 82, 74, 102, 78, 136)
      ..close();

    final topPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFD7B184),
          Color(0xFFF6DFC2),
          Color(0xFFFFF7EC),
          Color(0xFFE7C69C),
        ],
      ).createShader(const Rect.fromLTWH(40, 20, 135, 95));
    canvas.drawPath(topPath, topPaint);

    final stemPath = Path()
      ..moveTo(72, 68)
      ..cubicTo(52, 86, 52, 118, 74, 144)
      ..cubicTo(98, 172, 112, 204, 72, 246)
      ..cubicTo(102, 212, 92, 182, 68, 152)
      ..cubicTo(44, 122, 46, 86, 72, 68)
      ..close();

    final stemPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFF8EE),
          Color(0xFFE8C69C),
          Color(0xFFF7E1C4),
          Color(0xFFC89B6B),
        ],
      ).createShader(const Rect.fromLTWH(55, 65, 60, 180));
    canvas.drawPath(stemPath, stemPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
