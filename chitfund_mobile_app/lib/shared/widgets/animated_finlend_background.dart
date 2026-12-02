import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_animations.dart';
import '../../core/theme/app_theme.dart';

/// Direct Flutter port of frontend/src/components/AnimatedFinLendBackground.jsx.
/// Renders indigo/purple/cyan nebulas, 36px SVG dot+grid, orbital rings, loan promissory notes, % chip, amortization curve & coins.
class AnimatedFinLendBackground extends StatefulWidget {
  const AnimatedFinLendBackground({super.key});

  @override
  State<AnimatedFinLendBackground> createState() => _AnimatedFinLendBackgroundState();
}

class _AnimatedFinLendBackgroundState extends State<AnimatedFinLendBackground>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _floatRevCtrl;
  late final AnimationController _spinCtrl;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(vsync: this, duration: AppAnimations.floatGently)..repeat(reverse: true);
    _floatRevCtrl = AnimationController(vsync: this, duration: AppAnimations.floatGentlyRev)..repeat(reverse: true);
    _spinCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 36))..repeat();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _floatRevCtrl.dispose();
    _spinCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF070B14), Color(0xFF0D0E24), Color(0xFF070D1A)]
                    : const [Color(0xFFF8FAFC), Color(0xFFEEF2FF), Color(0xFFF5F3FF)],
              ),
            ),
          ),

          // Indigo/Purple/Cyan Nebulas
          Positioned(
            top: -110,
            left: -90,
            child: _Nebula(
              size: 440,
              color: isDark
                  ? const Color(0xFF6366F1).withOpacity(0.15)
                  : const Color(0xFF818CF8).withOpacity(0.22),
            ),
          ),
          Positioned(
            bottom: -120,
            right: -90,
            child: FadeTransition(
              opacity: Tween(begin: 0.7, end: 1.0).animate(_pulseCtrl),
              child: _Nebula(
                size: 420,
                color: isDark
                    ? const Color(0xFFA855F7).withOpacity(0.13)
                    : const Color(0xFFC084FC).withOpacity(0.18),
              ),
            ),
          ),

          // 36px Grid + Dot Pattern
          CustomPaint(
            painter: _GridDotPainter(
              lineColor: isDark ? const Color(0xFF6366F1).withOpacity(0.06) : const Color(0xFF6366F1).withOpacity(0.07),
              dotColor: isDark ? const Color(0xFFA855F7).withOpacity(0.14) : const Color(0xFF6366F1).withOpacity(0.16),
              spacing: 36,
            ),
          ),

          // Orbital Rings
          AnimatedBuilder(
            animation: _spinCtrl,
            builder: (context, _) {
              return Stack(
                children: [
                  Positioned(
                    right: -100,
                    top: -70,
                    child: Transform.rotate(
                      angle: _spinCtrl.value * 2 * math.pi,
                      child: Container(
                        width: 320,
                        height: 320,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF6366F1).withOpacity(isDark ? 0.14 : 0.16),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -90,
                    bottom: -90,
                    child: Transform.rotate(
                      angle: -_spinCtrl.value * 2 * math.pi,
                      child: Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFA855F7).withOpacity(isDark ? 0.12 : 0.14),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // Floating Loan Motifs (Promissory Note, % Chip, Amortization Card, Coins)
          AnimatedBuilder(
            animation: Listenable.merge([_floatCtrl, _floatRevCtrl]),
            builder: (context, _) {
              final f1 = math.sin(_floatCtrl.value * math.pi);
              final f2 = math.sin(_floatRevCtrl.value * math.pi);

              return Stack(
                children: [
                  Positioned(
                    top: 64 - (f1 * 12),
                    left: 16,
                    child: Transform.rotate(
                      angle: -0.07,
                      child: Opacity(
                        opacity: isDark ? 0.34 : 0.44,
                        child: Container(
                          width: 146,
                          constraints: const BoxConstraints(minHeight: 70),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.7)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      isDark ? 'LOAN #FL-CYBER' : 'LOAN #FL-101',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF6366F1),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withOpacity(0.18),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'DISBURSED',
                                      style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: Color(0xFF10B981)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Principal: ₹50,000\nEMI: ₹4,584 · 18% p.a.',
                                style: TextStyle(
                                  fontSize: 8,
                                  color: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF475569),
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Floating % Interest Chip
                  Positioned(
                    top: 95 + (f2 * 10),
                    right: 22,
                    child: Opacity(
                      opacity: isDark ? 0.38 : 0.48,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0A0F1D) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF818CF8)),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '%',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF6366F1),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Bottom-Right Amortization Card
                  Positioned(
                    bottom: 84 - (f1 * 10),
                    right: 16,
                    child: Transform.rotate(
                      angle: 0.06,
                      child: Opacity(
                        opacity: isDark ? 0.34 : 0.44,
                        child: Container(
                          width: 140,
                          constraints: const BoxConstraints(minHeight: 68),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0A0F1D) : const Color(0xFFFAF5FF),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFA855F7).withOpacity(0.75)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'AMORTIZATION',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFFA855F7)),
                              ),
                              const SizedBox(height: 5),
                              SizedBox(
                                height: 22,
                                width: double.infinity,
                                child: CustomPaint(painter: _AmortizationCurvePainter()),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Repaid: ₹42,000',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6B21A8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Nebula extends StatelessWidget {
  final double size;
  final Color color;

  const _Nebula({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0.0)]),
      ),
    );
  }
}

class _GridDotPainter extends CustomPainter {
  final Color lineColor;
  final Color dotColor;
  final double spacing;

  _GridDotPainter({required this.lineColor, required this.dotColor, required this.spacing});

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()..color = lineColor..strokeWidth = 0.6;
    final dotPaint = Paint()..color = dotColor;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.4, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridDotPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.dotColor != dotColor;
}

class _AmortizationCurvePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFA855F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(2, size.height * 0.85)
      ..quadraticBezierTo(size.width * 0.35, size.height * 0.55, size.width * 0.65, size.height * 0.32)
      ..lineTo(size.width - 2, size.height * 0.12);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
