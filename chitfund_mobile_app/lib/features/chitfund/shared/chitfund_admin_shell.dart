import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_chit_background.dart';
import '../../../shared/widgets/confirm_modal.dart';
import '../../../shared/widgets/finlend_logo.dart';
import '../../../shared/widgets/notification_bell.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/theme_provider.dart';

class AdminNavItem {
  final String route;
  final String label;
  final IconData icon;
  final Color color;
  final bool hasNotificationBadge;

  const AdminNavItem({
    required this.route,
    required this.label,
    required this.icon,
    required this.color,
    this.hasNotificationBadge = false,
  });
}

/// 1:1 parity with frontend/src/components/AdminLayout.jsx + Navbar.jsx + Sidebar.jsx + MobileBottomNav.jsx
class ChitFundAdminShell extends ConsumerStatefulWidget {
  final String currentRoute;
  final Widget child;
  final void Function(String route) onNavigate;
  final VoidCallback onSwitchToFinLend;
  final int unreadCount;

  const ChitFundAdminShell({
    super.key,
    required this.currentRoute,
    required this.child,
    required this.onNavigate,
    required this.onSwitchToFinLend,
    required this.unreadCount,
  });

  static const Map<String, String> titleMap = {
    '/admin/dashboard': 'Overview',
    '/admin/tracking': 'Tracking',
    '/admin/chit-groups': 'Schemes',
    '/admin/auctions': 'Auctions',
    '/admin/users': 'Agents',
    '/admin/agents': 'Agents',
    '/admin/leaves': 'Leaves',
    '/admin/holidays': 'Holidays',
    '/admin/day-reviews': 'Reviews',
    '/admin/collection-edits': 'Edits',
    '/admin/edit-requests': 'Edits',
    '/admin/members': 'Members',
    '/admin/collections': 'Collections',
    '/admin/profile': 'Profile',
    '/admin/commissions': 'Commissions',
    '/admin/earnings': 'Commissions',
    '/admin/reports': 'Reports',
    '/admin/notifications': 'Alerts',
    '/admin/audit': 'Logs',
    '/admin/logs': 'Logs',
    '/admin/settings': 'Settings',
  };

  static const List<AdminNavItem> navItems = [
    AdminNavItem(route: '/admin/dashboard', label: 'Dashboard', icon: LucideIcons.layoutDashboard, color: AppColors.blue600),
    AdminNavItem(route: '/admin/tracking', label: 'Live Tracking', icon: LucideIcons.compass, color: AppColors.cyan600),
    AdminNavItem(route: '/admin/chit-groups', label: 'Chit Schemes', icon: LucideIcons.layers, color: AppColors.indigo600),
    AdminNavItem(route: '/admin/auctions', label: 'Auctions', icon: LucideIcons.gavel, color: AppColors.amber600),
    AdminNavItem(route: '/admin/users', label: 'Agents', icon: LucideIcons.userCheck, color: AppColors.purple600),
    AdminNavItem(route: '/admin/leaves', label: 'Leaves', icon: LucideIcons.calendarDays, color: AppColors.emerald600),
    AdminNavItem(route: '/admin/holidays', label: 'Holidays', icon: LucideIcons.treePalm, color: AppColors.sky600),
    AdminNavItem(route: '/admin/day-reviews', label: 'Day Closings', icon: LucideIcons.clipboardCheck, color: AppColors.amber600),
    AdminNavItem(route: '/admin/collection-edits', label: 'Edit Requests', icon: LucideIcons.filePenLine, color: AppColors.rose500),
    AdminNavItem(route: '/admin/members', label: 'Members', icon: LucideIcons.users, color: AppColors.emerald600),
    AdminNavItem(route: '/admin/collections', label: 'Collections', icon: LucideIcons.receipt, color: AppColors.emerald600),
    AdminNavItem(route: '/admin/profile', label: 'Admin Profile', icon: LucideIcons.shield, color: AppColors.blue600),
    AdminNavItem(route: '/admin/reports', label: 'Reports', icon: LucideIcons.fileChartColumn, color: AppColors.blue600),
    AdminNavItem(
      route: '/admin/notifications',
      label: 'Notifications',
      icon: LucideIcons.bell,
      color: AppColors.rose500,
      hasNotificationBadge: true,
    ),
    AdminNavItem(route: '/admin/audit', label: 'Logs & Audit', icon: LucideIcons.history, color: AppColors.blue500),
    AdminNavItem(route: '/admin/settings', label: 'Settings', icon: LucideIcons.settings, color: AppColors.indigo500),
  ];

  @override
  ConsumerState<ChitFundAdminShell> createState() => _ChitFundAdminShellState();
}

class _ChitFundAdminShellState extends ConsumerState<ChitFundAdminShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> _confirmLogout() async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Confirm Sign Out',
      message: 'Are you sure you want to end your administrator session? You will be signed out of the Chit Fund management system safely.',
      confirmLabel: 'Yes, Sign Out',
      cancelLabel: 'Stay Logged In',
      variant: ConfirmVariant.danger,
      subtext: 'Tip: Active collections and database changes have already been safely synchronized.',
    );
    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isDark = context.isDark;
    final baseRoute = widget.currentRoute.split('?').first;
    final pageTitle = ChitFundAdminShell.titleMap[baseRoute] ?? 'Dashboard';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: context.scaffoldBg,
      drawer: Drawer(
        backgroundColor: context.navBg,
        width: 285,
        child: SafeArea(
          child: Column(
            children: [
              // Drawer Brand Header matching Sidebar.jsx
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: context.navBorder)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.blue600, AppColors.indigo600],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(LucideIcons.layers, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ChitFund Pro',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            'Business Portal',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                    ),
                  ],
                ),
              ),

              // Scrollable 16-item Navigation Menu
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  children: [
                    ...ChitFundAdminShell.navItems.map((item) {
                      final active = baseRoute == item.route ||
                          (item.route == '/admin/users' && baseRoute == '/admin/agents') ||
                          (item.route == '/admin/collection-edits' && baseRoute == '/admin/edit-requests') ||
                          (item.route == '/admin/profile' &&
                              (baseRoute == '/admin/commissions' || baseRoute == '/admin/earnings')) ||
                          (item.route == '/admin/audit' && baseRoute == '/admin/logs');

                      return Container(
                        margin: const EdgeInsets.only(bottom: 3),
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          tileColor: active ? item.color.withOpacity(0.14) : Colors.transparent,
                          leading: Icon(
                            item.icon,
                            size: 18,
                            color: active ? item.color : context.textSecondary,
                          ),
                          title: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                              color: active ? item.color : context.textBody,
                            ),
                          ),
                          trailing: item.hasNotificationBadge && widget.unreadCount > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.rose500,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    widget.unreadCount > 99 ? '99+' : '${widget.unreadCount}',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              : null,
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onNavigate(item.route);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // Switcher Banner + Footer matching Sidebar.jsx
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Column(
                  children: [
                    if (user?.isSuperAdmin == true ||
                        user?.assignedBusiness == 'ALL' ||
                        (user?.isAdmin == true && user?.assignedBusiness != 'INTEREST'))
                      InkWell(
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onSwitchToFinLend();
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isDark
                                  ? [AppColors.indigo600.withOpacity(0.24), AppColors.purple600.withOpacity(0.18)]
                                  : [AppColors.indigo50, const Color(0xFFF3E8FF)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.indigo500.withOpacity(0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const FinLendLogo(size: 30, variant: FinLendLogoVariant.appIcon),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'FinLend Pro',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: isDark ? AppColors.indigo300 : AppColors.indigo600,
                                      ),
                                    ),
                                    Text(
                                      'Interest & Loans →',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ChitFund Pro',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.textPrimary),
                            ),
                            Text(
                              'Internal Financial Operations',
                              style: TextStyle(fontSize: 10, color: context.textMuted),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _confirmLogout();
                          },
                          icon: const Icon(LucideIcons.logOut, size: 17, color: AppColors.rose500),
                          tooltip: 'Logout',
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
        fit: StackFit.expand,
        children: [
          const AnimatedChitBackground(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Floating Top Navbar Island matching Navbar.jsx
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkCard.withOpacity(0.95)
                        : Colors.white.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.navBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.45 : 0.06),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => _scaffoldKey.currentState?.openDrawer(),
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(LucideIcons.menu, size: 20, color: context.textBody),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pageTitle,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: context.textPrimary,
                              ),
                            ),
                            Text(
                              'Chit Fund Ledger',
                              maxLines: 1,
                              style: TextStyle(fontSize: 10, color: context.textMuted),
                            ),
                          ],
                        ),
                      ),
                      if (user?.isSuperAdmin == true ||
                          user?.assignedBusiness == 'ALL' ||
                          (user?.isAdmin == true && user?.assignedBusiness != 'INTEREST')) ...[
                        InkWell(
                          onTap: widget.onSwitchToFinLend,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.indigo500.withOpacity(isDark ? 0.18 : 0.10),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.indigo500.withOpacity(0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const FinLendLogo(size: 16, variant: FinLendLogoVariant.symbol),
                                const SizedBox(width: 4),
                                Text(
                                  'FinLend',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? AppColors.indigo300 : AppColors.indigo600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      NotificationBell(
                        onOpenCenter: () => widget.onNavigate('/admin/notifications'),
                        onNotificationTap: (n) {
                          if (n.link != null && n.link!.startsWith('/admin')) {
                            widget.onNavigate(n.link!);
                          } else {
                            widget.onNavigate('/admin/notifications');
                          }
                        },
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => ref.read(themeProvider.notifier).toggleTheme(),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSlateCard.withOpacity(0.6)
                                : Colors.white.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: context.cardBorder),
                          ),
                          child: Icon(
                            isDark ? LucideIcons.sun : LucideIcons.moon,
                            size: 17,
                            color: isDark ? AppColors.amber400 : AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _confirmLogout,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppColors.blue600, AppColors.indigo600],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            user?.fullName.isNotEmpty == true ? user!.fullName[0].toUpperCase() : 'A',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Main Page Content
                Expanded(child: widget.child),
              ],
            ),
          ),
        ],
      ),
      // Sticky Mobile 4-Tab Bottom Navigation matching MobileBottomNav.jsx (Overview, Collections, Chits, Menu)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSidebar.withOpacity(0.96)
              : Colors.white.withOpacity(0.96),
          border: Border(top: BorderSide(color: context.cardBorder)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _BottomTabItem(
                  icon: LucideIcons.layoutDashboard,
                  label: 'Overview',
                  selected: baseRoute == '/admin/dashboard',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onNavigate('/admin/dashboard');
                  },
                ),
                _BottomTabItem(
                  icon: LucideIcons.wallet,
                  label: 'Collections',
                  selected: baseRoute == '/admin/collections',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onNavigate('/admin/collections');
                  },
                ),
                _BottomTabItem(
                  icon: LucideIcons.layers,
                  label: 'Chits',
                  selected: baseRoute == '/admin/chit-groups',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onNavigate('/admin/chit-groups');
                  },
                ),
                _BottomTabItem(
                  icon: LucideIcons.menu,
                  label: 'Menu',
                  selected: false,
                  isMenuButton: true,
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    _scaffoldKey.currentState?.openDrawer();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool isMenuButton;
  final VoidCallback onTap;

  const _BottomTabItem({
    required this.icon,
    required this.label,
    required this.selected,
    this.isMenuButton = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = context.isDark ? AppColors.blue400 : AppColors.blue600;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isMenuButton
                    ? (context.isDark ? AppColors.darkSlateHover : AppColors.lightWell)
                    : (selected ? activeColor.withOpacity(0.14) : Colors.transparent),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 19,
                color: selected ? activeColor : context.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected || isMenuButton ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? activeColor : context.textSecondary,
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
