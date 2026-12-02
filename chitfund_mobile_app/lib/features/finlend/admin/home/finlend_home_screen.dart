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
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../shared/new_loan_modal.dart';
import '../../shared/quick_collect_sheet.dart';

/// FinLend Pro Main Dashboard (`/interest/home` — mirrors FinLendHomePage.jsx).
class FinLendHomeScreen extends ConsumerStatefulWidget {
  final ValueChanged<String> onNavigate;

  const FinLendHomeScreen({super.key, required this.onNavigate});

  @override
  ConsumerState<FinLendHomeScreen> createState() => _FinLendHomeScreenState();
}

class _FinLendHomeScreenState extends ConsumerState<FinLendHomeScreen> {
  bool _loading = true;
  bool _refreshing = false;
  Map<String, dynamic> _metrics = {};
  List<Map<String, dynamic>> _assignedLoans = [];
  List<({String date, String day, double amount})> _past7Days = [];

  String _activeTab = 'PENDING'; // PENDING | PAID | OVERDUE
  String _searchQuery = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:collections', 'finlend:loans', 'finlend:customers', 'collections', 'loans'],
      (_) {
        if (mounted) _loadData(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  String get _greeting {
    final hour = AppDateUtils.getServerDateIST().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _loadData({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final results = await Future.wait([
        DioClient.instance.get('/interest/dashboard').then<dynamic>((v) => v).catchError((_) => null),
        DioClient.instance.get('/interest/agent/assigned-customers').then<dynamic>((v) => v).catchError((_) => null),
        DioClient.instance.get('/interest/reports/collections').then<dynamic>((v) => v).catchError((_) => null),
      ]);

      final dashRes = results[0];
      if (dashRes != null && dashRes.data is Map && dashRes.data['success'] == true) {
        _metrics = Map<String, dynamic>.from((dashRes.data['data'] as Map?) ?? {});
        await SecureStorageService.saveJsonCache('finlend_dashboard', _metrics);
      } else {
        final cached = await SecureStorageService.readJsonCache('finlend_dashboard');
        if (cached != null && cached['data'] is Map && _metrics.isEmpty) {
          _metrics = Map<String, dynamic>.from(cached['data'] as Map);
        }
      }

      final loansRes = results[1];
      if (loansRes != null && loansRes.data is Map && loansRes.data['success'] == true) {
        _assignedLoans = ((loansRes.data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        await SecureStorageService.saveJsonCache('finlend_assigned_loans', _assignedLoans);
      } else if (_assignedLoans.isEmpty) {
        final cached = await SecureStorageService.readJsonCache('finlend_assigned_loans');
        if (cached != null && cached['data'] is List) {
          _assignedLoans = (cached['data'] as List).whereType<Map<String, dynamic>>().toList();
        }
      }

      final colRes = results[2];
      final now = AppDateUtils.getServerDateIST();
      final daysMap = <String, ({String date, String day, double amount})>{};
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      for (int i = 6; i >= 0; i--) {
        final d = now.subtract(Duration(days: i));
        final key = AppDateUtils.ymd(d);
        daysMap[key] = (date: key, day: weekdays[d.weekday - 1], amount: 0.0);
      }

      if (colRes != null && colRes.data is Map && colRes.data['success'] == true) {
        final report = (colRes.data['data'] as Map<String, dynamic>?) ?? {};
        final cols = (report['collections'] as List<dynamic>?) ?? [];
        for (final raw in cols.whereType<Map<String, dynamic>>()) {
          final cDate = (raw['collection_date']?.toString() ?? '').split('T').first;
          if (daysMap.containsKey(cDate)) {
            final cur = daysMap[cDate]!;
            daysMap[cDate] = (
              date: cur.date,
              day: cur.day,
              amount: cur.amount + _toNum(raw['amount_collected']),
            );
          }
        }
      }
      _past7Days = daysMap.values.toList();
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Load Failed',
          message: FriendlyError.getMessage(err, 'Unable to load FinLend home stats.'),
          type: ToastType.error,
        );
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final userRole = user?.effectiveInterestRole ?? 'OWNER';
    final isViewer = userRole == 'VIEWER';
    final canManageUsers =
        userRole == 'OWNER' || (user?.interestProfile?.permissions.manageUsers ?? false);

    final todayColStats = (_metrics['today_collections'] as Map<String, dynamic>?) ?? {};
    final loanStats = (_metrics['loan_portfolio'] as Map<String, dynamic>?) ?? {};
    final collectedToday = _toNum(todayColStats['today_collected']);
    final todayStr = AppDateUtils.getServerYMD();

    double totalDueToday = 0;
    final pendingList = <Map<String, dynamic>>[];
    final paidList = <Map<String, dynamic>>[];
    final overdueList = <Map<String, dynamic>>[];

    for (final loan in _assignedLoans) {
      final dueAmt = _toNum(loan['current_due_amount']);
      totalDueToday += dueAmt;
      final oldest = loan['oldest_pending_date']?.toString() ?? '';
      final isOverdue = oldest.isNotEmpty && oldest.compareTo(todayStr) < 0 && dueAmt > 0;
      if (dueAmt <= 0) {
        paidList.add({...loan, 'statusTag': 'PAID'});
      } else if (isOverdue) {
        overdueList.add({...loan, 'statusTag': 'OVERDUE'});
        pendingList.add({...loan, 'statusTag': 'OVERDUE'});
      } else {
        pendingList.add({...loan, 'statusTag': 'PENDING'});
      }
    }

    final targetTotal = collectedToday + totalDueToday;
    final todayProgress =
        targetTotal > 0 ? ((collectedToday / targetTotal) * 100).round().clamp(0, 100) : 0;

    final listSource = _activeTab == 'PAID'
        ? paidList
        : _activeTab == 'OVERDUE'
            ? overdueList
            : pendingList;
    final q = _searchQuery.trim().toLowerCase();
    final displayedLoans = listSource.where((l) {
      if (q.isEmpty) return true;
      return '${l['customer_name']} ${l['customer_phone']} ${l['loan_account_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    final max7Day = _past7Days.fold<double>(1.0, (m, d) => d.amount > m ? d.amount : m);

    return RefreshIndicator(
      onRefresh: () => _loadData(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          if (isViewer)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.wellBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.cardBorder),
              ),
              child: const Row(
                children: [
                  Icon(LucideIcons.shieldCheck, size: 16, color: AppColors.indigo500),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Read-only Viewer Mode: Disbursements and collection edits are restricted.',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),

          // Greeting Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_greeting, ${user?.fullName ?? 'Owner'} 👋',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      '${AppDateUtils.formatDate(AppDateUtils.getServerDateIST())} · FinLend Daily Ledger',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _refreshing ? null : () => _loadData(isManual: true),
                icon: _refreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Quick Actions (hidden for VIEWER)
          if (!isViewer) ...[
            Row(
              children: [
                Expanded(
                  child: _quickActionCard(
                    label: 'New Loan',
                    sub: 'Disburse & assign agent',
                    color: AppColors.indigo600,
                    icon: LucideIcons.plus,
                    onTap: () => NewLoanModal.show(
                      context,
                      onCreated: (_) => _loadData(isManual: true),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _quickActionCard(
                    label: 'Collect Money',
                    sub: '1-tap receipt & WhatsApp',
                    color: AppColors.emerald600,
                    icon: LucideIcons.coins,
                    onTap: () => QuickCollectSheet.show(
                      context,
                      onSuccess: (_) => _loadData(isManual: true),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],

          // Banners for Day Closings & Staff Permissions
          if (canManageUsers)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => widget.onNavigate('/interest/day-closings'),
                    icon: const Icon(LucideIcons.banknote, size: 15, color: AppColors.amber600),
                    label: const Text('Day Closings Queue', style: TextStyle(fontSize: 11)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => widget.onNavigate('/interest/more/users'),
                    icon: const Icon(LucideIcons.userCheck, size: 15, color: AppColors.indigo500),
                    label: const Text('Staff & Permissions', style: TextStyle(fontSize: 11)),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // Today's Daily Operations Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("TODAY'S DAILY OPERATIONS",
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: context.textMuted)),
                      Text('$todayProgress% Collected',
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppColors.emerald600)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Collected Today',
                                style: TextStyle(fontSize: 11, color: context.textSecondary)),
                            Text(
                              AppDateUtils.formatCurrency(collectedToday),
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.emerald600),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('Remaining Due',
                                style: TextStyle(fontSize: 11, color: context.textSecondary)),
                            Text(
                              AppDateUtils.formatCurrency(totalDueToday),
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.amber600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: todayProgress / 100.0,
                      minHeight: 8,
                      color: AppColors.emerald600,
                      backgroundColor: context.wellBg,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            // 4 Global Balance KPIs
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.65,
              children: [
                _statCard('TOTAL DISBURSED',
                    AppDateUtils.formatCurrency(loanStats['total_principal_disbursed']), AppColors.indigo500),
                _statCard('PRINCIPAL LEFT',
                    AppDateUtils.formatCurrency(loanStats['total_principal_outstanding']), AppColors.amber600),
                _statCard('INTEREST EARNED',
                    AppDateUtils.formatCurrency(loanStats['total_interest_collected']), AppColors.emerald600),
                _statCard('ACTIVE LOANS', '${loanStats['active_loans'] ?? 0} Accounts',
                    AppColors.purple500),
              ],
            ),

            const SizedBox(height: 14),
            // Today's Due List
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text("Today's Due Schedule",
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: context.textPrimary)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _tabPill('PENDING', 'Pending (${pendingList.length})'),
                      const SizedBox(width: 6),
                      _tabPill('PAID', 'Paid (${paidList.length})'),
                      const SizedBox(width: 6),
                      _tabPill('OVERDUE', 'Overdue (${overdueList.length})'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search borrower name, phone, or loan #...',
                      prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (displayedLoans.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'No borrower accounts in this view.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: context.textMuted),
                      ),
                    )
                  else
                    ...displayedLoans.take(15).map((loan) {
                      final due = _toNum(loan['current_due_amount'] ?? loan['installment_amount']);
                      final tag = loan['statusTag']?.toString() ?? 'PENDING';
                      final tagColor = tag == 'PAID'
                          ? AppColors.emerald600
                          : tag == 'OVERDUE'
                              ? AppColors.rose600
                              : AppColors.amber600;
                      final comp = int.tryParse('${loan['completed_installments'] ?? 0}') ?? 0;
                      final tot = int.tryParse('${loan['total_installments'] ?? 0}') ?? 0;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.wellBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                InkWell(
                                  onTap: () => widget.onNavigate(
                                      '/interest/customers/${loan['customer_id']}'),
                                  child: CustomerAvatar(
                                    photoUrl: (loan['customer_photo'] ?? loan['photo_url'])?.toString(),
                                    name: loan['customer_name']?.toString(),
                                    gender: (loan['customer_gender'] ?? loan['gender'])?.toString(),
                                    size: 38,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => widget.onNavigate(
                                        '/interest/customers/${loan['customer_id']}'),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${loan['customer_name'] ?? ''}',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                                color: context.textPrimary)),
                                        Text(
                                          '${loan['customer_phone'] ?? 'No phone'} · ${loan['loan_account_number'] ?? ''}',
                                          style: TextStyle(fontSize: 11, color: context.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (tag != 'PAID' && !isViewer)
                                  ElevatedButton(
                                    onPressed: () => QuickCollectSheet.show(
                                      context,
                                      preselectedLoan: loan,
                                      onSuccess: (_) => _loadData(isManual: true),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.emerald600,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 6),
                                      minimumSize: Size.zero,
                                    ),
                                    child: Text(
                                      'Collect ${AppDateUtils.formatCurrency(due)}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: tagColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      tag == 'PAID'
                                          ? 'Paid'
                                          : 'Due ${AppDateUtils.formatCurrency(due)}',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: tagColor),
                                    ),
                                  ),
                              ],
                            ),
                            if (tot > 0) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Days: $comp / $tot (${((comp / tot) * 100).round()}%)',
                                    style: TextStyle(fontSize: 10, color: context.textSecondary),
                                  ),
                                  if (_toNum(loan['overdue_amount']) > 0)
                                    Text(
                                      'Overdue: ${AppDateUtils.formatCurrency(loan['overdue_amount'])}',
                                      style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.rose600),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: (comp / tot).clamp(0.0, 1.0),
                                  minHeight: 5,
                                  color: AppColors.indigo600,
                                  backgroundColor: context.cardBg,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),

            const SizedBox(height: 14),
            // 7-Day Collections Bar Chart
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Collected Last 7 Days',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: context.textPrimary)),
                      Text('Past 7 Days',
                          style: TextStyle(fontSize: 11, color: context.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 116,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(_past7Days.length, (i) {
                        final item = _past7Days[i];
                        final isToday = i == _past7Days.length - 1;
                        final hFrac =
                            max7Day > 0 ? (item.amount / max7Day).clamp(0.08, 1.0) : 0.08;
                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                item.amount > 0 ? '₹${item.amount.round()}' : '0',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: isToday ? AppColors.emerald600 : context.textMuted,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: 74,
                                width: 22,
                                alignment: Alignment.bottomCenter,
                                decoration: BoxDecoration(
                                  color: context.wellBg,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: FractionallySizedBox(
                                  heightFactor: hFrac,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: isToday
                                            ? [AppColors.emerald600, AppColors.teal400]
                                            : item.amount > 0
                                                ? [AppColors.indigo600, AppColors.indigo400]
                                                : [context.cardBorder, context.cardBorder],
                                      ),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.day,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                                  color: isToday ? AppColors.emerald600 : context.textMuted,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
            // Portfolio Summary Footer (theme-aware Light/Dark polarity)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: context.isDark
                    ? const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)])
                    : const LinearGradient(colors: [Color(0xFFEEF2FF), Color(0xFFE0E7FF)]),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: context.isDark
                      ? AppColors.indigo500.withOpacity(0.25)
                      : const Color(0xFFC7D2FE),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.landmark,
                    color: context.isDark ? AppColors.indigo300 : AppColors.indigo600,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FinLend Pro Lending Portfolio',
                          style: TextStyle(
                            color: context.isDark ? Colors.white : context.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Separate workspace active · All ledgers real-time synced',
                          style: TextStyle(
                            color: context.isDark
                                ? Colors.white.withOpacity(0.72)
                                : context.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quickActionCard({
    required String label,
    required String sub,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [color, color.withOpacity(0.85)]),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                  Text(sub,
                      style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 10),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: context.textMuted)),
          Text(
            val,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _tabPill(String key, String label) {
    final active = _activeTab == key;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = key),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? AppColors.indigo600 : context.wellBg,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : context.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
