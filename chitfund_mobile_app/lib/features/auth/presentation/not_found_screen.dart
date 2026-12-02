import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';

/// 1:1 parity with frontend/src/pages/NotFound.jsx
class NotFoundScreen extends StatelessWidget {
  final VoidCallback onGoBack;
  final VoidCallback onReturnHome;
  final bool isAuthenticated;

  const NotFoundScreen({
    super.key,
    required this.onGoBack,
    required this.onReturnHome,
    required this.isAuthenticated,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.rose500.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'HTTP 404 Error',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.rose500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Screen Not Found',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The route you are navigating to does not exist or has been relocated within the ChitFund Pro portal.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: context.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onGoBack,
                          icon: const Icon(LucideIcons.arrowLeft, size: 15),
                          label: const Text('Go Back'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onReturnHome,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue600,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.house, size: 15),
                          label: Text(isAuthenticated ? 'Return to Dashboard' : 'Back to Login'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'ChitFund Pro · Secure Management Portal',
                    style: TextStyle(fontSize: 11, color: context.textMuted),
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
