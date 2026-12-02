import 'package:flutter/material.dart';

enum FinLendLogoVariant { appIcon, symbol }

/// 1:1 CustomPainter replica of frontend/src/components/FinLendLogo.jsx & public/favicon.svg.
class FinLendLogo extends StatelessWidget {
  final double size;
  final FinLendLogoVariant variant;

  const FinLendLogo({
    super.key,
    this.size = 36,
    this.variant = FinLendLogoVariant.appIcon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FinLendLogoPainter(variant: variant),
      ),
    );
  }
}

class _FinLendLogoPainter extends CustomPainter {
  final FinLendLogoVariant variant;

  _FinLendLogoPainter({required this.variant});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100.0, size.height / 100.0);

    if (variant == FinLendLogoVariant.appIcon) {
      final bgRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 3, 94, 94),
        const Radius.circular(25),
      );
      final bgPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
        ).createShader(const Rect.fromLTWH(3, 3, 94, 94));
      canvas.drawRRect(bgRect, bgPaint);

      final borderPaint = Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawRRect(bgRect, borderPaint);
    }

    // Top Crisp Green Pages
    final pagesPath = Path()
      ..moveTo(27, 31)
      ..cubicTo(34, 34.5, 42, 37.5, 49.5, 38.5)
      ..cubicTo(57, 37.5, 65, 34.5, 72, 31)
      ..cubicTo(65, 33, 57, 35.5, 49.5, 36)
      ..cubicTo(42, 35.5, 34, 33, 27, 31)
      ..close();
    final pagesPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFF86EFAC), Color(0xFF4ADE80), Color(0xFFA7F3D0)],
      ).createShader(const Rect.fromLTWH(27, 31, 45, 7.5));
    canvas.drawPath(pagesPath, pagesPaint);

    // Left Blue Wing
    final leftWingPath = Path()
      ..moveTo(26, 31.5)
      ..cubicTo(33.5, 35, 41.5, 38, 49.5, 38.8)
      ..lineTo(49.5, 73.5)
      ..cubicTo(41.5, 70.8, 33.5, 67.8, 25, 64.8)
      ..close();
    final leftWingPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3B82F6), Color(0xFF2563EB), Color(0xFF1D4ED8)],
      ).createShader(const Rect.fromLTWH(25, 31.5, 24.5, 42));
    canvas.drawPath(leftWingPath, leftWingPaint);

    // Right Blue Wing
    final rightWingPath = Path()
      ..moveTo(49.5, 38.8)
      ..cubicTo(57.5, 38, 65.5, 35, 73, 31.5)
      ..lineTo(72, 65.5)
      ..cubicTo(65, 68, 57.5, 71, 49.5, 73.5)
      ..close();
    final rightWingPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
      ).createShader(const Rect.fromLTWH(49.5, 31.5, 23.5, 42));
    canvas.drawPath(rightWingPath, rightWingPaint);

    // Center Spine Crease
    final spinePath = Path()
      ..moveTo(49, 38.8)
      ..lineTo(49, 73.5)
      ..lineTo(50.5, 73.5)
      ..lineTo(50.5, 38.8)
      ..close();
    canvas.drawPath(spinePath, Paint()..color = const Color(0x801E40AF));

    // Tangerine Orange Wallet Flap + subtle shadow
    final flapPath = Path()
      ..moveTo(52, 42)
      ..cubicTo(52, 40.5, 53.8, 39.8, 55.8, 39.8)
      ..lineTo(68.5, 37.8)
      ..cubicTo(72.5, 37.8, 74.5, 40.5, 74.5, 44.5)
      ..lineTo(73.5, 62.5)
      ..cubicTo(73.5, 66.5, 71.5, 68.2, 67.5, 68.5)
      ..lineTo(54.8, 69.2)
      ..cubicTo(53, 69.2, 52, 68.5, 52, 66.8)
      ..close();

    canvas.drawShadow(flapPath, const Color(0xFF0F172A).withOpacity(0.18), 3.0, true);
    final flapPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFB923C), Color(0xFFF97316), Color(0xFFEA580C)],
      ).createShader(const Rect.fromLTWH(52, 37.8, 22.5, 31.4));
    canvas.drawPath(flapPath, flapPaint);

    // Crisp White Circular Clasp Disc + Pin
    canvas.drawCircle(const Offset(65, 53.5), 5.2, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(65, 53.5), 2.2, Paint()..color = const Color(0xFFEA580C));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FinLendLogoPainter oldDelegate) =>
      oldDelegate.variant != variant;
}
