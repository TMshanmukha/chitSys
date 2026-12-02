import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'core/config/app_config.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/dio_client.dart';
import 'core/notifications/local_notification_service.dart';
import 'core/notifications/notification_provider.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/user_model.dart';
import 'features/auth/presentation/auth_provider.dart';
import 'features/auth/presentation/business_selector_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/not_found_screen.dart';
import 'features/auth/presentation/theme_provider.dart';
import 'features/chitfund/admin/auctions/auctions_screen.dart';
import 'features/chitfund/admin/audit/audit_logs_screen.dart';
import 'features/chitfund/admin/collection_edits/collection_edit_requests_screen.dart';
import 'features/chitfund/admin/collections/collections_screen.dart';
import 'features/chitfund/admin/commissions/admin_commissions_screen.dart';
import 'features/chitfund/admin/dashboard/admin_dashboard_screen.dart';
import 'features/chitfund/admin/day_reviews/admin_day_submissions_screen.dart';
import 'features/chitfund/admin/holidays/holidays_screen.dart';
import 'features/chitfund/admin/leaves/leave_management_screen.dart';
import 'features/chitfund/admin/members/members_screen.dart';
import 'features/chitfund/admin/notifications/notifications_screen.dart';
import 'features/chitfund/admin/reports/reports_screen.dart';
import 'features/chitfund/admin/schemes/chit_groups_screen.dart';
import 'features/chitfund/admin/settings/settings_screen.dart';
import 'features/chitfund/admin/tracking/route_tracking_screen.dart';
import 'features/chitfund/admin/users/users_screen.dart';
import 'features/chitfund/agent/dashboard/agent_dashboard_screen.dart';
import 'features/chitfund/agent/day_closing/agent_day_closing_screen.dart';
import 'features/chitfund/shared/chitfund_admin_shell.dart';
import 'features/chitfund/shared/chitfund_agent_shell.dart';
import 'features/finlend/admin/collect/finlend_collect_screen.dart';
import 'features/finlend/admin/customers/finlend_customers_screen.dart';
import 'features/finlend/admin/day_closing/finlend_agent_day_closing_screen.dart';
import 'features/finlend/admin/day_closings/finlend_admin_day_submissions_screen.dart';
import 'features/finlend/admin/home/finlend_home_screen.dart';
import 'features/finlend/admin/loan_types/finlend_loan_types_screen.dart';
import 'features/finlend/admin/more/finlend_more_screen.dart';
import 'features/finlend/admin/passbook/finlend_passbook_screen.dart';
import 'features/finlend/admin/reports/finlend_reports_screen.dart';
import 'features/finlend/admin/users/finlend_users_screen.dart';
import 'features/finlend/agent/interest_agent_portal_screen.dart';
import 'features/finlend/shared/finlend_admin_shell.dart';
import 'shared/widgets/toast_overlay.dart';
import 'shared/widgets/welcome_celebration_modal.dart';

class ChitFundApp extends ConsumerStatefulWidget {
  const ChitFundApp({super.key});

  @override
  ConsumerState<ChitFundApp> createState() => _ChitFundAppState();
}

class _ChitFundAppState extends ConsumerState<ChitFundApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  String _currentRoute = '/';
  final List<String> _history = ['/'];
  DateTime? _lastBackPressed;

  Timer? _timeSyncTimer;
  StreamSubscription<Map<String, dynamic>>? _notifTapSub;
  StreamSubscription<bool>? _connSub;
  bool _isOnline = ConnectivityService.instance.isOnline;
  bool _appLocked = false;
  bool _unlocking = false;
  bool _wasAuthenticated = false;
  String? _lastNotifBiz;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timeSyncTimer = Timer.periodic(
      AppConfig.timeSyncInterval,
      (_) => DioClient.syncServerTime(),
    );
    _notifTapSub = LocalNotificationService.instance.onNotificationTap.listen(
      _handleNotificationTap,
    );
    _connSub = ConnectivityService.instance.onStatusChanged.listen((online) {
      if (mounted) {
        setState(() => _isOnline = online);
        if (online) DioClient.syncServerTime();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timeSyncTimer?.cancel();
    _notifTapSub?.cancel();
    _connSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleResume();
    }
  }

  Future<void> _handleResume() async {
    DioClient.syncServerTime();
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) return;

    final alive = await ref.read(authProvider.notifier).checkInactivityOnResume();
    if (!alive || !mounted) return;

    ref.read(notificationProvider.notifier).fetchNotifications(isPolling: true);

    if (kIsWeb) return;
    final lockEnabled = await SecureStorageService.getAppLockEnabled();
    if (lockEnabled && mounted && !_appLocked) {
      setState(() => _appLocked = true);
      await _promptAppUnlock();
    }
  }

  Future<void> _promptAppUnlock() async {
    if (_unlocking) return;
    _unlocking = true;
    try {
      final localAuth = LocalAuthentication();
      final supported = await localAuth.isDeviceSupported();
      if (!supported) {
        if (mounted) setState(() => _appLocked = false);
        return;
      }
      final ok = await localAuth.authenticate(
        localizedReason: 'Unlock app to continue your session',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (ok && mounted) {
        setState(() => _appLocked = false);
      }
    } catch (_) {
      if (mounted) setState(() => _appLocked = false);
    } finally {
      _unlocking = false;
    }
  }

  void _handleNotificationTap(Map<String, dynamic> payload) {
    final auth = ref.read(authProvider);
    if (!auth.isAuthenticated) return;
    final rawLink = payload['link']?.toString() ?? '';
    final biz = payload['business']?.toString() ?? auth.activeBusiness;
    if (rawLink.isNotEmpty) {
      _navigate(rawLink);
      return;
    }
    final user = auth.user!;
    if (biz == 'interest') {
      _navigate(user.isAgent ? '/interest/agent/collections' : '/interest/notifications');
    } else {
      _navigate(user.isAgent ? '/agent/notifications' : '/admin/notifications');
    }
  }

  void _navigate(String route, {bool replace = false}) {
    final target = route.isEmpty ? '/' : route;
    if (target == _currentRoute) return;

    final path = Uri.parse(target).path;
    if (path.startsWith('/interest')) {
      ref.read(authProvider.notifier).setBusiness('interest');
    } else if (path.startsWith('/admin') || path.startsWith('/agent')) {
      ref.read(authProvider.notifier).setBusiness('chitfund');
    }

    setState(() {
      if (replace && _history.isNotEmpty) {
        _history[_history.length - 1] = target;
      } else {
        _history.add(target);
      }
      _currentRoute = target;
    });
  }

  void _goBack() {
    if (_history.length > 1) {
      final target = _history[_history.length - 2];
      final path = Uri.parse(target).path;
      if (path.startsWith('/interest')) {
        ref.read(authProvider.notifier).setBusiness('interest');
      } else if (path.startsWith('/admin') || path.startsWith('/agent')) {
        ref.read(authProvider.notifier).setBusiness('chitfund');
      }
      setState(() {
        _history.removeLast();
        _currentRoute = _history.last;
      });
    } else {
      _navigate(_homeRouteForAuth(ref.read(authProvider)), replace: true);
    }
  }

  String _homeRouteForAuth(AuthState auth) {
    final user = auth.user;
    if (user == null) return '/';
    final biz = _effectiveBusinessForUser(user, auth.activeBusiness);
    if (biz == 'interest') {
      final iRole = user.effectiveInterestRole;
      return (iRole == 'AGENT' || user.isAgent)
          ? '/interest/agent/collections'
          : '/interest/home';
    }
    return user.isAdmin ? '/admin/dashboard' : '/agent/tasks';
  }

  String _effectiveBusinessForUser(UserModel user, String selectedBiz) {
    if (!user.isSuperAdmin && user.assignedBusiness == 'INTEREST') {
      return 'interest';
    }
    if (!user.isSuperAdmin && user.assignedBusiness == 'CHITFUND') {
      return 'chitfund';
    }
    if (user.isAgent) {
      if (user.assignedBusiness == 'INTEREST') return 'interest';
      if (user.assignedBusiness == 'CHITFUND') return 'chitfund';
    }
    return selectedBiz == 'interest' ? 'interest' : 'chitfund';
  }

  /// Mirrors ProtectedRoute.jsx business/role enforcement strictly.
  String _resolveAuthorizedRoute(AuthState auth) {
    if (!auth.isAuthenticated) {
      final path = Uri.parse(_currentRoute).path;
      if (path == '/login') return _currentRoute;
      return '/';
    }

    final user = auth.user!;
    final uri = Uri.parse(_currentRoute);
    final path = uri.path;

    // Authenticated users visiting selector or login go straight to home portal
    if (path == '/' || path == '/login') {
      return _homeRouteForAuth(auth);
    }

    // Strict business isolation for non-super-admin business-locked users
    if (!user.isSuperAdmin) {
      if (user.assignedBusiness == 'CHITFUND' && path.startsWith('/interest')) {
        return user.isAdmin ? '/admin/dashboard' : '/agent/tasks';
      }
      if (user.assignedBusiness == 'INTEREST' && !path.startsWith('/interest')) {
        return _homeRouteForAuth(auth);
      }
    }

    // Strict business isolation for COLLECTION_AGENT
    if (user.isAgent) {
      if (path.startsWith('/admin')) {
        return _homeRouteForAuth(auth);
      }
      if (user.assignedBusiness == 'CHITFUND' && path.startsWith('/interest')) {
        return '/agent/tasks';
      }
      if (user.assignedBusiness == 'INTEREST' && !path.startsWith('/interest')) {
        return '/interest/agent/collections';
      }
      // Agents cannot enter FinLend admin pages
      if (path.startsWith('/interest') && !path.startsWith('/interest/agent')) {
        return '/interest/agent/collections';
      }
    }

    // Admin portal guards
    if (user.isAdmin) {
      if (path.startsWith('/agent')) {
        return '/admin/dashboard';
      }
      if (path.startsWith('/interest/agent') &&
          user.effectiveInterestRole != 'AGENT') {
        return '/interest/home';
      }
    }

    return _currentRoute;
  }

  Widget _buildActiveScreen(AuthState auth, String route) {
    if (auth.loading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Verifying secure session...', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      );
    }

    final uri = Uri.parse(route);
    final path = uri.path;

    if (!auth.isAuthenticated) {
      if (path == '/login') {
        final biz = uri.queryParameters['business'] ?? auth.activeBusiness;
        return LoginScreen(
          initialBusiness: biz,
          onBackToSelector: () => _navigate('/', replace: true),
        );
      }
      return BusinessSelectorScreen(
        onSelectBusiness: (biz) {
          ref.read(authProvider.notifier).setBusiness(biz);
          _navigate('/login?business=$biz');
        },
      );
    }

    final user = auth.user!;

    // ==================== FINLEND PRO PORTALS ====================
    if (path.startsWith('/interest/agent')) {
      return InterestAgentPortalScreen(
        initialRoute: path,
        onNavigate: _navigate,
      );
    }

    if (path.startsWith('/interest')) {
      Widget body;
      if (path == '/interest' || path == '/interest/home') {
        body = FinLendHomeScreen(onNavigate: _navigate);
      } else if (path == '/interest/collect') {
        body = FinLendCollectScreen(onNavigate: _navigate);
      } else if (path == '/interest/customers') {
        body = FinLendCustomersScreen(onNavigate: _navigate);
      } else if (path.startsWith('/interest/customers/')) {
        final idStr = path.split('/').last;
        final custId = int.tryParse(idStr);
        body = custId != null
            ? FinLendPassbookScreen(
                customerId: custId,
                onBack: () => _navigate('/interest/customers'),
              )
            : NotFoundScreen(
                isAuthenticated: true,
                onGoBack: _goBack,
                onReturnHome: () => _navigate('/interest/home', replace: true),
              );
      } else if (path == '/interest/reports') {
        body = const FinLendReportsScreen();
      } else if (path == '/interest/more') {
        body = FinLendMoreScreen(onNavigate: _navigate);
      } else if (path == '/interest/more/loan-types') {
        body = FinLendLoanTypesScreen(onBack: () => _navigate('/interest/more'));
      } else if (path.startsWith('/interest/more/users') ||
          path == '/interest/more/agents') {
        body = FinLendUsersScreen(onBack: () => _navigate('/interest/more'));
      } else if (path == '/interest/day-closing') {
        body = FinLendAgentDayClosingScreen(
          onBack: () => _navigate('/interest/more'),
        );
      } else if (path == '/interest/day-closings' ||
          path == '/interest/more/day-closings' ||
          path == '/interest/more/day-reviews') {
        body = FinLendAdminDaySubmissionsScreen(
          onBack: () => _navigate('/interest/more'),
        );
      } else if (path == '/interest/notifications') {
        body = NotificationsScreen(
          isFinLendContext: true,
          onNavigate: _navigate,
        );
      } else {
        return NotFoundScreen(
          isAuthenticated: true,
          onGoBack: _goBack,
          onReturnHome: () => _navigate('/interest/home', replace: true),
        );
      }

      return FinLendAdminShell(
        currentRoute: path,
        onNavigate: _navigate,
        child: body,
      );
    }

    // ==================== CHITFUND PRO AGENT PORTAL ====================
    if (path.startsWith('/agent')) {
      Widget body;
      if (path == '/agent' || path == '/agent/dashboard' || path == '/agent/tasks') {
        body = AgentDashboardScreen(defaultTab: 'tasks', onNavigate: _navigate);
      } else if (path == '/agent/routes') {
        body = AgentDashboardScreen(defaultTab: 'routes', onNavigate: _navigate);
      } else if (path == '/agent/pending-dues') {
        body = AgentDashboardScreen(defaultTab: 'pending-dues', onNavigate: _navigate);
      } else if (path == '/agent/history') {
        body = AgentDashboardScreen(defaultTab: 'history', onNavigate: _navigate);
      } else if (path == '/agent/profile') {
        body = AgentDashboardScreen(defaultTab: 'profile', onNavigate: _navigate);
      } else if (path == '/agent/day-closing') {
        body = const AgentDayClosingScreen();
      } else if (path == '/agent/leaves' || path == '/agent/holidays') {
        body = LeaveManagementScreen(onNavigate: _navigate);
      } else if (path == '/agent/notifications') {
        body = NotificationsScreen(
          isAgentContext: true,
          onNavigate: _navigate,
        );
      } else {
        return NotFoundScreen(
          isAuthenticated: true,
          onGoBack: _goBack,
          onReturnHome: () => _navigate('/agent/tasks', replace: true),
        );
      }

      return ChitFundAgentShell(
        currentRoute: path == '/agent/holidays' ? '/agent/leaves' : path,
        onNavigate: _navigate,
        child: body,
      );
    }

    // ==================== CHITFUND PRO ADMIN PORTAL ====================
    if (path.startsWith('/admin')) {
      Widget body;
      if (path == '/admin' || path == '/admin/dashboard') {
        body = AdminDashboardScreen(onNavigate: _navigate);
      } else if (path == '/admin/tracking') {
        body = RouteTrackingScreen(onNavigate: _navigate);
      } else if (path == '/admin/chit-groups') {
        body = ChitGroupsScreen(onNavigate: _navigate);
      } else if (path == '/admin/auctions') {
        body = const AuctionsScreen();
      } else if (path == '/admin/users' || path == '/admin/agents') {
        body = const UsersScreen();
      } else if (path == '/admin/leaves') {
        body = LeaveManagementScreen(onNavigate: _navigate);
      } else if (path == '/admin/holidays') {
        body = const HolidaysScreen();
      } else if (path == '/admin/day-reviews') {
        body = const AdminDaySubmissionsScreen();
      } else if (path == '/admin/collection-edits' ||
          path == '/admin/edit-requests') {
        body = const CollectionEditRequestsScreen();
      } else if (path == '/admin/members') {
        body = const MembersScreen();
      } else if (path == '/admin/collections') {
        final q = uri.queryParameters;
        body = CollectionsScreen(
          prefillGroupId: int.tryParse(q['group_id'] ?? ''),
          prefillMemberId: int.tryParse(q['member_id'] ?? ''),
          prefillDate: q['collection_date'],
          prefillAmount: double.tryParse(q['amount'] ?? ''),
        );
      } else if (path == '/admin/profile' ||
          path == '/admin/commissions' ||
          path == '/admin/earnings') {
        body = const AdminCommissionsScreen();
      } else if (path == '/admin/reports') {
        body = const ReportsScreen();
      } else if (path == '/admin/notifications') {
        body = NotificationsScreen(onNavigate: _navigate);
      } else if (path == '/admin/audit' || path == '/admin/logs') {
        body = const AuditLogsScreen();
      } else if (path == '/admin/settings') {
        body = const SettingsScreen();
      } else {
        return NotFoundScreen(
          isAuthenticated: true,
          onGoBack: _goBack,
          onReturnHome: () => _navigate('/admin/dashboard', replace: true),
        );
      }

      return ChitFundAdminShell(
        currentRoute: path,
        unreadCount: ref.watch(notificationProvider).unreadCount,
        onNavigate: _navigate,
        onSwitchToFinLend: () {
          if (user.assignedBusiness == 'ALL' || user.isAdmin) {
            ref.read(authProvider.notifier).setBusiness('interest');
            _navigate('/interest/home');
          }
        },
        child: body,
      );
    }

    return NotFoundScreen(
      isAuthenticated: true,
      onGoBack: _goBack,
      onReturnHome: () => _navigate(_homeRouteForAuth(auth), replace: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final auth = ref.watch(authProvider);

    // Sync notification polling & active business whenever auth transitions
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final effectiveBiz =
          auth.isAuthenticated ? _effectiveBusinessForUser(auth.user!, auth.activeBusiness) : auth.activeBusiness;
      if (_wasAuthenticated != auth.isAuthenticated) {
        _wasAuthenticated = auth.isAuthenticated;
        ref
            .read(notificationProvider.notifier)
            .startPollingIfAuthenticated(auth.isAuthenticated);
      }
      if (_lastNotifBiz != effectiveBiz) {
        _lastNotifBiz = effectiveBiz;
        ref.read(notificationProvider.notifier).setActiveBusiness(effectiveBiz);
      }
    });

    final authorizedRoute = auth.loading ? _currentRoute : _resolveAuthorizedRoute(auth);
    if (!auth.loading && authorizedRoute != _currentRoute) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final wasEntry = _currentRoute == '/' || _currentRoute.startsWith('/login');
        if (auth.isAuthenticated && wasEntry) {
          setState(() {
            _history
              ..clear()
              ..add(authorizedRoute);
            _currentRoute = authorizedRoute;
          });
        } else {
          _navigate(authorizedRoute, replace: true);
        }
      });
    }

    return MaterialApp(
      navigatorKey: _navKey,
      title: 'ChitFund Pro',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      builder: (context, child) {
        // Support up to 1.3x system font scale cleanly without RenderFlex overflow
        final mq = MediaQuery.of(context);
        final clampedScaler = mq.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.3);
        return MediaQuery(
          data: mq.copyWith(textScaler: clampedScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (auth.welcomeCelebration != null) {
            ref.read(authProvider.notifier).dismissWelcomeCelebration();
            return;
          }
          if (_history.length > 1) {
            _goBack();
            return;
          }
          final now = DateTime.now();
          if (_lastBackPressed != null &&
              now.difference(_lastBackPressed!) < const Duration(seconds: 2)) {
            SystemNavigator.pop();
          } else {
            _lastBackPressed = now;
            final navCtx = _navKey.currentContext;
            if (navCtx != null) {
              ToastBanner.show(
                navCtx,
                title: 'Exit App',
                message: 'Press back again to exit',
                type: ToastType.info,
                duration: const Duration(seconds: 2),
              );
            }
          }
        },
        child: Column(
          children: [
            if (!_isOnline)
              const Material(
                color: AppColors.amber600,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Row(
                      children: [
                        Icon(LucideIcons.wifiOff, size: 14, color: Colors.white),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Offline mode · Showing saved data. New payments require internet.',
                            style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOut,
                    child: KeyedSubtree(
                      key: ValueKey('${auth.isAuthenticated}-${Uri.parse(authorizedRoute).path}'),
                      child: _buildActiveScreen(auth, authorizedRoute),
                    ),
                  ),
                  if (auth.welcomeCelebration != null)
                    WelcomeCelebrationModal(
                      name: auth.welcomeCelebration!.name,
                      role: auth.welcomeCelebration!.role,
                      business: auth.welcomeCelebration!.business,
                      onDismiss: () =>
                          ref.read(authProvider.notifier).dismissWelcomeCelebration(),
                    ),
                  if (_appLocked)
                    Positioned.fill(
                      child: Material(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.lock, size: 42, color: AppColors.indigo500),
                                const SizedBox(height: 12),
                                const Text(
                                  'App Locked',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Verify phone PIN or fingerprint to resume.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12.5),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _promptAppUnlock,
                                  icon: const Icon(LucideIcons.fingerprint, size: 16),
                                  label: const Text('Unlock'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
