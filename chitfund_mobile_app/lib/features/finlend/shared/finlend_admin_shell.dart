import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/notifications/notification_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_finlend_background.dart';
import '../../../shared/widgets/confirm_modal.dart';
import '../../../shared/widgets/finlend_logo.dart';
import '../../../shared/widgets/notification_bell.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/theme_provider.dart';
import 'change_password_modal.dart';
import 'finlend_widgets.dart';

/// FinLend Pro Admin & Staff Suite Shell (`InterestAppLayout` + `DesktopRail` + `BottomNav`).
class FinLendAdminShell extends ConsumerStatefulWidget {
  final String currentRoute;
  final ValueChanged<String> onNavigate;
  final Widget child;

  const FinLendAdminShell({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    required this.child,
  });

  @override
  ConsumerState<FinLendAdminShell> createState() => _FinLendAdminShellState();
}

class _FinLendAdminShellState extends ConsumerState<FinLendAdminShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _pwdDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForcedPassword());
  }

  @override
  void didUpdateWidget(covariant FinLendAdminShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkForcedPassword();
  }

  void _checkForcedPassword() {
    final mustChange =
        ref.read(authProvider).user?.interestProfile?.mustChangePassword == true;
    if (mustChange && !_pwdDialogOpen && mounted) {
      _pwdDialogOpen = true;
      FinLendChangePasswordModal.show(
        context,
        forced: true,
        onDone: () => _pwdDialogOpen = false,
      );
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await ConfirmModal.show(
      context,
      title: 'Sign Out of FinLend Pro?',
      message: 'Confirm signing out of FinLend Pro Lending Services.',
      confirmLabel: 'Logout',
      variant: ConfirmVariant.danger,
    );
    if (ok == true && mounted) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    final unread = ref.watch(notificationProvider).unreadCount;
    final user = auth.user;
    final interestRole = user?.effectiveInterestRole ?? 'OWNER';
    final canManageStaff = interestRole == 'OWNER' ||
        (user?.interestProfile?.permissions.manageUsers ?? false);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: context.scaffoldBg,
      drawer: Drawer(
        backgroundColor: isDark ? AppColors.darkSidebar : AppColors.lightCard,
        child: SafeArea(
          child: Column(
            children: [
              // Brand Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 10, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.cardBorder)),
                ),
                child: Row(
                  children: [
                    const FinLendLogo(size: 38, variant: FinLendLogoVariant.appIcon),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FinLend Pro',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: context.textPrimary,
                            ),
                          ),
                          const Text(
                            'LENDING & COLLECTIONS',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.indigo500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  children: [
                    _drawerItem('Home', '/interest/home', LucideIcons.house),
                    _drawerItem('Collect', '/interest/collect', LucideIcons.coins),
                    _drawerItem('Customers', '/interest/customers', LucideIcons.users),
                    if (canManageStaff)
                      _drawerItem(
                          'Staff & Agents', '/interest/more/users', LucideIcons.userCheck),
                    _drawerItem('Reports', '/interest/reports', LucideIcons.fileText),
                    _drawerItem('Notifications', '/interest/notifications', LucideIcons.bell,
                        badge: unread),
                    _drawerItem('More', '/interest/more', LucideIcons.ellipsis),
                    if (user?.isSuperAdmin == true ||
                        user?.assignedBusiness == 'ALL' ||
                        (user?.isAdmin == true && user?.assignedBusiness != 'CHITFUND')) ...[
                      const Divider(height: 20),
                      ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13)),
                        tileColor: AppColors.emerald600.withOpacity(0.1),
                        leading: const Icon(LucideIcons.layers,
                            size: 18, color: AppColors.emerald600),
                        title: const Text(
                          'Switch to ChitFund',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.emerald600,
                          ),
                        ),
                        subtitle: Text(
                          'Chit Groups & Auctions',
                          style: TextStyle(fontSize: 10, color: context.textMuted),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          ref.read(authProvider.notifier).setBusiness('chitfund');
                          widget.onNavigate(
                            user?.isAdmin == true ? '/admin/dashboard' : '/agent/tasks',
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              // Profile + RoleChip + Theme + Logout
              Container(
                margin: const EdgeInsets.all(10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.wellBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.indigo600,
                          child: Text(
                            (user != null && user.fullName.trim().isNotEmpty)
                                ? user.fullName.trim()[0].toUpperCase()
                                : 'A',
                            style: const TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.fullName ?? 'Administrator',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                    color: context.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              RoleChip(role: interestRole),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                ref.read(themeProvider.notifier).toggleTheme(),
                            icon: Icon(isDark ? LucideIcons.sun : LucideIcons.moon,
                                size: 14),
                            label: Text(isDark ? 'Light' : 'Dark',
                                style: const TextStyle(fontSize: 11)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _confirmLogout,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.rose600,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(LucideIcons.logOut, size: 14),
                            label: const Text('Logout', style: TextStyle(fontSize: 11)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: AnimatedFinLendBackground()),
          Column(
            children: [
              // Mobile Top Header
              SafeArea(
                bottom: false,
                child: Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        icon: Icon(LucideIcons.menu, size: 20, color: context.textPrimary),
                      ),
                      const FinLendLogo(size: 32, variant: FinLendLogoVariant.appIcon),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'FinLend Pro',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: context.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      NotificationBell(
                        onOpenCenter: () => widget.onNavigate('/interest/notifications'),
                        onNotificationTap: (n) =>
                            widget.onNavigate(n.link ?? '/interest/notifications'),
                      ),
                      IconButton(
                        onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
                        icon: Icon(
                          isDark ? LucideIcons.sun : LucideIcons.moon,
                          size: 18,
                          color: isDark ? AppColors.amber400 : context.textSecondary,
                        ),
                      ),
                      IconButton(
                        onPressed: _confirmLogout,
                        icon: const Icon(LucideIcons.logOut, size: 18, color: AppColors.rose500),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(child: widget.child),
            ],
          ),
        ],
      ),
      // 5-Tab Bottom Navigation (`BottomNav.jsx`)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.navBg,
          border: Border(top: BorderSide(color: context.navBorder)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _tab('Home', '/interest/home', LucideIcons.house),
                _tab('Collect', '/interest/collect', LucideIcons.coins),
                _tab('Customers', '/interest/customers', LucideIcons.users),
                _tab('Reports', '/interest/reports', LucideIcons.fileChartColumn),
                _tab('More', '/interest/more', LucideIcons.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _drawerItem(String label, String path, IconData icon, {int badge = 0}) {
    final active = widget.currentRoute == path ||
        (path != '/interest/more' &&
            path != '/interest/home' &&
            widget.currentRoute.startsWith('$path/'));
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: active
          ? BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppColors.indigo600, AppColors.purple600]),
              borderRadius: BorderRadius.circular(14),
            )
          : null,
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(icon, size: 18, color: active ? Colors.white : context.textSecondary),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? Colors.white : context.textPrimary,
          ),
        ),
        trailing: badge > 0
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: active ? Colors.white : AppColors.rose500,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge > 99 ? '99+' : '$badge',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: active ? AppColors.indigo600 : Colors.white,
                  ),
                ),
              )
            : null,
        onTap: () {
          Navigator.pop(context);
          widget.onNavigate(path);
        },
      ),
    );
  }

  Widget _tab(String label, String path, IconData icon) {
    final active = widget.currentRoute == path ||
        (path != '/interest/home' && widget.currentRoute.startsWith('$path/'));
    final c = active ? AppColors.indigo600 : context.textMuted;
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onNavigate(path);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: active
                  ? BoxDecoration(
                      color: AppColors.indigo600.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                    )
                  : null,
              child: Icon(icon, size: 19, color: c),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: c,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
