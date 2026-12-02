import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/notifications/notification_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_chit_background.dart';
import '../../../shared/widgets/confirm_modal.dart';
import '../../../shared/widgets/notification_bell.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/theme_provider.dart';

class AgentNavItem {
  final String name;
  final String path;
  final IconData icon;
  final bool showUnreadBadge;

  const AgentNavItem({
    required this.name,
    required this.path,
    required this.icon,
    this.showUnreadBadge = false,
  });
}

const List<AgentNavItem> kChitFundAgentNavItems = [
  AgentNavItem(name: "Today's Tasks", path: '/agent/tasks', icon: LucideIcons.squareCheckBig),
  AgentNavItem(name: 'Chit Routes', path: '/agent/routes', icon: LucideIcons.compass),
  AgentNavItem(name: 'Pending Dues', path: '/agent/pending-dues', icon: LucideIcons.circleAlert),
  AgentNavItem(name: 'Day Closing', path: '/agent/day-closing', icon: LucideIcons.banknote),
  AgentNavItem(name: 'Leave Calendar', path: '/agent/leaves', icon: LucideIcons.calendarDays),
  AgentNavItem(name: 'Collection History', path: '/agent/history', icon: LucideIcons.history),
  AgentNavItem(
    name: 'Notifications',
    path: '/agent/notifications',
    icon: LucideIcons.bell,
    showUnreadBadge: true,
  ),
  AgentNavItem(name: 'My Profile', path: '/agent/profile', icon: LucideIcons.userCheck),
];

const Map<String, String> kAgentPageTitles = {
  '/agent/tasks': 'Tasks',
  '/agent/routes': 'Routes',
  '/agent/pending-dues': 'Pending',
  '/agent/day-closing': 'Closing',
  '/agent/leaves': 'Leaves',
  '/agent/history': 'History',
  '/agent/notifications': 'Alerts',
  '/agent/profile': 'Profile',
  '/agent/dashboard': 'Portal',
};

/// ChitFund Pro Field Agent Portal Shell (`AgentLayout` + `AgentSidebar` + `MobileBottomNav`).
class ChitFundAgentShell extends ConsumerStatefulWidget {
  final String currentRoute;
  final ValueChanged<String> onNavigate;
  final Widget child;

  const ChitFundAgentShell({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    required this.child,
  });

  @override
  ConsumerState<ChitFundAgentShell> createState() => _ChitFundAgentShellState();
}

class _ChitFundAgentShellState extends ConsumerState<ChitFundAgentShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> _confirmLogout() async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Sign Out of Agent Portal?',
      message: 'Ensure any cash collections are saved or handed over before signing out.',
      confirmLabel: 'Logout',
      variant: ConfirmVariant.danger,
    );
    if (confirmed == true && mounted) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    final unread = ref.watch(notificationProvider).unreadCount;
    final user = auth.user;
    final title = kAgentPageTitles[widget.currentRoute] ?? 'Tasks';
    final canSwitchFinLend =
        (user?.assignedBusiness == 'ALL' || (user?.isSuperAdmin ?? false));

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
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.blue600, AppColors.indigo600, AppColors.teal600],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(LucideIcons.building2, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ChitFund Pro',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: context.textPrimary,
                            ),
                          ),
                          const Text(
                            'FIELD AGENT PORTAL',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: AppColors.blue500,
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
              // Agent Identity Card
              Container(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.blue600.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.blue600.withOpacity(0.25)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.blue600,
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
                            user?.fullName ?? 'Field Agent',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: context.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '@${user?.username ?? 'agent'} · Collection Agent',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.blue500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Scrollable Menu
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                      child: Text(
                        'MENU',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: context.textMuted,
                        ),
                      ),
                    ),
                    ...kChitFundAgentNavItems.map((item) {
                      final active = widget.currentRoute == item.path;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: active
                            ? BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [AppColors.blue600, AppColors.indigo600],
                                ),
                                borderRadius: BorderRadius.circular(13),
                              )
                            : null,
                        child: ListTile(
                          dense: true,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13)),
                          leading: Icon(
                            item.icon,
                            size: 18,
                            color: active ? Colors.white : context.textSecondary,
                          ),
                          title: Text(
                            item.name,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                              color: active ? Colors.white : context.textPrimary,
                            ),
                          ),
                          trailing: item.showUnreadBadge && unread > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: active ? Colors.white : AppColors.rose600,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$unread',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: active ? AppColors.blue600 : Colors.white,
                                    ),
                                  ),
                                )
                              : null,
                          onTap: () {
                            Navigator.of(context).pop();
                            widget.onNavigate(item.path);
                          },
                        ),
                      );
                    }),
                    if (canSwitchFinLend) ...[
                      const Divider(height: 18),
                      ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13)),
                        leading: const Icon(LucideIcons.arrowRightLeft,
                            size: 18, color: AppColors.indigo500),
                        title: Text(
                          'Switch to FinLend Pro',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Loans & Interest Agent Portal',
                          style: TextStyle(fontSize: 10, color: AppColors.indigo500),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          ref.read(authProvider.notifier).setBusiness('interest');
                          widget.onNavigate('/interest/agent/collections');
                        },
                      ),
                    ],
                  ],
                ),
              ),
              // Drawer Footer Actions
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: context.cardBorder)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => ref.read(themeProvider.notifier).toggleTheme(),
                        icon: Icon(isDark ? LucideIcons.sun : LucideIcons.moon, size: 15),
                        label: Text(isDark ? 'Light' : 'Dark', style: const TextStyle(fontSize: 12)),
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
                        icon: const Icon(LucideIcons.logOut, size: 15),
                        label: const Text('Logout', style: TextStyle(fontSize: 12)),
                      ),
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
          const Positioned.fill(child: AnimatedChitBackground()),
          Column(
            children: [
              // Sticky Top Navbar Island
              SafeArea(
                bottom: false,
                child: Container(
                  height: 58,
                  margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: context.navBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.navBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.35 : 0.05),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        icon: Icon(LucideIcons.menu, size: 20, color: context.textPrimary),
                        tooltip: 'Toggle agent menu',
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: context.textPrimary,
                              ),
                            ),
                            Text(
                              'Agent · ${user?.fullName ?? 'Agent'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10.5, color: context.textMuted),
                            ),
                          ],
                        ),
                      ),
                      NotificationBell(
                        onOpenCenter: () => widget.onNavigate('/agent/notifications'),
                        onNotificationTap: (n) =>
                            widget.onNavigate(n.link ?? '/agent/notifications'),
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
                _bottomTab(
                  label: 'Tasks',
                  icon: LucideIcons.squareCheckBig,
                  active: widget.currentRoute == '/agent/tasks',
                  onTap: () => widget.onNavigate('/agent/tasks'),
                ),
                _bottomTab(
                  label: 'History',
                  icon: LucideIcons.clock,
                  active: widget.currentRoute == '/agent/history',
                  onTap: () => widget.onNavigate('/agent/history'),
                ),
                _bottomTab(
                  label: 'Routes',
                  icon: LucideIcons.compass,
                  active: widget.currentRoute == '/agent/routes',
                  onTap: () => widget.onNavigate('/agent/routes'),
                ),
                _bottomTab(
                  label: 'Menu',
                  icon: LucideIcons.menu,
                  active: false,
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

  Widget _bottomTab({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    final c = active ? AppColors.blue600 : context.textMuted;
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: c),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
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
