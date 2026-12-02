import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../../auth/presentation/theme_provider.dart';
import '../../shared/change_password_modal.dart';
import '../../shared/finlend_widgets.dart';

/// FinLend Pro More / Settings & Operational Setup (`/interest/more` — mirrors FinLendMorePage.jsx).
class FinLendMoreScreen extends ConsumerStatefulWidget {
  final ValueChanged<String> onNavigate;

  const FinLendMoreScreen({super.key, required this.onNavigate});

  @override
  ConsumerState<FinLendMoreScreen> createState() => _FinLendMoreScreenState();
}

class _FinLendMoreScreenState extends ConsumerState<FinLendMoreScreen> {
  bool _appLockEnabled = false;
  String _msgLang = 'en';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final lock = await SecureStorageService.getAppLockEnabled();
    final lang = await SecureStorageService.getMessageLanguage();
    if (mounted) {
      setState(() {
        _appLockEnabled = lock;
        _msgLang = lang;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final onNavigate = widget.onNavigate;
    final user = ref.watch(authProvider).user;
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    final interestRole = user?.effectiveInterestRole ?? 'OWNER';
    final canManageUsers = interestRole == 'OWNER' ||
        (user?.interestProfile?.permissions.manageUsers ?? false);
    final canSwitchChit = (user?.isSuperAdmin == true ||
        user?.assignedBusiness == 'ALL' ||
        (user?.isAdmin == true && user?.assignedBusiness != 'CHITFUND'));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(
          'More',
          style: TextStyle(
              fontWeight: FontWeight.w900, fontSize: 20, color: context.textPrimary),
        ),
        Text(
          'Settings, lending schemes, agents & system controls',
          style: TextStyle(fontSize: 12, color: context.textSecondary),
        ),
        const SizedBox(height: 14),

        // Profile Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.indigo600, AppColors.purple600]),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  (user != null && user.fullName.trim().isNotEmpty)
                      ? user.fullName.trim()[0].toUpperCase()
                      : 'A',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'Administrator',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: context.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        RoleChip(role: interestRole),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'FinLend Operations',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.emerald600.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Active',
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.emerald600),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text('LENDING SETUP',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: context.textMuted)),
        ),
        Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            children: [
              _menuTile(
                context,
                icon: LucideIcons.percent,
                color: AppColors.indigo500,
                title: 'Loan Types',
                subtitle: 'Configure daily & monthly interest schemes',
                onTap: () => onNavigate('/interest/more/loan-types'),
              ),
              if (canManageUsers) ...[
                const Divider(height: 1),
                _menuTile(
                  context,
                  icon: LucideIcons.userCheck,
                  color: AppColors.purple500,
                  title: 'Users & Staff Permissions',
                  subtitle: 'Roles, borrower assignments & toggles',
                  onTap: () => onNavigate('/interest/more/users'),
                ),
                const Divider(height: 1),
                _menuTile(
                  context,
                  icon: LucideIcons.banknote,
                  color: AppColors.amber600,
                  title: 'Day Closings & Agent Handovers',
                  subtitle: 'Approve agent cash counts & flag discrepancies',
                  onTap: () => onNavigate('/interest/day-closings'),
                ),
              ],
              const Divider(height: 1),
              _menuTile(
                context,
                icon: LucideIcons.clock,
                color: AppColors.emerald600,
                title: 'Submit Daily Work & Handover',
                subtitle: 'Preview daily totals & send closing handover',
                onTap: () => onNavigate('/interest/day-closing'),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text('ACCOUNT & SYSTEM',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: context.textMuted)),
        ),
        Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.cardBorder),
          ),
          child: Column(
            children: [
              _menuTile(
                context,
                icon: LucideIcons.keyRound,
                color: AppColors.blue600,
                title: 'Change Password',
                subtitle: 'Update your account login password',
                onTap: () => FinLendChangePasswordModal.show(context),
              ),
              if (canSwitchChit) ...[
                const Divider(height: 1),
                _menuTile(
                  context,
                  icon: LucideIcons.layers,
                  color: AppColors.emerald600,
                  title: 'Switch to ChitFund Pro',
                  subtitle: 'Chit Schemes, Auctions & Route Tracking',
                  onTap: () {
                    ref.read(authProvider.notifier).setBusiness('chitfund');
                    onNavigate(
                      user?.isAdmin == true ? '/admin/dashboard' : '/agent/tasks',
                    );
                  },
                ),
              ],
              const Divider(height: 1),
              _menuTile(
                context,
                icon: isDark ? LucideIcons.sun : LucideIcons.moon,
                color: AppColors.amber500,
                title: 'Appearance',
                subtitle: isDark ? 'Obsidian Dark Mode Active' : 'Clean Light Mode Active',
                onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
              ),
              if (!kIsWeb) ...[
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  value: _appLockEnabled,
                  onChanged: (v) async {
                    setState(() => _appLockEnabled = v);
                    await SecureStorageService.saveAppLockEnabled(v);
                  },
                  secondary: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.indigo500.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.fingerprint, size: 17, color: AppColors.indigo500),
                  ),
                  title: Text(
                    'Phone PIN / Biometric Lock',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: context.textPrimary),
                  ),
                  subtitle: Text(
                    'Optional unlock when resuming app',
                    style: TextStyle(fontSize: 11, color: context.textMuted),
                  ),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.emerald500.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.languages, size: 17, color: AppColors.emerald500),
                ),
                title: Text(
                  'WhatsApp Message Language',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: context.textPrimary),
                ),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'en', label: Text('EN', style: TextStyle(fontSize: 11))),
                    ButtonSegment(value: 'te', label: Text('TE', style: TextStyle(fontSize: 11))),
                  ],
                  selected: {_msgLang},
                  onSelectionChanged: (s) async {
                    final next = s.first;
                    setState(() => _msgLang = next);
                    await SecureStorageService.saveMessageLanguage(next);
                    MessageTemplates.setLanguage(
                      next == 'te' ? AppMessageLanguage.te : AppMessageLanguage.en,
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              _menuTile(
                context,
                icon: LucideIcons.logOut,
                color: AppColors.rose600,
                title: 'Logout',
                subtitle: 'Sign out of FinLend Pro',
                onTap: () async {
                  final ok = await ConfirmModal.show(
                    context,
                    title: 'Sign Out?',
                    message: 'Confirm signing out of FinLend Pro.',
                    confirmLabel: 'Logout',
                    variant: ConfirmVariant.danger,
                  );
                  if (ok == true && context.mounted) {
                    await ref.read(authProvider.notifier).logout();
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _menuTile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
      title: Text(
        title,
        style: TextStyle(
            fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 11, color: context.textSecondary),
      ),
      trailing: Icon(LucideIcons.chevronRight, size: 16, color: context.textMuted),
    );
  }
}
