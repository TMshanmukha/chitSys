import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_animations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Direct port of frontend/src/components/WelcomeCelebrationModal.jsx:
/// - Session Authenticated badge + "Welcome, {name} 😊"
/// - Ribbon untie at 350ms (700ms duration) + animated progress bar 4500ms linear + auto-dismiss
class WelcomeCelebrationModal extends StatefulWidget {
  final String name;
  final String role;
  final String business;
  final VoidCallback onDismiss;

  const WelcomeCelebrationModal({
    super.key,
    required this.name,
    required this.role,
    required this.business,
    required this.onDismiss,
  });

  @override
  State<WelcomeCelebrationModal> createState() => _WelcomeCelebrationModalState();
}

class _WelcomeCelebrationModalState extends State<WelcomeCelebrationModal>
    with TickerProviderStateMixin {
  late final AnimationController _scaleCtrl;
  late final AnimationController _progressCtrl;
  bool _ribbonOpen = false;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController(vsync: this, duration: AppAnimations.scaleUp)..forward();
    _progressCtrl = AnimationController(vsync: this, duration: AppAnimations.welcomeAutoDismiss)
      ..forward()
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          widget.onDismiss();
        }
      });

    Future<void>.delayed(AppAnimations.ribbonUntieDelay, () {
      if (mounted) setState(() => _ribbonOpen = true);
    });
  }

  @override
  void dispose() {
    _scaleCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.role == 'SUPER_ADMIN' || widget.role == 'ADMIN';
    final isFinLend = widget.business == 'interest';
    final primary = isFinLend ? AppColors.indigo600 : AppColors.blue600;

    final anim = CurvedAnimation(parent: _scaleCtrl, curve: AppAnimations.easeOutQuint);

    return Material(
      color: const Color(0xFF020617).withOpacity(0.60),
      child: Center(
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(anim),
          child: FadeTransition(
            opacity: anim,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              constraints: const BoxConstraints(maxWidth: 420),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: context.isDark ? AppColors.darkModalBorder : AppColors.lightBorder,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.55),
                    blurRadius: 40,
                    offset: const Offset(0, 18),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Animated Ribbon Top Strip
                  AnimatedContainer(
                    duration: AppAnimations.ribbonUntieDuration,
                    curve: Curves.easeOutCubic,
                    height: _ribbonOpen ? 6 : 16,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isFinLend
                            ? const [AppColors.indigo600, AppColors.purple600, AppColors.emerald500]
                            : const [AppColors.blue600, AppColors.emerald500, AppColors.amber500],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.emerald500.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.emerald500.withOpacity(0.35)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.sparkles, size: 13, color: AppColors.emerald500),
                                  SizedBox(width: 5),
                                  Text(
                                    'Session Authenticated',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.emerald500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: widget.onDismiss,
                              icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isFinLend
                                  ? const [AppColors.indigo600, AppColors.purple600]
                                  : const [AppColors.blue600, AppColors.emerald600],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(LucideIcons.shieldCheck, size: 30, color: Colors.white),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Welcome, ${widget.name} 😊',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isFinLend
                              ? 'Your secure FinLend Pro workspace has been initialized. Customer ledgers and repayment schedules are synced.'
                              : 'Your secure ChitFund Pro workspace has been initialized. Live reverse auctions and route telemetry are synced.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: context.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.wellBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.cardBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                children: [
                                  Text('Role', style: TextStyle(fontSize: 10, color: context.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAdmin ? 'System Administrator' : 'Collection Agent',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              Container(width: 1, height: 26, color: context.cardBorder),
                              const Column(
                                children: [
                                  Text('Status', style: TextStyle(fontSize: 10, color: AppColors.emerald500)),
                                  SizedBox(height: 2),
                                  Text(
                                    'Operational',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.emerald500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: widget.onDismiss,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Enter System Dashboard',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 4.5s shrinking auto-dismiss progress bar
                  AnimatedBuilder(
                    animation: _progressCtrl,
                    builder: (context, _) {
                      return LinearProgressIndicator(
                        value: 1.0 - _progressCtrl.value,
                        minHeight: 3,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(primary),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
