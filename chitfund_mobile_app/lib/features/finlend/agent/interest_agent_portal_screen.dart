import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/animated_finlend_background.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/finlend_logo.dart';
import '../../../../shared/widgets/notification_bell.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../auth/presentation/theme_provider.dart';
import '../../chitfund/admin/notifications/notifications_screen.dart';
import '../shared/change_password_modal.dart';
import '../admin/day_closing/finlend_agent_day_closing_screen.dart';

/// Standalone FinLend Pro Field Agent Portal (`/interest/agent/*` — mirrors InterestAgentPortalPage.jsx).
/// Also cleanly wires FinLend Agent Day Closing and Notification Center inside the portal.
class InterestAgentPortalScreen extends ConsumerStatefulWidget {
  final String initialRoute;
  final ValueChanged<String> onNavigate;

  const InterestAgentPortalScreen({
    super.key,
    this.initialRoute = '/interest/agent/collections',
    required this.onNavigate,
  });

  @override
  ConsumerState<InterestAgentPortalScreen> createState() =>
      _InterestAgentPortalScreenState();
}

class _InterestAgentPortalScreenState
    extends ConsumerState<InterestAgentPortalScreen> {
  // Tabs: 'today' | 'collected' | 'handover' | 'day-closing' | 'notifications'
  late String _tab;
  bool _loading = true;
  bool _refreshing = false;
  bool _pwdForcedShown = false;

  List<Map<String, dynamic>> _assignedLoans = [];
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _receipts = [];

  String _filter = 'ALL'; // ALL | PENDING | OVERDUE | PAID
  String _search = '';
  VoidCallback? _unsubSocket;

  String _tabFromRoute(String route) {
    final path = Uri.parse(route).path;
    if (path.endsWith('/day-closing')) return 'day-closing';
    if (path.endsWith('/notifications')) return 'notifications';
    if (path.endsWith('/handover')) return 'handover';
    if (path.endsWith('/receipts') || path.endsWith('/collected')) return 'collected';
    return 'today';
  }

  @override
  void initState() {
    super.initState();
    _tab = _tabFromRoute(widget.initialRoute);
    _loadData();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:collections', 'finlend:loans', 'collections', 'loans'],
      (_) {
        if (mounted) _loadData(quiet: true);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final mustChange =
          ref.read(authProvider).user?.interestProfile?.mustChangePassword == true;
      if (mustChange && !_pwdForcedShown && mounted) {
        _pwdForcedShown = true;
        FinLendChangePasswordModal.show(context, forced: true);
      }
    });
  }

  @override
  void didUpdateWidget(covariant InterestAgentPortalScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRoute != widget.initialRoute) {
      setState(() => _tab = _tabFromRoute(widget.initialRoute));
    }
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _loadData({bool quiet = false}) async {
    if (quiet) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final results = await Future.wait([
        DioClient.instance.get('/interest/agent/assigned-customers'),
        DioClient.instance
            .get('/interest/agent/summary')
            .then<dynamic>((v) => v)
            .catchError((_) => null),
      ]);

      if (results[0].data is Map && results[0].data['success'] == true) {
        _assignedLoans = ((results[0].data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
      if (results[1] != null &&
          results[1].data is Map &&
          results[1].data['success'] == true) {
        final d = results[1].data['data'] as Map<String, dynamic>? ?? {};
        _summary = d;
        if (d['receipts'] is List) {
          _receipts = (d['receipts'] as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .toList();
        }
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Sync Error',
          message: FriendlyError.getMessage(err, 'Unable to load assigned customers.'),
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

  Future<void> _openThreeTapCollectSheet(Map<String, dynamic> loan) async {
    final defaultAmt = _toNum(loan['current_due_amount'] ?? loan['installment_amount']);
    final amtCtrl = TextEditingController(
      text: defaultAmt > 0 ? defaultAmt.toStringAsFixed(defaultAmt % 1 == 0 ? 0 : 2) : '',
    );
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String method = 'CASH';
    bool submitting = false;
    String err = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottomInset),
            decoration: BoxDecoration(
              color: ctx.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: ctx.cardBorder),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.coins, size: 18, color: AppColors.emerald600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('${loan['customer_name']}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: ctx.textPrimary)),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  Text(
                    '#${loan['loan_account_number']} · Due: ${AppDateUtils.formatCurrency(defaultAmt)}',
                    style: TextStyle(fontSize: 11, color: ctx.textSecondary),
                  ),
                  if (err.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(err, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(labelText: 'Collection Amount (₹) *'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ('CASH', 'Cash'),
                      ('UPI', 'UPI / QR'),
                      ('BANK', 'Bank'),
                    ].map((m) {
                      final active = method == m.$1;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: ChoiceChip(
                            label: Center(child: Text(m.$2, style: const TextStyle(fontSize: 11))),
                            selected: active,
                            selectedColor: AppColors.emerald600,
                            labelStyle: TextStyle(
                                color: active ? Colors.white : ctx.textPrimary,
                                fontWeight: FontWeight.w700),
                            onSelected: (_) => setModalState(() => method = m.$1),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (method != 'CASH') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: refCtrl,
                      decoration: const InputDecoration(labelText: 'UTR Reference'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Remarks (Optional)'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            final val = double.tryParse(amtCtrl.text.trim());
                            if (val == null || val <= 0) {
                              setModalState(
                                  () => err = 'Please enter a valid collection amount.');
                              return;
                            }
                            setModalState(() {
                              submitting = true;
                              err = '';
                            });
                            try {
                              final res = await DioClient.instance.post(
                                '/interest/collections',
                                data: {
                                  'loan_id': loan['id'],
                                  'customer_id': loan['customer_id'],
                                  'collection_date': AppDateUtils.getServerYMD(),
                                  'amount': val,
                                  'payment_method': method,
                                  if (refCtrl.text.trim().isNotEmpty)
                                    'reference_number': refCtrl.text.trim(),
                                  if (notesCtrl.text.trim().isNotEmpty)
                                    'notes': notesCtrl.text.trim(),
                                },
                              );
                              if (res.data is Map && res.data['success'] == true) {
                                final receipt = Map<String, dynamic>.from(
                                    (res.data['receipt'] as Map?) ?? {});
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _loadData(quiet: true);
                                if (mounted) _showSuccessReceiptModal(receipt);
                              } else {
                                setModalState(() {
                                  submitting = false;
                                  err = res.data?['message']?.toString() ??
                                      'Failed to record collection.';
                                });
                              }
                            } catch (e) {
                              setModalState(() {
                                submitting = false;
                                err = FriendlyError.getMessage(
                                    e, 'Network error recording collection.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(LucideIcons.circleCheck, size: 17),
                    label: Text(submitting ? 'Recording...' : 'Record Collection'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    refCtrl.dispose();
    notesCtrl.dispose();
  }

  void _showSuccessReceiptModal(Map<String, dynamic> receipt) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: ctx.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: Icon(LucideIcons.circleCheck, size: 52, color: AppColors.emerald600),
              ),
              const SizedBox(height: 10),
              Text('Collection Confirmed',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary)),
              Text(
                AppDateUtils.formatCurrency(receipt['amount_collected'] ?? receipt['amount']),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 26, color: AppColors.emerald600),
              ),
              const SizedBox(height: 6),
              Text(
                '${receipt['customer_name'] ?? ''} · Receipt #${receipt['receipt_number'] ?? ''}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: ctx.textSecondary),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () {
                  final text = MessageTemplates.loanPaymentReceipt(
                    customerName: receipt['customer_name']?.toString() ?? 'Valued Customer',
                    amountPaid: receipt['amount_collected'] ?? receipt['amount'],
                    remainingBalance: receipt['remaining_principal'] ?? 0,
                    paymentMode: receipt['payment_method'] ?? 'CASH',
                    paymentDate: receipt['collection_date'],
                    receiptNo: receipt['receipt_number']?.toString(),
                  );
                  WhatsAppUtils.sendMessage(
                      ctx, receipt['customer_phone']?.toString() ?? '', text);
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                icon: const Icon(LucideIcons.messageCircle, size: 16),
                label: const Text('Send WhatsApp Receipt'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done & Next Customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _handoverText() {
    final user = ref.read(authProvider).user;
    return MessageTemplates.staffShiftHandoverSummary(
      agentName: user?.fullName ?? user?.username ?? 'Agent',
      dateStr: AppDateUtils.formatDate(AppDateUtils.getServerDateIST()),
      totalCollected: _summary['today_total'],
      cashAmount: _summary['today_cash'],
      upiAmount: _summary['today_upi'],
      receiptsCount: int.tryParse('${_summary['today_count'] ?? 0}') ?? 0,
    );
  }

  void _openHandoverStatementModal() {
    final stmt = _handoverText();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.cardBg,
        title: const Text('Shift Handover Statement',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        content: Text(stmt, style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton.icon(
            onPressed: () => DeviceActions.copyToClipboard(ctx, stmt,
                toastText: 'Handover statement copied.'),
            icon: const Icon(LucideIcons.copy, size: 14),
            label: const Text('Copy Summary'),
          ),
          ElevatedButton.icon(
            onPressed: () => WhatsAppUtils.sendMessage(ctx, '', stmt, allowEmptyPhone: true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
            icon: const Icon(LucideIcons.messageCircle, size: 14),
            label: const Text('Share Handover on WhatsApp'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await ConfirmModal.show(
      context,
      title: 'Sign Out?',
      message: 'Confirm signing out of FinLend Agent Portal.',
      confirmLabel: 'Logout',
      variant: ConfirmVariant.danger,
    );
    if (ok == true && mounted) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isDark = ref.watch(themeProvider) == ThemeMode.dark;
    final canSwitchChit =
        (user?.assignedBusiness == 'ALL' || user?.isSuperAdmin == true);

    final todayTotal = _toNum(_summary['today_total']);
    final todayDueSum = _assignedLoans.fold<double>(
        0, (s, l) => s + _toNum(l['current_due_amount']));
    final dailyTarget = (user?.interestProfile?.dailyTarget ?? 0) > 0
        ? user!.interestProfile!.dailyTarget!
        : (todayDueSum + todayTotal);
    final progressPct =
        dailyTarget > 0 ? ((todayTotal / dailyTarget) * 100).round().clamp(0, 100) : 100;

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: Stack(
        children: [
          const Positioned.fill(child: AnimatedFinLendBackground()),
          Column(
            children: [
              // Transparent Top Header
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                  child: Row(
                    children: [
                      const FinLendLogo(size: 36, variant: FinLendLogoVariant.appIcon),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('FinLend',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: context.textPrimary)),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.indigo600.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text('Agent',
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.indigo500)),
                                ),
                              ],
                            ),
                            Text(user?.fullName ?? user?.username ?? 'Agent',
                                style: TextStyle(fontSize: 11, color: context.textMuted),
                                overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      NotificationBell(
                        onOpenCenter: () => setState(() => _tab = 'notifications'),
                      ),
                      if (canSwitchChit)
                        IconButton(
                          onPressed: () {
                            ref.read(authProvider.notifier).setBusiness('chitfund');
                            widget.onNavigate('/agent/tasks');
                          },
                          icon: const Icon(LucideIcons.layers,
                              size: 18, color: AppColors.emerald600),
                          tooltip: 'Switch to ChitFund Agent',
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
                        onPressed: _refreshing ? null : () => _loadData(quiet: true),
                        icon: Icon(LucideIcons.refreshCw,
                            size: 17, color: context.textSecondary),
                      ),
                      IconButton(
                        onPressed: _confirmLogout,
                        icon: const Icon(LucideIcons.logOut,
                            size: 17, color: AppColors.rose500),
                      ),
                    ],
                  ),
                ),
              ),

              Expanded(
                child: _tab == 'notifications'
                    ? NotificationsScreen(
                        isAgentContext: true,
                        isFinLendContext: true,
                        onNavigate: widget.onNavigate,
                      )
                    : _tab == 'day-closing'
                        ? FinLendAgentDayClosingScreen(
                            onBack: () => setState(() => _tab = 'handover'),
                          )
                        : RefreshIndicator(
                            onRefresh: () => _loadData(quiet: true),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                              children: [
                                // Global Progress Meter + Cash/UPI/Remaining Strip
                                Container(
                                  padding: const EdgeInsets.all(14),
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
                                          Text("TODAY'S ROUTE TARGET",
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: context.textMuted)),
                                          Text('$progressPct%',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w900,
                                                  color: AppColors.emerald600)),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: progressPct / 100.0,
                                          minHeight: 8,
                                          color: AppColors.emerald600,
                                          backgroundColor: context.wellBg,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          _stripMini('Cash', _summary['today_cash'],
                                              AppColors.emerald600),
                                          _stripMini('UPI', _summary['today_upi'],
                                              AppColors.indigo500),
                                          _stripMini('Remaining', todayDueSum,
                                              AppColors.amber600),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (_loading)
                                  const Padding(
                                    padding: EdgeInsets.all(36),
                                    child: Center(child: CircularProgressIndicator()),
                                  )
                                else if (_tab == 'collected')
                                  _buildReceiptsTab()
                                else if (_tab == 'handover')
                                  _buildHandoverTab()
                                else
                                  _buildRouteTab(),
                              ],
                            ),
                          ),
              ),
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
            height: 60,
            child: Row(
              children: [
                _bottomItem('today', "Today's Route", LucideIcons.compass),
                _bottomItem('collected', 'Receipts (${_receipts.length})', LucideIcons.receipt),
                _bottomItem('handover', 'Cash Handover', LucideIcons.banknote),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRouteTab() {
    final todayStr = AppDateUtils.getServerYMD();
    final q = _search.trim().toLowerCase();
    final filtered = _assignedLoans.where((loan) {
      final due = _toNum(loan['current_due_amount']);
      final oldest = loan['oldest_pending_date']?.toString() ?? '';
      final isOverdue = oldest.isNotEmpty && oldest.compareTo(todayStr) < 0 && due > 0;
      final isAdv = loan['paid_until_date'] != null &&
          loan['paid_until_date'].toString().compareTo(todayStr) >= 0 &&
          due <= 0;
      final isPaid = due <= 0 || isAdv;

      if (_filter == 'PENDING' && (isPaid || isOverdue)) return false;
      if (_filter == 'PAID' && !isPaid) return false;
      if (_filter == 'OVERDUE' && !isOverdue) return false;

      if (q.isEmpty) return true;
      return '${loan['customer_name']} ${loan['customer_phone']} ${loan['loan_account_number']} ${loan['area_name']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
            hintText: 'Search customer name, phone, account #, area...',
            prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ('ALL', 'All Tasks'),
              ('PENDING', 'Pending Dues'),
              ('OVERDUE', 'Overdue Dues'),
              ('PAID', 'Collected Today'),
            ].map((o) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                    selected: _filter == o.$1,
                    onSelected: (_) => setState(() => _filter = o.$1),
                  ),
                )).toList(),
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: const Center(child: Text('No borrower stops match this filter.')),
          )
        else
          ...filtered.map((loan) {
            final due = _toNum(loan['current_due_amount'] ?? loan['installment_amount']);
            final comp = int.tryParse('${loan['completed_installments'] ?? 0}') ?? 0;
            final tot = int.tryParse('${loan['total_installments'] ?? 0}') ?? 0;
            final isPaidToday = _toNum(loan['current_due_amount']) <= 0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CustomerAvatar(
                        photoUrl: (loan['customer_photo'] ?? loan['photo_url'])?.toString(),
                        name: loan['customer_name']?.toString(),
                        gender: (loan['customer_gender'] ?? loan['gender'])?.toString(),
                        size: 40,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${loan['customer_name'] ?? ''}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: context.textPrimary)),
                            Text(
                              '#${loan['loan_account_number'] ?? ''} · ${loan['customer_phone'] ?? 'No phone'}',
                              style: TextStyle(fontSize: 11, color: context.textMuted),
                            ),
                          ],
                        ),
                      ),
                      if ((loan['customer_phone']?.toString().isNotEmpty ?? false))
                        IconButton.filledTonal(
                          onPressed: () => WhatsAppUtils.dialPhone(
                              context, loan['customer_phone'].toString()),
                          icon: const Icon(LucideIcons.phone, size: 15),
                        ),
                    ],
                  ),
                  if (tot > 0) ...[
                    const SizedBox(height: 6),
                    Text('Days Meter: $comp / $tot',
                        style: TextStyle(fontSize: 11, color: context.textSecondary)),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (comp / tot).clamp(0.0, 1.0),
                        minHeight: 5,
                        color: AppColors.indigo500,
                        backgroundColor: context.wellBg,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _openThreeTapCollectSheet(loan),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isPaidToday ? AppColors.indigo600 : AppColors.emerald600,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(isPaidToday
                          ? '+ Advance'
                          : '₹ Collect ${AppDateUtils.formatCurrency(due)}'),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildReceiptsTab() {
    if (_receipts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.cardBorder),
        ),
        child: const Center(child: Text('No receipts issued today yet.')),
      );
    }
    return Column(
      children: _receipts.map((r) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['customer_name'] ?? ''}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: context.textPrimary)),
                    Text(
                      '#${r['receipt_number']} · ${r['payment_method'] ?? 'CASH'}',
                      style: TextStyle(fontSize: 11, color: context.textMuted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    AppDateUtils.formatCurrency(r['amount_collected'] ?? r['amount']),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: AppColors.emerald600),
                  ),
                  TextButton(
                    onPressed: () {
                      final text = MessageTemplates.loanPaymentReceipt(
                        customerName: r['customer_name']?.toString() ?? 'Valued Customer',
                        amountPaid: r['amount_collected'] ?? r['amount'],
                        remainingBalance: r['remaining_principal'] ?? 0,
                        paymentMode: r['payment_method'] ?? 'CASH',
                        paymentDate: r['collection_date'],
                        receiptNo: r['receipt_number']?.toString(),
                      );
                      WhatsAppUtils.sendMessage(
                          context, r['customer_phone']?.toString() ?? '', text);
                    },
                    child: const Text('WhatsApp', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildHandoverTab() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Shift Cash Handover',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 16, color: context.textPrimary)),
          const SizedBox(height: 12),
          _rowKV('Cash in Hand', AppDateUtils.formatCurrency(_summary['today_cash'])),
          _rowKV('UPI Collected', AppDateUtils.formatCurrency(_summary['today_upi'])),
          _rowKV('Total Receipts', '${_summary['today_count'] ?? 0}'),
          _rowKV('Gross Total', AppDateUtils.formatCurrency(_summary['today_total'])),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => setState(() => _tab = 'day-closing'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.indigo600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(LucideIcons.send, size: 16),
            label: const Text('Submit Day Work & Await Approval'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _openHandoverStatementModal,
            icon: const Icon(LucideIcons.messageCircle,
                size: 16, color: AppColors.emerald600),
            label: const Text('Share WhatsApp Statement'),
          ),
        ],
      ),
    );
  }

  Widget _rowKV(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(fontSize: 12, color: context.textMuted)),
          Text(v,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary)),
        ],
      ),
    );
  }

  Widget _stripMini(String label, dynamic val, Color c) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          Text(
            AppDateUtils.formatCurrency(val),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: c),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _bottomItem(String tabKey, String label, IconData icon) {
    final active = _tab == tabKey;
    final c = active ? AppColors.indigo600 : context.textMuted;
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _tab = tabKey);
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: c),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: c,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
