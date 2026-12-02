import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_chit_background.dart';
import '../../../shared/widgets/animated_finlend_background.dart';
import '../../../shared/widgets/finlend_logo.dart';
import 'auth_provider.dart';
import 'theme_provider.dart';

/// 1:1 parity with frontend/src/pages/LoginPage.jsx:
/// - All Businesses back link
/// - Light/Dark theme toggle
/// - ChitFund Pro vs FinLend Pro segmented switcher
/// - Admin Portal ('ADMIN') vs Agent Portal ('COLLECTION_AGENT') role selector (clears inputs on switch)
/// - ZERO demo autofill buttons or prefilled credentials (empty by default)
/// - Exact validation & success messages + password visibility toggle
class LoginScreen extends ConsumerStatefulWidget {
  final String initialBusiness;
  final VoidCallback onBackToSelector;

  const LoginScreen({
    super.key,
    required this.initialBusiness,
    required this.onBackToSelector,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late String _business;
  String _selectedRole = 'ADMIN';
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  bool _showPassword = false;
  bool _isSubmitting = false;
  String? _error;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _business = (widget.initialBusiness == 'interest' || widget.initialBusiness == 'finlend')
        ? 'interest'
        : 'chitfund';
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialBusiness != widget.initialBusiness) {
      _business = (widget.initialBusiness == 'interest' || widget.initialBusiness == 'finlend')
          ? 'interest'
          : 'chitfund';
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _handleSwitchBusiness(String newBiz) {
    setState(() {
      _business = newBiz;
      _error = null;
      _successMessage = null;
    });
    ref.read(authProvider.notifier).setBusiness(newBiz);
  }

  void _handleRoleChange(String newRole) {
    setState(() {
      _selectedRole = newRole;
      _error = null;
      _successMessage = null;
      _usernameCtrl.clear();
      _passwordCtrl.clear();
    });
  }

  Future<void> _handleSubmit() async {
    setState(() {
      _error = null;
      _successMessage = null;
    });

    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (username.isEmpty) {
      setState(() {
        _error = _selectedRole == 'ADMIN'
            ? 'Please enter your administrator username.'
            : 'Please enter your assigned collection agent username or ID.';
      });
      return;
    }

    if (password.isEmpty) {
      setState(() {
        _error = _selectedRole == 'ADMIN'
            ? 'Please enter your administrator password.'
            : 'Please enter your assigned agent password or PIN.';
      });
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(authProvider.notifier).login(
            role: _selectedRole,
            username: username,
            password: password,
            business: _business,
          );
      if (mounted) {
        setState(() {
          _successMessage = 'Login verified. Accessing system dashboard...';
        });
      }
    } catch (err) {
      if (mounted) {
        final msg = err.toString().replaceFirst('Exception: ', '');
        setState(() {
          _error = msg;
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isInterest = _business == 'interest';
    final isDark = context.isDark;
    final authErr = ref.watch(authProvider).authError;
    final displayError = _error ?? authErr;
    final year = DateTime.now().year;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          isInterest ? const AnimatedFinLendBackground() : const AnimatedChitBackground(),

          SafeArea(
            child: Column(
              children: [
                // Header with Back ("All Businesses"), Business Badge & Theme Toggle
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Flexible(
                        flex: 0,
                        child: InkWell(
                          onTap: widget.onBackToSelector,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: context.cardBg.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: context.cardBorder),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.arrowLeft, size: 15, color: context.textBody),
                                  const SizedBox(width: 6),
                                  Text(
                                    'All Businesses',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: context.textBody,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: (isInterest ? AppColors.indigo500 : AppColors.emerald500)
                                    .withOpacity(0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: (isInterest ? AppColors.indigo500 : AppColors.emerald500)
                                      .withOpacity(0.35),
                                ),
                              ),
                              child: Text(
                                isInterest ? 'Interest & Lending Engine' : 'Chit Fund & Auction Suite',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isInterest
                                      ? (isDark ? AppColors.indigo300 : AppColors.indigo600)
                                      : (isDark ? AppColors.emerald300 : AppColors.emerald600),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: context.cardBg.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.cardBorder),
                          ),
                          child: Icon(
                            isDark ? LucideIcons.sun : LucideIcons.moon,
                            size: 16,
                            color: isDark ? AppColors.amber400 : AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Login Card
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 440),
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCard
                              : Colors.white.withOpacity(0.95),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: context.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(isDark ? 0.60 : 0.08),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Logo & Heading
                            Center(
                              child: isInterest
                                  ? const FinLendLogo(size: 52, variant: FinLendLogoVariant.appIcon)
                                  : Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [AppColors.emerald600, AppColors.teal600],
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Icon(LucideIcons.layers, color: Colors.white, size: 26),
                                    ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isInterest ? 'FinLend Pro Login' : 'ChitFund Pro Login',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isInterest
                                  ? 'Sign in to manage interest schemes, loans, customer ledgers & collections'
                                  : 'Sign in for chit funds, auctions, commissions & route collections',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                            ),
                            const SizedBox(height: 18),

                            // Business Switcher Pill
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: context.wellBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: context.cardBorder),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _handleSwitchBusiness('chitfund'),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(vertical: 9),
                                        decoration: BoxDecoration(
                                          color: !isInterest ? AppColors.emerald600 : Colors.transparent,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  LucideIcons.layers,
                                                  size: 14,
                                                  color: !isInterest ? Colors.white : context.textSecondary,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'ChitFund Pro',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: !isInterest ? Colors.white : context.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _handleSwitchBusiness('interest'),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(vertical: 9),
                                        decoration: BoxDecoration(
                                          color: isInterest ? AppColors.indigo600 : Colors.transparent,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6),
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  LucideIcons.percent,
                                                  size: 14,
                                                  color: isInterest ? Colors.white : context.textSecondary,
                                                ),
                                                const SizedBox(width: 6),
                                                Text(
                                                  'FinLend Pro',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: isInterest ? Colors.white : context.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Select Access Role
                            Text(
                              'Select Access Role',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: context.textBody,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: _RoleToggleButton(
                                    label: 'Admin Portal',
                                    icon: LucideIcons.shieldCheck,
                                    selected: _selectedRole == 'ADMIN',
                                    accent: isInterest ? AppColors.indigo600 : AppColors.blue600,
                                    onTap: () => _handleRoleChange('ADMIN'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _RoleToggleButton(
                                    label: 'Agent Portal',
                                    icon: LucideIcons.userCheck,
                                    selected: _selectedRole == 'COLLECTION_AGENT',
                                    accent: isInterest ? AppColors.indigo600 : AppColors.emerald600,
                                    onTap: () => _handleRoleChange('COLLECTION_AGENT'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Error / Success Alerts
                            if (displayError != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.rose500.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(LucideIcons.circleAlert, size: 16, color: AppColors.rose500),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        displayError,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark ? AppColors.rose300 : AppColors.rose600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            if (_successMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.emerald500.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.emerald500.withOpacity(0.35)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(LucideIcons.circleCheck, size: 16, color: AppColors.emerald500),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _successMessage!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? AppColors.emerald300 : AppColors.emerald600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Username Field
                            Text(
                              _selectedRole == 'ADMIN' ? 'Admin Username' : 'Agent Username / ID',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: context.textBody,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _usernameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: _selectedRole == 'ADMIN' ? 'e.g. admin' : 'e.g. agent1',
                                prefixIcon: Icon(LucideIcons.userCheck, size: 16, color: context.textMuted),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Password Field
                            Text(
                              'Password / PIN',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: context.textBody,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _passwordCtrl,
                              obscureText: !_showPassword,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _isSubmitting ? null : _handleSubmit(),
                              decoration: InputDecoration(
                                hintText: 'Enter your secret password',
                                prefixIcon: Icon(LucideIcons.lock, size: 16, color: context.textMuted),
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _showPassword = !_showPassword),
                                  icon: Icon(
                                    _showPassword ? LucideIcons.eyeOff : LucideIcons.eye,
                                    size: 16,
                                    color: context.textMuted,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Gradient Submit Button
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isInterest
                                      ? const [AppColors.indigo600, AppColors.purple600]
                                      : const [AppColors.emerald600, AppColors.teal600],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isInterest ? AppColors.indigo600 : AppColors.emerald600)
                                        .withOpacity(0.32),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: _isSubmitting ? null : _handleSubmit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                ),
                                child: _isSubmitting
                                    ? const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                            ),
                                            SizedBox(width: 8),
                                            Text('Verifying session...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                          ],
                                        ),
                                      )
                                    : FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              'Sign In to ${isInterest ? "FinLend Pro" : "ChitFund Pro"}',
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(LucideIcons.arrowRight, size: 16),
                                          ],
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Footer matching LoginPage.jsx
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Text(
                    '© $year ${isInterest ? "FinLend Pro Lending Platform" : "ChitFund Pro Management System"}. Banking-Grade Security.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: context.textMuted),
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

class _RoleToggleButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _RoleToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? accent.withOpacity(0.14) : context.wellBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent : context.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: selected ? accent : context.textSecondary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? accent : context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
