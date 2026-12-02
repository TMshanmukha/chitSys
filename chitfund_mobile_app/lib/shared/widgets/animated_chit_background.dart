import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_animations.dart';
import '../../core/theme/app_theme.dart';

/// Direct Flutter port of frontend/src/components/AnimatedChitBackground.jsx.
/// Renders ambient nebulas, 28px dot grid, spinning orbital rings, and floating rupee/chit/coin/dividend motifs.
class AnimatedChitBackground extends StatefulWidget {
  const AnimatedChitBackground({super.key});

  @override
  State<AnimatedChitBackground> createState() => _AnimatedChitBackgroundState();
}

class _AnimatedChitBackgroundState extends State<AnimatedChitBackground>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _floatRevCtrl;
  late final AnimationController _driftCtrl;
  late final AnimationController _spinCtrl;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(vsync: this, duration: AppAnimations.floatGently)..repeat(reverse: true);
    _floatRevCtrl = AnimationController(vsync: this, duration: AppAnimations.floatGentlyRev)..repeat(reverse: true);
    _driftCtrl = AnimationController(vsync: this, duration: AppAnimations.driftSlow)..repeat(reverse: true);
    _spinCtrl = AnimationController(vsync: this, duration: AppAnimations.spinSlowBg)..repeat();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _floatRevCtrl.dispose();
    _driftCtrl.dispose();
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
          // Base Gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF070B14), Color(0xFF0B1222), Color(0xFF060E17)]
                    : const [Color(0xFFF8FAFC), Color(0xFFEFF6FF), Color(0xFFECFDF5)],
              ),
            ),
          ),

          // Ambient Nebulas
          Positioned(
            top: -120,
            left: -80,
            child: _NebulaGlow(
              size: 420,
              color: isDark
                  ? const Color(0xFF2563EB).withOpacity(0.14)
                  : const Color(0xFF60A5FA).withOpacity(0.22),
            ),
          ),
          Positioned(
            bottom: -140,
            right: -100,
            child: FadeTransition(
              opacity: Tween(begin: 0.7, end: 1.0).animate(_pulseCtrl),
              child: _NebulaGlow(
                size: 400,
                color: isDark
                    ? const Color(0xFF10B981).withOpacity(0.11)
                    : const Color(0xFF34D399).withOpacity(0.18),
              ),
            ),
          ),

          // 28px Radial Dot Grid
          CustomPaint(
            painter: _DotGridPainter(
              color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFF0F172A).withOpacity(0.05),
              spacing: 28,
            ),
          ),

          // Concentric Orbital Rings
          AnimatedBuilder(
            animation: _spinCtrl,
            builder: (context, _) {
              return Stack(
                children: [
                  Positioned(
                    right: -90,
                    top: -60,
                    child: Transform.rotate(
                      angle: _spinCtrl.value * 2 * math.pi,
                      child: Container(
                        width: 300,
                        height: 300,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF10B981).withOpacity(0.12)
                                : const Color(0xFF3B82F6).withOpacity(0.14),
                            width: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -110,
                    bottom: -90,
                    child: Transform.rotate(
                      angle: -_spinCtrl.value * 2 * math.pi,
                      child: Container(
                        width: 280,
                        height: 280,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF38BDF8).withOpacity(0.10)
                                : const Color(0xFF10B981).withOpacity(0.12),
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

          // Floating Financial Motifs (Rupee Notes, Chit Slip #04, Gold Coins, Dividend)
          AnimatedBuilder(
            animation: Listenable.merge([_floatCtrl, _floatRevCtrl, _driftCtrl]),
            builder: (context, _) {
              final f1 = math.sin(_floatCtrl.value * math.pi);
              final f2 = math.sin(_floatRevCtrl.value * math.pi);
              final d1 = math.sin(_driftCtrl.value * math.pi);

              return Stack(
                children: [
                  // Top-Left ₹500 Note
                  Positioned(
                    top: 68 - (f1 * 12),
                    left: 16 + (d1 * 6),
                    child: Transform.rotate(
                      angle: -0.10 + (f1 * 0.04),
                      child: Opacity(
                        opacity: isDark ? 0.34 : 0.42,
                        child: _MotifCard(
                          width: 132,
                          height: 60,
                          bg: isDark ? const Color(0xFF061A14) : const Color(0xFFE8ECE9),
                          border: isDark ? const Color(0xFF10B981) : const Color(0xFF3D5A45),
                          title: '₹500',
                          subtitle: '6BE 847291',
                          badge: 'CHIT',
                          accent: isDark ? const Color(0xFF34D399) : const Color(0xFF226B38),
                        ),
                      ),
                    ),
                  ),

                  // Top-Right Chit Slip #04
                  Positioned(
                    top: 90 + (f2 * 12),
                    right: 16 - (d1 * 6),
                    child: Transform.rotate(
                      angle: 0.09 - (f2 * 0.04),
                      child: Opacity(
                        opacity: isDark ? 0.32 : 0.40,
                        child: _MotifCard(
                          width: 122,
                          height: 68,
                          bg: isDark ? const Color(0xFF181308) : const Color(0xFFFEFDF8),
                          border: isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706),
                          title: 'TOKEN #04',
                          subtitle: 'LAKSHMI-50K',
                          badge: 'PRIZED',
                          accent: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ),

                  // Center-Left Gold Coin ₹
                  Positioned(
                    top: 290 + (f1 * 14),
                    left: 28,
                    child: Opacity(
                      opacity: isDark ? 0.42 : 0.55,
                      child: _GoldCoin(size: 36, isDark: isDark),
                    ),
                  ),

                  // Bottom-Left ₹200 / Token #12
                  Positioned(
                    bottom: 95 - (f2 * 12),
                    left: 18 + (d1 * 8),
                    child: Transform.rotate(
                      angle: -0.08,
                      child: Opacity(
                        opacity: isDark ? 0.30 : 0.38,
                        child: _MotifCard(
                          width: 126,
                          height: 62,
                          bg: isDark ? const Color(0xFF0B1528) : const Color(0xFFFFF4EB),
                          border: isDark ? const Color(0xFF38BDF8) : const Color(0xFFEA580C),
                          title: isDark ? 'TOKEN #12' : '₹200',
                          subtitle: isDark ? 'ACTIVE CHIT' : '4AK 392817',
                          badge: 'PAID',
                          accent: isDark ? const Color(0xFF38BDF8) : const Color(0xFFF97316),
                        ),
                      ),
                    ),
                  ),

                  // Bottom-Right Dividend Certificate + Gold Coin
                  Positioned(
                    bottom: 88 + (f1 * 10),
                    right: 18,
                    child: Transform.rotate(
                      angle: 0.06,
                      child: Opacity(
                        opacity: isDark ? 0.32 : 0.42,
                        child: _MotifCard(
                          width: 132,
                          height: 64,
                          bg: isDark ? const Color(0xFF051C14) : const Color(0xFFF0FDF4),
                          border: isDark ? const Color(0xFF10B981) : const Color(0xFF16A34A),
                          title: 'DIVIDEND',
                          subtitle: '₹2,375 EQUAL',
                          badge: '5% COMM',
                          accent: isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A),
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

class _NebulaGlow extends StatelessWidget {
  final double size;
  final Color color;

  const _NebulaGlow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withOpacity(0.0)],
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  final Color color;
  final double spacing;

  _DotGridPainter({required this.color, required this.spacing});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double x = spacing / 2; x < size.width; x += spacing) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.spacing != spacing;
}

class _MotifCard extends StatelessWidget {
  final double width;
  final double height;
  final Color bg;
  final Color border;
  final String title;
  final String subtitle;
  final String badge;
  final Color accent;

  const _MotifCard({
    required this.width,
    required this.height,
    required this.bg,
    required this.border,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border.withOpacity(0.7), width: 1.2),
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
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: border),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: border.withOpacity(0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoldCoin extends StatelessWidget {
  final double size;
  final bool isDark;

  const _GoldCoin({required this.size, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: isDark
              ? const [Color(0xFFFDE68A), Color(0xFFF59E0B), Color(0xFF78350F)]
              : const [Color(0xFFFFFBEB), Color(0xFFFCD34D), Color(0xFFF59E0B), Color(0xFFB45309)],
        ),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        '₹',
        style: TextStyle(
          fontSize: size * 0.45,
          fontWeight: FontWeight.w900,
          color: const Color(0xFF78350F),
        ),
      ),
    );
  }
}
