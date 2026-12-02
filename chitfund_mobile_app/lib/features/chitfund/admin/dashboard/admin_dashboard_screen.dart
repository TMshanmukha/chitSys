import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../auth/presentation/auth_provider.dart';

/// 1:1 parity with frontend/src/pages/AdminDashboard.jsx
class AdminDashboardScreen extends ConsumerStatefulWidget {
  final void Function(String route) onNavigate;

  const AdminDashboardScreen({super.key, required this.onNavigate});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  bool _refreshing = false;
  bool _fromCache = false;
  String? _loadError;
  DateTime _lastUpdated = AppDateUtils.getServerDateIST();

  int _groupsPage = 1;
  int _groupsPageSize = 5;
  int _collPage = 1;
  int _collPageSize = 5;

  late final VoidCallback _unsubscribeSync;
  late final AnimationController _radarCtrl;

  @override
  void initState() {
    super.initState();
    _radarCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
    _fetchDashboard();
    _unsubscribeSync = SocketService.instance.subscribe(
      ['auctions', 'collections', 'groups', 'members', 'agents', 'day_closing', 'commissions'],
      (_) => _fetchDashboard(isManual: true),
    );
  }

  @override
  void dispose() {
    _unsubscribeSync();
    _radarCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchDashboard({bool isManual = false}) async {
    if (mounted) {
      setState(() {
        _loadError = null;
        if (isManual) {
          _refreshing = true;
        } else {
          _loading = true;
        }
      });
    }
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/overview');
      if (res.data is Map && res.data['success'] == true && res.data['data'] is Map) {
        final mapped = Map<String, dynamic>.from(res.data['data']);
        await SecureStorageService.saveJsonCache('chit_admin_overview', mapped);
        if (mounted) {
          setState(() {
            _data = mapped;
            _fromCache = false;
            _loadError = null;
            _lastUpdated = AppDateUtils.getServerDateIST();
          });
        }
      }
    } catch (err) {
      final cached = await SecureStorageService.readJsonCache('chit_admin_overview');
      if (mounted) {
        if (cached != null && cached['data'] is Map) {
          setState(() {
            _data = Map<String, dynamic>.from(cached['data'] as Map);
            _fromCache = true;
            _loadError = FriendlyError.getMessage(err, 'Showing saved overview data.');
          });
        } else {
          setState(() {
            _loadError = FriendlyError.getMessage(err, 'Unable to load dashboard.');
          });
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  double _num(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;
  int _int(dynamic v) => int.tryParse(v?.toString() ?? '0') ?? 0;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    final totalGroups = _int(_data['totalGroups']);
    final dailyChitGroups = _int(_data['dailyChitGroups'] ?? _data['dailyRoutes']);
    final auctionChitGroups = _int(_data['monthlyChitGroups'] ?? _data['auctionChitGroups'] ?? _data['monthlyRoutes']);
    final totalMembers = _int(_data['totalMembers']);
    final totalAgents = _int(_data['totalAgents']);
    final todayCash = _num(_data['todayCash']);
    final todayOnline = _num(_data['todayOnline']);
    final todayAdvanceTotal = _num(_data['todayAdvanceTotal']);
    final todayTotal = _num(_data['todayTotal']);
    final pendingTotal = _num(_data['totalPendingAdvances']);

    final todayAuctions = _int(_data['todayAuctionsCount']);
    final dailyAuctions = _int(_data['dailyAuctionsCount']);
    final monthlyAuctions = _int(_data['monthlyAuctionsCount'] ?? _data['totalAuctionsCount']);

    final groupsList = (_data['groupsList'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final recentCollections = (_data['recentCollections'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];

    final pagedGroups = groupsList.skip((_groupsPage - 1) * _groupsPageSize).take(_groupsPageSize).toList();
    final pagedColls = recentCollections.skip((_collPage - 1) * _collPageSize).take(_collPageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _fetchDashboard(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          if (_loadError != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: (_fromCache ? AppColors.amber500 : AppColors.rose500).withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (_fromCache ? AppColors.amber500 : AppColors.rose500).withOpacity(0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _fromCache ? LucideIcons.database : LucideIcons.wifiOff,
                    size: 14,
                    color: _fromCache ? AppColors.amber600 : AppColors.rose500,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _loadError!,
                      style: TextStyle(fontSize: 11.5, color: context.textBody, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _fetchDashboard(isManual: true),
                    child: const Text('Retry', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
          // Welcome Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    const Text(
                      'CHITFUND PRO MANAGEMENT SYSTEM',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.blue500,
                      ),
                    ),
                    Text('·', style: TextStyle(color: context.textMuted)),
                    const Icon(LucideIcons.clock, size: 12, color: AppColors.emerald500),
                    Text(
                      'Synced: ${AppDateUtils.formatTime(_lastUpdated)}',
                      style: TextStyle(fontSize: 10.5, color: context.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Welcome, ${user?.fullName ?? 'Administrator'}',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _QuickActionBtn(
                      icon: LucideIcons.refreshCw,
                      label: _refreshing ? 'Syncing...' : 'Refresh',
                      onTap: () => _fetchDashboard(isManual: true),
                    ),
                    _QuickActionBtn(
                      icon: LucideIcons.compass,
                      label: 'Live Tracking',
                      iconColor: AppColors.emerald500,
                      onTap: () => widget.onNavigate('/admin/tracking'),
                    ),
                    _QuickActionBtn(
                      icon: LucideIcons.gavel,
                      label: 'Auctions',
                      iconColor: AppColors.purple500,
                      onTap: () => widget.onNavigate('/admin/auctions'),
                    ),
                    _QuickActionBtn(
                      icon: LucideIcons.circlePlus,
                      label: 'New Scheme',
                      isPrimary: true,
                      onTap: () => widget.onNavigate('/admin/chit-groups'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ROW 1: Active Chits | Collected | Pending Recoveries
          _KpiCard(
            label: 'ACTIVE SCHEMES',
            value: _loading ? '...' : '${_data['totalGroups'] ?? 0} Chits',
            icon: LucideIcons.layers,
            color: AppColors.blue600,
          ),
          const SizedBox(height: 10),
          _KpiCard(
            label: 'COLLECTED',
            value: _loading ? '...' : AppDateUtils.formatCurrency(todayTotal),
            valueColor: AppColors.emerald500,
            icon: LucideIcons.wallet,
            color: AppColors.emerald600,
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (todayAdvanceTotal > 0) ...[
                  Text(
                    '⚡ Incl. ${AppDateUtils.formatCurrency(todayAdvanceTotal)} Advance',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.teal400),
                  ),
                  const SizedBox(height: 4),
                ],
                const Divider(height: 10),
                Row(
                  children: [
                    Text(
                      'Cash: ${AppDateUtils.formatCurrency(todayCash)}',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.emerald500),
                    ),
                    const SizedBox(width: 8),
                    Text('|', style: TextStyle(color: context.textMuted)),
                    const SizedBox(width: 8),
                    Text(
                      'UPI: ${AppDateUtils.formatCurrency(todayOnline)}',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.blue500),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _KpiCard(
            label: 'PENDING',
            value: _loading ? '...' : AppDateUtils.formatCurrency(pendingTotal),
            valueColor: AppColors.amber500,
            icon: LucideIcons.circleAlert,
            color: AppColors.amber600,
          ),
          const SizedBox(height: 12),

          // ROW 2: Total Scheme | Daily Chit | Monthly Chit
          Row(
            children: [
              Expanded(
                child: _CompactKpiTile(
                  label: 'TOTAL SCHEME',
                  value: _loading ? '...' : '$totalGroups',
                  icon: LucideIcons.layers,
                  color: AppColors.indigo500,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactKpiTile(
                  label: 'DAILY CHIT',
                  value: _loading ? '...' : '$dailyChitGroups',
                  icon: LucideIcons.calendar,
                  color: AppColors.sky500,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactKpiTile(
                  label: 'MONTHLY CHIT',
                  value: _loading ? '...' : '$auctionChitGroups',
                  icon: LucideIcons.gavel,
                  color: AppColors.purple500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ROW 3: Route Agents | Registered Members
          Row(
            children: [
              Expanded(
                child: _LinkKpiCard(
                  label: 'ROUTE AGENTS',
                  value: _loading ? '...' : '$totalAgents',
                  actionText: 'View Agents',
                  icon: LucideIcons.userCheck,
                  color: AppColors.teal600,
                  onTap: () => widget.onNavigate('/admin/agents'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LinkKpiCard(
                  label: 'REGISTERED MEMBERS',
                  value: _loading ? '...' : '$totalMembers',
                  actionText: 'View Members',
                  icon: LucideIcons.users,
                  color: AppColors.emerald600,
                  onTap: () => widget.onNavigate('/admin/members'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ROW 4: Today Auction | Daily Auction | Monthly Auction
          Row(
            children: [
              Expanded(
                child: _CompactKpiTile(
                  label: 'TODAY AUCTION',
                  value: _loading ? '...' : '$todayAuctions',
                  icon: LucideIcons.gavel,
                  color: AppColors.rose500,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactKpiTile(
                  label: 'DAILY AUCTION',
                  value: _loading ? '...' : '$dailyAuctions',
                  icon: LucideIcons.refreshCw,
                  color: AppColors.cyan600,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactKpiTile(
                  label: 'MONTHLY AUCTION',
                  value: _loading ? '...' : '$monthlyAuctions',
                  icon: LucideIcons.award,
                  color: AppColors.violet600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ROW 5 Left: 2D Route Map Preview Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.emerald500.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(LucideIcons.compass, size: 17, color: AppColors.emerald500),
                        ),
                        const SizedBox(width: 10),
                        Text('Route Map', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.emerald500.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.emerald500.withOpacity(0.35)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.circleDot, size: 10, color: AppColors.emerald500),
                          SizedBox(width: 4),
                          Text('Live 2D Diagram', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.emerald500)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  height: 130,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.isDark ? const Color(0xFF090E1A) : AppColors.lightWell,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: context.isDark ? AppColors.darkInputBorder : context.cardBorder,
                    ),
                  ),
                  child: AnimatedBuilder(
                    animation: _radarCtrl,
                    builder: (_, __) => CustomPaint(
                      painter: _MiniRouteMapPainter(
                        radarPhase: _radarCtrl.value,
                        isDark: context.isDark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => widget.onNavigate('/admin/tracking'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Text('Open 2D Visual Map', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  label: const Icon(LucideIcons.arrowRight, size: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ROW 5 Right: Quick Portals
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.blue500.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(LucideIcons.search, size: 17, color: AppColors.blue500),
                        ),
                        const SizedBox(width: 10),
                        Text('Quick Links', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      ],
                    ),
                    const Text('Quick Portals', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.blue500)),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.1,
                  children: [
                    _PortalChip('Chit Schemes', LucideIcons.layers, AppColors.blue500, () => widget.onNavigate('/admin/chit-groups')),
                    _PortalChip('Agents', LucideIcons.userCheck, AppColors.teal600, () => widget.onNavigate('/admin/agents')),
                    _PortalChip('Member Passbooks', LucideIcons.users, AppColors.emerald500, () => widget.onNavigate('/admin/members')),
                    _PortalChip('Field Collections', LucideIcons.receipt, AppColors.purple500, () => widget.onNavigate('/admin/collections')),
                    _PortalChip('Auctions', LucideIcons.gavel, AppColors.amber500, () => widget.onNavigate('/admin/auctions')),
                    _PortalChip('View Full Reports', LucideIcons.fileChartColumn, AppColors.indigo500, () => widget.onNavigate('/admin/reports')),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Active Chit Schemes Paginated Section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Active Chit Schemes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 10),
                if (pagedGroups.isEmpty)
                  Text(
                    'No active chit groups created yet. Click "New Scheme" to start your first scheme.',
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  )
                else
                  ...pagedGroups.map((g) {
                    final chitType = (g['chit_type'] ?? 'AUCTION_CHIT').toString().toUpperCase();
                    final freq = (g['collection_frequency'] ?? g['frequency'] ?? 'DAILY').toString().toUpperCase();
                    final typeLabel = chitType == 'DOUBLE_CHIT'
                        ? 'Double Chit'
                        : (freq == 'DAILY' ? 'Daily Chit' : 'Auction Chit');
                    final badgeColor = chitType == 'DOUBLE_CHIT'
                        ? AppColors.emerald500
                        : (freq == 'DAILY' ? AppColors.blue500 : AppColors.purple500);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.wellBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${g['group_name'] ?? 'Scheme'} (${g['group_code'] ?? ''})',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${g['location'] ?? g['route_name'] ?? 'All Field Agents'} · ${g['enrolled_count'] ?? g['members_count'] ?? 0} Members',
                                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: badgeColor.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(typeLabel, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: badgeColor)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppDateUtils.formatCurrency(g['installment_amount'] ?? 0),
                                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: context.textPrimary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                if (groupsList.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  PaginationBar(
                    currentPage: _groupsPage,
                    totalItems: groupsList.length,
                    pageSize: _groupsPageSize,
                    pageSizeOptions: const [5, 10, 20],
                    onPageChange: (p) => setState(() => _groupsPage = p),
                    onPageSizeChange: (sz) => setState(() {
                      _groupsPageSize = sz;
                      _groupsPage = 1;
                    }),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Recent Collections Paginated Section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recent Collections', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 10),
                if (pagedColls.isEmpty)
                  Text(
                    'No collection records yet today. Go to "Collections" to record payments.',
                    style: TextStyle(fontSize: 12, color: context.textSecondary),
                  )
                else
                  ...pagedColls.map((c) {
                    final isCash = (c['payment_method'] ?? '').toString().toUpperCase() == 'CASH';
                    final colColor = isCash ? AppColors.emerald500 : AppColors.blue500;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.wellBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c['member_name']?.toString() ?? 'Subscriber',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                                Text(
                                  '${c['receipt_number'] ?? ''} · ${c['group_name'] ?? ''} · ${c['collector_name'] ?? c['agent_name'] ?? 'Admin'}',
                                  style: TextStyle(fontSize: 10.5, color: context.textSecondary),
                                ),
                                Text(
                                  '${AppDateUtils.formatDate(c['collection_date'] ?? c['created_at'])} · ${AppDateUtils.formatTime(c['created_at'])}',
                                  style: TextStyle(fontSize: 10, color: context.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(AppDateUtils.formatCurrency(c['amount'] ?? 0),
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.emerald500)),
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colColor.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  (c['payment_method'] ?? 'CASH').toString(),
                                  style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: colColor),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                if (recentCollections.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  PaginationBar(
                    currentPage: _collPage,
                    totalItems: recentCollections.length,
                    pageSize: _collPageSize,
                    pageSizeOptions: const [5, 10, 20],
                    onPageChange: (p) => setState(() => _collPage = p),
                    onPageSizeChange: (sz) => setState(() {
                      _collPageSize = sz;
                      _collPage = 1;
                    }),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? iconColor;
  final bool isPrimary;
  final VoidCallback onTap;

  const _QuickActionBtn({
    required this.icon,
    required this.label,
    this.iconColor,
    this.isPrimary = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: isPrimary ? AppColors.blue600 : context.wellBg,
          borderRadius: BorderRadius.circular(11),
          border: isPrimary ? null : Border.all(color: context.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isPrimary ? Colors.white : (iconColor ?? context.textBody)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isPrimary ? Colors.white : context.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final IconData icon;
  final Color color;
  final Widget? footer;

  const _KpiCard({
    required this.label,
    required this.value,
    this.valueColor,
    required this.icon,
    required this.color,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: context.textSecondary),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: valueColor ?? context.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 6),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _CompactKpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _CompactKpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: context.textSecondary),
                ),
              ),
              Icon(icon, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color),
          ),
        ],
      ),
    );
  }
}

class _LinkKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String actionText;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _LinkKpiCard({
    required this.label,
    required this.value,
    required this.actionText,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: context.textSecondary),
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, size: 15, color: color),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: context.textPrimary)),
                Row(
                  children: [
                    Text(actionText, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
                    Icon(LucideIcons.arrowRight, size: 12, color: color),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PortalChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _PortalChip(this.label, this.icon, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: context.wellBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.cardBorder),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textBody),
              ),
            ),
            Icon(LucideIcons.arrowRight, size: 13, color: context.textMuted),
          ],
        ),
      ),
    );
  }
}

class _MiniRouteMapPainter extends CustomPainter {
  final double radarPhase;
  final bool isDark;

  _MiniRouteMapPainter({required this.radarPhase, this.isDark = true});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 500.0;
    final sy = size.height / 120.0;

    // Dot grid
    final dotPaint = Paint()
      ..color = (isDark ? AppColors.blue500 : const Color(0xFF64748B)).withOpacity(0.18);
    for (double x = 8; x < size.width; x += 16) {
      for (double y = 8; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }

    canvas.save();
    canvas.scale(sx, sy);

    final fullPath = Path()
      ..moveTo(50, 60)
      ..quadraticBezierTo(150, 20, 250, 60)
      ..quadraticBezierTo(350, 100, 450, 60);
    canvas.drawPath(
      fullPath,
      Paint()
        ..color = isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );

    final completedPath = Path()
      ..moveTo(50, 60)
      ..quadraticBezierTo(150, 20, 250, 60);
    canvas.drawPath(
      completedPath,
      Paint()
        ..color = AppColors.emerald500
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );

    canvas.drawCircle(const Offset(50, 60), 9, Paint()..color = AppColors.emerald500);
    canvas.drawCircle(const Offset(150, 40), 9, Paint()..color = AppColors.emerald500);
    final pendingDot = isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8);
    canvas.drawCircle(const Offset(350, 80), 7, Paint()..color = pendingDot);
    canvas.drawCircle(const Offset(450, 60), 7, Paint()..color = pendingDot);

    // Animated Radar Ping on Agent Pin (250, 60)
    final pingR = 9.0 + (radarPhase * 12.0);
    canvas.drawCircle(
      const Offset(250, 60),
      pingR,
      Paint()..color = AppColors.blue500.withOpacity((1.0 - radarPhase) * 0.45),
    );
    canvas.drawCircle(const Offset(250, 60), 9, Paint()..color = AppColors.blue500);

    // Stop labels matching AdminDashboard.jsx diagram
    void drawLabel(String text, Offset pos, Color color) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy));
    }

    final activeLbl = isDark ? const Color(0xFF94A3B8) : const Color(0xFF334155);
    final pendingLbl = isDark ? const Color(0xFF64748B) : const Color(0xFF475569);
    drawLabel('Stop 1', const Offset(50, 76), activeLbl);
    drawLabel('Stop 2', const Offset(150, 14), activeLbl);
    drawLabel('Agent Pin', const Offset(250, 76), isDark ? const Color(0xFF60A5FA) : AppColors.blue600);
    drawLabel('Stop 4', const Offset(350, 94), pendingLbl);
    drawLabel('Stop 5', const Offset(450, 76), pendingLbl);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniRouteMapPainter oldDelegate) =>
      oldDelegate.radarPhase != radarPhase || oldDelegate.isDark != isDark;
}
