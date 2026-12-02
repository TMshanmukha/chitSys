import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../../auth/presentation/auth_provider.dart';
import '../../shared/quick_collect_sheet.dart';

/// FinLend Pro Rapid Collection Screen (`/interest/collect` — mirrors FinLendCollectPage.jsx).
class FinLendCollectScreen extends ConsumerStatefulWidget {
  final ValueChanged<String> onNavigate;

  const FinLendCollectScreen({super.key, required this.onNavigate});

  @override
  ConsumerState<FinLendCollectScreen> createState() => _FinLendCollectScreenState();
}

class _FinLendCollectScreenState extends ConsumerState<FinLendCollectScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _loans = [];
  List<Map<String, dynamic>> _todayReceipts = [];

  String _activeTab = 'COLLECT'; // COLLECT | RECEIPTS
  String _statusFilter = 'ALL'; // ALL | DUE_TODAY | OVERDUE
  String _searchQuery = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:collections', 'finlend:loans', 'collections', 'loans'],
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

  Future<void> _loadData({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final results = await Future.wait([
        DioClient.instance.get('/interest/agent/assigned-customers'),
        DioClient.instance.get('/interest/reports/collections'),
      ]);
      if (results[0].data is Map && results[0].data['success'] == true) {
        _loans = ((results[0].data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
      if (results[1].data is Map && results[1].data['success'] == true) {
        final d = (results[1].data['data'] as Map<String, dynamic>?) ?? {};
        final cols = ((d['collections'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final todayStr = AppDateUtils.getServerYMD();
        _todayReceipts = cols
            .where((c) => (c['collection_date']?.toString() ?? '').startsWith(todayStr))
            .toList();
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Sync Error',
          message: FriendlyError.getMessage(err, 'Unable to load FinLend collection list.'),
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
    final todayStr = AppDateUtils.getServerYMD();
    final todayTotal = _todayReceipts.fold<double>(
        0, (s, r) => s + _toNum(r['amount_collected'] ?? r['amount']));

    final q = _searchQuery.trim().toLowerCase();
    final filteredLoans = _loans.where((l) {
      final due = _toNum(l['current_due_amount']);
      final oldest = l['oldest_pending_date']?.toString() ?? '';
      final isOverdue = oldest.isNotEmpty && oldest.compareTo(todayStr) < 0 && due > 0;
      if (_statusFilter == 'DUE_TODAY' && due <= 0) return false;
      if (_statusFilter == 'OVERDUE' && !isOverdue) return false;
      if (q.isEmpty) return true;
      return '${l['customer_name']} ${l['customer_phone']} ${l['loan_account_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    final filteredReceipts = _todayReceipts.where((r) {
      if (q.isEmpty) return true;
      return '${r['customer_name']} ${r['receipt_number']} ${r['loan_account_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // Today Total Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppColors.emerald600, AppColors.teal600]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "TODAY'S COLLECTED TOTAL",
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppDateUtils.formatCurrency(todayTotal),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w900),
                      ),
                      Text(
                        '${_todayReceipts.length} official receipts issued today',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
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
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(LucideIcons.refreshCw, color: Colors.white, size: 18),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: Center(child: Text('Collect Money (${filteredLoans.length})')),
                  selected: _activeTab == 'COLLECT',
                  selectedColor: AppColors.indigo600,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _activeTab == 'COLLECT' ? Colors.white : context.textPrimary,
                  ),
                  onSelected: (_) => setState(() => _activeTab = 'COLLECT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Center(
                      child: Text("Today's Receipts (${filteredReceipts.length})")),
                  selected: _activeTab == 'RECEIPTS',
                  selectedColor: AppColors.emerald600,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _activeTab == 'RECEIPTS' ? Colors.white : context.textPrimary,
                  ),
                  onSelected: (_) => setState(() => _activeTab = 'RECEIPTS'),
                ),
              ),
            ],
          ),

          if (_activeTab == 'COLLECT') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                ('ALL', 'All'),
                ('DUE_TODAY', 'Due Today'),
                ('OVERDUE', 'Overdue'),
              ].map((o) => ChoiceChip(
                    label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                    selected: _statusFilter == o.$1,
                    onSelected: (_) => setState(() => _statusFilter = o.$1),
                  )).toList(),
            ),
          ],

          const SizedBox(height: 8),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search borrower name, phone, or account #...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_activeTab == 'COLLECT')
            ...(filteredLoans.isEmpty
                ? [
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: context.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: const Center(child: Text('No active loans match filter.')),
                    )
                  ]
                : filteredLoans.map((loan) {
                    final comp = int.tryParse('${loan['completed_installments'] ?? 0}') ?? 0;
                    final tot = int.tryParse('${loan['total_installments'] ?? 0}') ?? 0;
                    final dueAmt = _toNum(loan['current_due_amount'] ?? loan['installment_amount']);
                    final isPaidAhead = loan['paid_until_date'] != null &&
                        loan['paid_until_date'].toString().compareTo(todayStr) >= 0;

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
                                size: 38,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InkWell(
                                  onTap: () => widget.onNavigate(
                                      '/interest/customers/${loan['customer_id']}'),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${loan['customer_name'] ?? ''}',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: context.textPrimary),
                                      ),
                                      Text(
                                        '${loan['customer_phone'] ?? 'No phone'} · ${loan['loan_account_number'] ?? ''}',
                                        style: TextStyle(fontSize: 11, color: context.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if ((ref.watch(authProvider).user?.effectiveInterestRole ?? 'OWNER') != 'VIEWER')
                                ElevatedButton(
                                onPressed: () => QuickCollectSheet.show(
                                  context,
                                  preselectedLoan: loan,
                                  onSuccess: (rec) {
                                    ToastBanner.show(
                                      context,
                                      title: 'Collected',
                                      message:
                                          'Receipt ${rec['receipt_number'] ?? ''} recorded cleanly!',
                                      type: ToastType.success,
                                    );
                                    _loadData(isManual: true);
                                  },
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.emerald600,
                                  foregroundColor: Colors.white,
                                ),
                                child: Text('Collect ${AppDateUtils.formatCurrency(dueAmt)}',
                                    style: const TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (tot > 0)
                                Text('$comp/$tot Days',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: context.textSecondary)),
                              if (isPaidAhead)
                                Text(
                                  '✓ Paid Ahead (${AppDateUtils.formatDate(loan['paid_until_date'])})',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.emerald600),
                                ),
                              if ((loan['scheme_name']?.toString().isNotEmpty ?? false))
                                Text('${loan['scheme_name']}',
                                    style: TextStyle(fontSize: 11, color: context.textMuted)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }))
          else
            ...(filteredReceipts.isEmpty
                ? [
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: context.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: const Center(
                        child: Text(
                            'No receipts recorded today yet. Collect payments to generate receipts automatically.'),
                      ),
                    )
                  ]
                : filteredReceipts.map((r) {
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
                                  '${r['receipt_number'] ?? ''} · ${r['payment_method'] ?? 'CASH'}',
                                  style: TextStyle(fontSize: 11, color: context.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                AppDateUtils.formatCurrency(
                                    r['amount_collected'] ?? r['amount']),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                    color: AppColors.emerald600),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  final text = MessageTemplates.loanPaymentReceipt(
                                    customerName: r['customer_name']?.toString() ?? 'Valued Customer',
                                    amountPaid: r['amount_collected'] ?? r['amount'],
                                    remainingBalance: r['remaining_principal'] ?? r['principal_outstanding'] ?? 0,
                                    paymentMode: r['payment_method'] ?? 'CASH',
                                    paymentDate: r['collection_date'],
                                    receiptNo: r['receipt_number']?.toString(),
                                  );
                                  WhatsAppUtils.sendMessage(
                                      context, r['customer_phone']?.toString() ?? '', text);
                                },
                                style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero, minimumSize: Size.zero),
                                icon: const Icon(LucideIcons.messageCircle,
                                    size: 14, color: AppColors.emerald600),
                                label: const Text('WhatsApp',
                                    style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  })),
        ],
      ),
    );
  }
}
