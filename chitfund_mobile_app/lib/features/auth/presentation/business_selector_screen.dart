import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/finlend_logo.dart';
import 'theme_provider.dart';

/// 1:1 parity with frontend/src/pages/BusinessSelectorPage.jsx
class BusinessSelectorScreen extends ConsumerWidget {
  final void Function(String business) onSelectBusiness;

  const BusinessSelectorScreen({
    super.key,
    required this.onSelectBusiness,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkLayoutBg : AppColors.lightBg,
      body: Stack(
        children: [
          // Clean, Soft Ambient Background Glows matching BusinessSelectorPage
          Positioned(
            top: -60,
            left: 30,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.emerald500.withOpacity(isDark ? 0.08 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -40,
            right: 20,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.indigo500.withOpacity(isDark ? 0.08 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top Header - Completely Transparent
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const FinLendLogo(size: 38, variant: FinLendLogoVariant.appIcon),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Business Workspace Portal',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'ChitFund Pro & FinLend Pro',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withOpacity(0.15)
                                  : AppColors.lightBorder,
                            ),
                          ),
                          child: Icon(
                            isDark ? LucideIcons.sun : LucideIcons.moon,
                            size: 17,
                            color: isDark ? AppColors.amber400 : AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Business Selection - Single Viewport Centered
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Select Your Business',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Choose the operational business workspace you want to open.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 26),

                          // Card 1: ChitFund Pro
                          _BusinessCard(
                            iconWidget: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AppColors.emerald500.withOpacity(isDark ? 0.14 : 0.10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.emerald500.withOpacity(0.30),
                                ),
                              ),
                              child: Icon(
                                LucideIcons.layers,
                                size: 24,
                                color: isDark ? AppColors.emerald400 : AppColors.emerald600,
                              ),
                            ),
                            title: 'ChitFund Pro',
                            subtitle: 'Chit Schemes, Bidding Auctions & Collections',
                            ctaLabel: 'Enter ChitFund Pro',
                            ctaColor: AppColors.emerald600,
                            onTap: () => onSelectBusiness('chitfund'),
                          ),
                          const SizedBox(height: 16),

                          // Card 2: FinLend Pro
                          _BusinessCard(
                            iconWidget: const FinLendLogo(size: 48, variant: FinLendLogoVariant.appIcon),
                            title: 'FinLend Pro',
                            subtitle: 'Interest Business & Lending Portfolios',
                            ctaLabel: 'Enter FinLend Pro',
                            ctaColor: AppColors.indigo600,
                            onTap: () => onSelectBusiness('interest'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    'ChitFund Pro & FinLend Pro · Separate Workspaces',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textMuted,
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
}

class _BusinessCard extends StatelessWidget {
  final Widget iconWidget;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final Color ctaColor;
  final VoidCallback onTap;

  const _BusinessCard({
    required this.iconWidget,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.ctaColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: context.isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
          boxShadow: context.isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.45),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            iconWidget,
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
              decoration: BoxDecoration(
                color: ctaColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      ctaLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.arrowRight, size: 15, color: Colors.white),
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
