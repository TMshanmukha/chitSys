import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/export_csv_modal.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/show_more_text.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// ChitFund Pro Comprehensive Financial Reports & Passbook Statements (`/admin/reports`).
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  String _error = '';
  String _successMsg = '';

  Map<String, dynamic> _reportsData = {};
  String _selectedGroupId = 'ALL';
  String _periodFilter = 'ALL';
  String _activeTab = 'collections'; // collections | defaulters | auctions | members
  String _searchQuery = '';

  // Member sub-tab filters
  final String _schemeTypeFilter = 'ALL';
  String _frequencyFilter = 'ALL';
  String _prizedStatusFilter = 'ALL';
  String _memberSort = 'NAME_ASC';

  // Pagination
  int _page = 1;
  int _pageSize = 10;

  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadReports();
    _unsubSocket = SocketService.instance.subscribe(
      ['collections', 'auctions', 'groups'],
      (_) {
        if (mounted) _loadReports(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _loadReports({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    setState(() => _error = '');

    try {
      final params = <String, dynamic>{};
      if (_selectedGroupId != 'ALL') params['groupId'] = _selectedGroupId;
      if (_periodFilter != 'ALL') params['period'] = _periodFilter;

      final res = await DioClient.instance.get('/admin/reports', queryParameters: params);
      if (res.data is Map && res.data['success'] == true) {
        _reportsData = Map<String, dynamic>.from(res.data['data'] as Map? ?? {});
      }
    } catch (err) {
      _error = FriendlyError.getMessage(
        err,
        'Failed to load ChitBase reports. Please check your connection and click Refresh.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _collections {
    final q = _searchQuery.trim().toLowerCase();
    return ((_reportsData['collections'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((c) {
      if (q.isEmpty) return true;
      return '${c['receipt_number']} ${c['member_name']} ${c['member_phone']} ${c['group_name']} ${c['group_code']} ${c['agent_name']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _defaulters {
    final q = _searchQuery.trim().toLowerCase();
    return ((_reportsData['defaulters'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((d) {
      if (q.isEmpty) return true;
      return '${d['memberName']} ${d['memberPhone']} ${d['groupName']} ${d['groupCode']} ${d['memberCode']} ${d['ticketNumber']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _auctions {
    final q = _searchQuery.trim().toLowerCase();
    return ((_reportsData['auctions'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((a) {
      if (q.isEmpty) return true;
      return '${a['winner_name']} ${a['group_name']} ${a['group_code']} ${a['period_number']} ${a['winning_ticket_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _members {
    final q = _searchQuery.trim().toLowerCase();
    final list = ((_reportsData['memberSummaries'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .where((m) {
      if (_selectedGroupId != 'ALL' && '${m['group_id']}' != _selectedGroupId) return false;
      if (_schemeTypeFilter != 'ALL' && m['chit_type']?.toString() != _schemeTypeFilter) return false;
      if (_frequencyFilter != 'ALL' && m['frequency']?.toString() != _frequencyFilter) return false;
      if (_prizedStatusFilter == 'PRIZED' && '${m['is_prized']}' != '1') return false;
      if (_prizedStatusFilter == 'UNPRIZED' && '${m['is_prized']}' == '1') return false;
      if (q.isEmpty) return true;
      return '${m['member_name'] ?? m['full_name']} ${m['member_code']} ${m['member_phone'] ?? m['phone']} ${m['group_name']} ${m['group_code']} ${m['ticket_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    list.sort((a, b) {
      switch (_memberSort) {
        case 'PAID_DESC':
          return _toNum(b['total_paid_in_chit']).compareTo(_toNum(a['total_paid_in_chit']));
        case 'NET_DESC':
          return _toNum(b['net_position_in_chit']).compareTo(_toNum(a['net_position_in_chit']));
        case 'TICKET_ASC':
          return (int.tryParse('${a['ticket_number']}') ?? 0)
              .compareTo(int.tryParse('${b['ticket_number']}') ?? 0);
        default:
          return (a['member_name'] ?? a['full_name'] ?? '')
              .toString()
              .compareTo((b['member_name'] ?? b['full_name'] ?? '').toString());
      }
    });
    return list;
  }

  Future<void> _sendWhatsAppSummary() async {
    final summary = (_reportsData['summary'] as Map<String, dynamic>?) ?? {};
    final todayStr = AppDateUtils.formatDate(AppDateUtils.getServerDateIST());
    final text = MessageTemplates.staffDailyCollectionSummary(
      dateStr: todayStr,
      totalCollected: summary['totalCollected'],
      cashCollected: summary['cashCollected'],
      digitalCollected: summary['digitalCollected'],
      collectionRate: summary['collectionEfficiency'] ?? 100,
      overdueCount: int.tryParse('${summary['defaultersCount'] ?? 0}') ?? 0,
      overdueAmount: summary['totalDefaulterAmount'],
      foremanCommission: summary['totalForemanCommission'],
    );
    await WhatsAppUtils.sendMessage(context, '', text, allowEmptyPhone: true);
  }

  Future<void> _sendDefaulterReminder(Map<String, dynamic> d) async {
    final cycleText = d['cycleType'] == 'DAILY' ? 'Daily Installment' : 'Monthly Installment';
    final msg = MessageTemplates.chitPaymentDueReminder(
      customerName: d['memberName']?.toString(),
      schemeName: d['groupName']?.toString(),
      amount: d['dueAmount'],
      cycleLabel: cycleText,
    );
    await WhatsAppUtils.sendMessage(context, d['memberPhone']?.toString() ?? '', msg);
  }

  void _openExportModal() {
    final tabLabel = _activeTab == 'defaulters'
        ? 'Defaulters_Dues'
        : _activeTab == 'auctions'
            ? 'Auctions_History'
            : _activeTab == 'members'
                ? 'Member_Standings'
                : 'Collections_Report';
    final defaultName = 'ChitFund_${tabLabel}_${AppDateUtils.ymd(DateTime.now())}.csv';

    ExportCsvModal.show(
      context,
      defaultFileName: defaultName,
      title: 'Export Report CSV',
      description: 'Save the current filtered $_activeTab dataset to CSV.',
      onExport: (fileName) {
        if (_activeTab == 'defaulters') {
          DeviceActions.exportCsv(
            context: context,
            fileName: fileName,
            headers: const [
              'Member Code',
              'Member Name',
              'Contact Phone',
              'Chit Scheme',
              'Cycle Type',
              'Ticket #',
              'Due Amount (INR)',
              'Expected Amount',
              'Paid So Far',
              'Agent Remarks',
            ],
            rows: _defaulters
                .map((d) => [
                      d['memberCode'] ?? '',
                      d['memberName'] ?? '',
                      d['memberPhone'] ?? '',
                      '${d['groupName']} (${d['groupCode']})',
                      d['cycleType'] ?? '',
                      d['ticketNumber'] ?? '',
                      d['dueAmount'] ?? 0,
                      d['expectedAmount'] ?? 0,
                      d['paidAmount'] ?? 0,
                      d['agentNotes'] ?? '',
                    ])
                .toList(),
          );
        } else if (_activeTab == 'auctions') {
          DeviceActions.exportCsv(
            context: context,
            fileName: fileName,
            headers: const [
              'Cycle Month #',
              'Draw #',
              'Chit Scheme',
              'Winning Member',
              'Ticket #',
              'Pool Amount',
              'Bid Discount',
              'Foreman Commission (5%)',
              'Total Dividend',
              'Dividend / Member',
              'Net Prize Disbursed',
              'Payout Status',
              'Date',
            ],
            rows: _auctions
                .map((a) => [
                      a['period_number'] ?? '',
                      a['draw_number'] ?? '',
                      '${a['group_name']} (${a['group_code']})',
                      a['winner_name'] ?? '',
                      a['winning_ticket_number'] ?? '',
                      a['total_pool_amount'] ?? 0,
                      a['bid_discount'] ?? 0,
                      a['foreman_commission'] ?? 0,
                      a['total_dividend'] ?? 0,
                      a['dividend_per_member'] ?? 0,
                      a['net_payable_amount'] ?? 0,
                      a['payout_status'] ?? '',
                      AppDateUtils.formatDate(a['auction_date']),
                    ])
                .toList(),
          );
        } else if (_activeTab == 'members') {
          DeviceActions.exportCsv(
            context: context,
            fileName: fileName,
            headers: const [
              'Chit Scheme',
              'Scheme Code',
              'Frequency',
              'Chit Type',
              'Ticket #',
              'Member Code',
              'Subscriber Name',
              'Phone Number',
              'Bidding Status',
              'Total Paid in Chit (INR)',
              'Prize Won in Chit (INR)',
              'Dividends Credited in Chit (INR)',
              'Total Received in Chit (INR)',
              'Net Standing in Chit (INR)',
              'Receipts Count',
            ],
            rows: _members
                .map((m) => [
                      m['group_name'] ?? '',
                      m['group_code'] ?? '',
                      m['frequency'] ?? '',
                      m['chit_type'] ?? '',
                      m['ticket_number'] ?? '',
                      m['member_code'] ?? '',
                      m['member_name'] ?? m['full_name'] ?? '',
                      m['member_phone'] ?? m['phone'] ?? '',
                      '${m['is_prized']}' == '1'
                          ? 'Prized (Round #${m['prized_period'] ?? 1})'
                          : 'Eligible Unprized',
                      m['total_paid_in_chit'] ?? 0,
                      m['prize_won_in_chit'] ?? 0,
                      m['dividends_credited_in_chit'] ?? 0,
                      m['total_received_in_chit'] ?? 0,
                      m['net_position_in_chit'] ?? 0,
                      m['receipts_count'] ?? 0,
                    ])
                .toList(),
          );
        } else {
          DeviceActions.exportCsv(
            context: context,
            fileName: fileName,
            headers: const [
              'Receipt #',
              'Date',
              'Member',
              'Phone',
              'Scheme',
              'Amount (INR)',
              'Method',
              'Agent',
            ],
            rows: _collections
                .map((c) => [
                      c['receipt_number'] ?? '',
                      AppDateUtils.formatDate(c['collection_date']),
                      c['member_name'] ?? '',
                      c['member_phone'] ?? '',
                      c['group_name'] ?? '',
                      c['amount'] ?? 0,
                      c['payment_method'] ?? 'CASH',
                      c['agent_name'] ?? 'Admin',
                    ])
                .toList(),
          );
        }
      },
    );
  }

  Future<void> _printCurrentReport() async {
    final summary = (_reportsData['summary'] as Map<String, dynamic>?) ?? {};
    await DeviceActions.printKeyValueDocument(
      context: context,
      title: 'Financial Report (${_activeTab.toUpperCase()})',
      subtitle: 'Generated ${AppDateUtils.formatDateTime(DateTime.now())}',
      summaryRows: [
        MapEntry('Total Collected', AppDateUtils.formatCurrency(summary['totalCollected'])),
        MapEntry('Cash Handover', AppDateUtils.formatCurrency(summary['cashCollected'])),
        MapEntry('Digital / UPI', AppDateUtils.formatCurrency(summary['digitalCollected'])),
        MapEntry('Collection Rate', '${summary['collectionEfficiency'] ?? 100}%'),
        MapEntry('Pending Defaulters', AppDateUtils.formatCurrency(summary['totalDefaulterAmount'])),
        MapEntry('Foreman Commission', AppDateUtils.formatCurrency(summary['totalForemanCommission'])),
      ],
      tableHeaders: const ['Item', 'Detail', 'Amount'],
      tableRows: _activeTab == 'defaulters'
          ? _defaulters
              .take(50)
              .map((d) => [
                    '${d['memberName']}',
                    '${d['groupName']} (#${d['ticketNumber']})',
                    AppDateUtils.formatCurrency(d['dueAmount']),
                  ])
              .toList()
          : _activeTab == 'auctions'
              ? _auctions
                  .take(50)
                  .map((a) => [
                        '${a['winner_name']}',
                        '${a['group_name']} Draw #${a['draw_number']}',
                        AppDateUtils.formatCurrency(a['net_payable_amount']),
                      ])
                  .toList()
              : _collections
                  .take(50)
                  .map((c) => [
                        '${c['receipt_number']}',
                        '${c['member_name']} · ${c['group_name']}',
                        AppDateUtils.formatCurrency(c['amount']),
                      ])
                  .toList(),
    );
  }

  Future<void> _openAdminAdvanceModal(Map<String, dynamic> defaulter) async {
    final amtCtrl = TextEditingController(
      text: '${defaulter['dueAmount'] ?? defaulter['expectedAmount'] ?? 0}',
    );
    final notesCtrl = TextEditingController(
      text:
          '[ADMIN_FUNDED] Covered by Admin on behalf of ${defaulter['memberName']} (Ticket #${defaulter['ticketNumber']}) - Pending Recovery',
    );
    String method = 'CASH';
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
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
                  Text(
                    'Add Admin Covered Amount',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: ctx.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${defaulter['memberName']} · ${defaulter['groupName']} (Ticket #${defaulter['ticketNumber']})',
                    style: TextStyle(fontSize: 12, color: ctx.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(labelText: 'Covered Amount (₹) *'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: method,
                    decoration: const InputDecoration(labelText: 'Funding Mode'),
                    items: const [
                      DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                      DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                      DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                    ],
                    onChanged: (v) => setModalState(() => method = v ?? 'CASH'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Recovery Note'),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: submitting ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: submitting
                              ? null
                              : () async {
                                  final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                                  if (amt <= 0) return;
                                  setModalState(() => submitting = true);
                                  try {
                                    final res = await DioClient.instance.post(
                                      '/admin/pending-dues/add-amount',
                                      data: {
                                        'group_id': int.tryParse('${defaulter['groupId']}'),
                                        'member_id': int.tryParse('${defaulter['memberId']}'),
                                        'amount': amt,
                                        'payment_method': method,
                                        'notes': notesCtrl.text.trim(),
                                      },
                                    );
                                    if (res.data is Map && res.data['success'] == true) {
                                      final msg = res.data['message']?.toString() ??
                                          'Amount added successfully by Admin!';
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      if (mounted) {
                                        setState(() => _successMsg = msg);
                                        ToastBanner.show(context,
                                            title: 'Advance Covered',
                                            message: msg,
                                            type: ToastType.success);
                                        await _loadReports(isManual: true);
                                      }
                                    }
                                  } catch (err) {
                                    setModalState(() => submitting = false);
                                    if (mounted) {
                                      ToastBanner.show(
                                        context,
                                        title: 'Failed',
                                        message: FriendlyError.getMessage(
                                            err, 'Failed to record Admin covered amount.'),
                                        type: ToastType.error,
                                      );
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.blue600,
                            foregroundColor: Colors.white,
                          ),
                          child: submitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('Confirm Admin Cover'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _settleAdvance(dynamic advanceId, String memberName, dynamic amount) async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Confirm Advance Recovery?',
      message:
          'Confirm that $memberName has repaid ${AppDateUtils.formatCurrency(amount)}? This will settle the pending recovery.',
      confirmLabel: 'Mark Repaid',
      variant: ConfirmVariant.success,
    );
    if (confirmed != true || !mounted) return;

    try {
      final res = await DioClient.instance.post(
        '/admin/pending-dues/recover',
        data: {
          'advance_id': advanceId,
          'recovered_amount': amount,
          'notes': 'Repaid by subscriber',
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        final msg =
            'Successfully recorded repayment of ${AppDateUtils.formatCurrency(amount)} from $memberName.';
        setState(() => _successMsg = msg);
        if (mounted) {
          ToastBanner.show(context, title: 'Advance Settled', message: msg, type: ToastType.success);
        }
        await _loadReports(isManual: true);
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = FriendlyError.getMessage(err, 'Failed to mark advance as settled.'));
      }
    }
  }

  Future<void> _openMemberPassbook(
    dynamic memberId,
    String memberName, {
    dynamic groupId,
    String? groupName,
  }) async {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ReportMemberPassbookSheet(
        memberId: memberId,
        memberName: memberName,
        groupId: groupId,
        groupName: groupName,
      ),
    );
  }

  Future<void> _printAuctionVoucher(Map<String, dynamic> auc) async {
    await DeviceActions.printKeyValueDocument(
      context: context,
      title: 'Auction Dividend & Prize Voucher',
      subtitle: '${auc['group_name']} (${auc['group_code']}) · Round #${auc['period_number']}',
      summaryRows: [
        MapEntry('Auction Date', AppDateUtils.formatDate(auc['auction_date'])),
        MapEntry('Winner', '${auc['winner_name']} (Ticket #${auc['winning_ticket_number']})'),
        MapEntry('Draw #', '${auc['draw_number'] ?? 1}'),
        MapEntry('Total Pool Amount', AppDateUtils.formatCurrency(auc['total_pool_amount'])),
        MapEntry('Bid Discount', AppDateUtils.formatCurrency(auc['bid_discount'])),
        MapEntry('Foreman Commission (5%)', AppDateUtils.formatCurrency(auc['foreman_commission'])),
        MapEntry('Total Dividend', AppDateUtils.formatCurrency(auc['total_dividend'])),
        MapEntry('Dividend / Member', AppDateUtils.formatCurrency(auc['dividend_per_member'])),
        MapEntry('Net Payable Prize', AppDateUtils.formatCurrency(auc['net_payable_amount'])),
        MapEntry('Payout Status', '${auc['payout_status'] ?? 'PENDING'}'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_reportsData['summary'] as Map<String, dynamic>?) ?? {};
    final groups = (_reportsData['groups'] as List<dynamic>?) ?? [];

    final activeList = _activeTab == 'defaulters'
        ? _defaulters
        : _activeTab == 'auctions'
            ? _auctions
            : _activeTab == 'members'
                ? _members
                : _collections;

    final total = activeList.length;
    final start = ((_page - 1) * _pageSize).clamp(0, total);
    final end = (start + _pageSize).clamp(0, total);
    final pageItems = activeList.sublist(start, end);

    return RefreshIndicator(
      onRefresh: () => _loadReports(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Header & Action Bar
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
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.blue600, AppColors.indigo600],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(LucideIcons.fileChartColumn, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reports & Passbooks',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary),
                          ),
                          Text(
                            'Collections, defaulters, auctions & subscriber standings',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshing ? null : () => _loadReports(isManual: true),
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _sendWhatsAppSummary,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald600,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(LucideIcons.messageCircle, size: 14),
                      label: const Text('WhatsApp Summary', style: TextStyle(fontSize: 11)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openExportModal,
                      icon: const Icon(LucideIcons.download, size: 14),
                      label: const Text('Export CSV', style: TextStyle(fontSize: 11)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _printCurrentReport,
                      icon: const Icon(LucideIcons.printer, size: 14),
                      label: const Text('Print Report', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rose600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.rose600.withOpacity(0.35)),
              ),
              child: Text(_error, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
            ),
          ],
          if (_successMsg.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.emerald600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.emerald600.withOpacity(0.35)),
              ),
              child: Text(_successMsg,
                  style: const TextStyle(color: AppColors.emerald600, fontSize: 12)),
            ),
          ],

          const SizedBox(height: 12),
          // 5 Summary KPIs
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _kpiBox(
                'TOTAL COLLECTED',
                AppDateUtils.formatCurrency(summary['totalCollected']),
                'Cash: ${AppDateUtils.formatCurrency(summary['cashCollected'])} · UPI: ${AppDateUtils.formatCurrency(summary['digitalCollected'])}',
                AppColors.blue600,
              ),
              _kpiBox(
                'COLLECTION RATE',
                '${summary['collectionEfficiency'] ?? 100}%',
                '${summary['totalReceiptsCount'] ?? 0} Receipts Reconciled',
                AppColors.emerald600,
              ),
              _kpiBox(
                'PENDING DUES (ARREARS)',
                AppDateUtils.formatCurrency(summary['totalDefaulterAmount']),
                '${summary['defaultersCount'] ?? 0} Members Awaiting Payment',
                AppColors.rose600,
              ),
              _kpiBox(
                'FOREMAN COMMISSION',
                AppDateUtils.formatCurrency(summary['totalForemanCommission']),
                '5% Organizer Operating Cut',
                AppColors.purple600,
              ),
              _kpiBox(
                'DIVIDEND SAVINGS',
                AppDateUtils.formatCurrency(summary['totalDividendsDistributed']),
                'Distributed to Subscribers',
                AppColors.amber600,
              ),
            ],
          ),

          const SizedBox(height: 12),
          // Filter Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedGroupId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Chit Scheme',
                          isDense: true,
                          filled: true,
                          fillColor: context.wellBg,
                        ),
                        items: [
                          const DropdownMenuItem(value: 'ALL', child: Text('All Chit Schemes')),
                          ...groups.map((g) {
                            final m = g as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: '${m['id']}',
                              child: Text('${m['group_name'] ?? ''}', overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedGroupId = v ?? 'ALL';
                            _page = 1;
                          });
                          _loadReports();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _periodFilter,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Period',
                          isDense: true,
                          filled: true,
                          fillColor: context.wellBg,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'ALL', child: Text('All Time')),
                          DropdownMenuItem(value: 'TODAY', child: Text('Today')),
                          DropdownMenuItem(value: 'WEEK', child: Text('This Week')),
                          DropdownMenuItem(value: 'MONTH', child: Text('This Month')),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _periodFilter = v ?? 'ALL';
                            _page = 1;
                          });
                          _loadReports();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    _searchQuery = v;
                    _page = 1;
                  }),
                  decoration: InputDecoration(
                    hintText: 'Search receipt, member, scheme, phone, or winner...',
                    prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 4 Sub-Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('collections', 'Collections (${_collections.length})'),
                ('defaulters', 'Defaulters (${_defaulters.length})'),
                ('auctions', 'Auctions (${_auctions.length})'),
                ('members', 'Members (${_members.length})'),
              ].map((t) {
                final active = _activeTab == t.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      t.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: AppColors.blue600,
                    backgroundColor: context.wellBg,
                    onSelected: (_) => setState(() {
                      _activeTab = t.$1;
                      _page = 1;
                    }),
                  ),
                );
              }).toList(),
            ),
          ),

          if (_activeTab == 'members') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _frequencyFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Frequency', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Freq')),
                      DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                      DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                    ],
                    onChanged: (v) => setState(() {
                      _frequencyFilter = v ?? 'ALL';
                      _page = 1;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _prizedStatusFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Status', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Status')),
                      DropdownMenuItem(value: 'PRIZED', child: Text('Prized')),
                      DropdownMenuItem(value: 'UNPRIZED', child: Text('Unprized')),
                    ],
                    onChanged: (v) => setState(() {
                      _prizedStatusFilter = v ?? 'ALL';
                      _page = 1;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _memberSort,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sort', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'NAME_ASC', child: Text('Name A-Z')),
                      DropdownMenuItem(value: 'PAID_DESC', child: Text('Highest Paid')),
                      DropdownMenuItem(value: 'NET_DESC', child: Text('Net Standing')),
                      DropdownMenuItem(value: 'TICKET_ASC', child: Text('Ticket #')),
                    ],
                    onChanged: (v) => setState(() => _memberSort = v ?? 'NAME_ASC'),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (pageItems.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Center(
                child: Text(
                  _activeTab == 'defaulters'
                      ? 'All enrolled members have paid their due installments! 100% Reconciled.'
                      : 'No records match the current filters.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.textMuted),
                ),
              ),
            )
          else ...[
            if (_activeTab == 'collections')
              ...pageItems.map((c) => _collectionCard(c))
            else if (_activeTab == 'defaulters')
              ...pageItems.map((d) => _defaulterCard(d))
            else if (_activeTab == 'auctions')
              ...pageItems.map((a) => _auctionCard(a))
            else
              ...pageItems.map((m) => _memberSummaryCard(m)),
            const SizedBox(height: 8),
            PaginationBar(
              currentPage: _page,
              totalItems: total,
              pageSize: _pageSize,
              onPageChange: (p) => setState(() => _page = p),
              onPageSizeChange: (sz) => setState(() {
                _pageSize = sz;
                _page = 1;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _collectionCard(Map<String, dynamic> c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
            children: [
              Expanded(
                child: Text(
                  '${c['receipt_number'] ?? '-'} · ${c['member_name'] ?? ''}',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                ),
              ),
              Text(
                AppDateUtils.formatCurrency(c['amount']),
                style: const TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.emerald600),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${c['group_name'] ?? ''} · ${AppDateUtils.formatDate(c['collection_date'])}',
            style: TextStyle(fontSize: 11, color: context.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            'Mode: ${c['payment_method'] ?? 'CASH'} · Agent: ${c['agent_name'] ?? 'Admin'}',
            style: TextStyle(fontSize: 11, color: context.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _defaulterCard(Map<String, dynamic> d) {
    final isCovered = d['isAdminCovered'] == true;
    final statusColor = isCovered ? AppColors.amber600 : AppColors.rose600;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${d['memberName']} (Ticket #${d['ticketNumber']})',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                ),
              ),
              Text(
                AppDateUtils.formatCurrency(d['dueAmount']),
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${d['groupName']} (${d['groupCode']}) · ${d['memberPhone'] ?? 'No Phone'}',
            style: TextStyle(fontSize: 11, color: context.textSecondary),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isCovered ? 'Admin Covered · Owes Admin' : 'Unpaid Deficit',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: statusColor),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: context.wellBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  d['cycleType'] == 'DAILY' ? 'Daily (Today)' : 'Monthly (Month)',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: context.textSecondary),
                ),
              ),
            ],
          ),
          if ((d['agentNotes']?.toString().isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            ShowMoreText(text: 'Note: ${d['agentNotes']}', maxChars: 60),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (isCovered)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _settleAdvance(
                        d['advanceId'], d['memberName']?.toString() ?? 'Member', d['dueAmount']),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald600,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(LucideIcons.check, size: 14),
                    label: const Text('Mark Repaid', style: TextStyle(fontSize: 11)),
                  ),
                )
              else
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openAdminAdvanceModal(d),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(LucideIcons.circlePlus, size: 14),
                    label: const Text('Add Admin Cover', style: TextStyle(fontSize: 11)),
                  ),
                ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _sendDefaulterReminder(d),
                icon: const Icon(LucideIcons.messageCircle, size: 14, color: AppColors.emerald600),
                label: const Text('WhatsApp', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _auctionCard(Map<String, dynamic> a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
            children: [
              Expanded(
                child: Text(
                  '${a['group_name']} · Cycle #${a['period_number']} (Draw #${a['draw_number'] ?? 1})',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                ),
              ),
              Text(
                AppDateUtils.formatCurrency(a['net_payable_amount']),
                style: const TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.purple500),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Winner: ${a['winner_name'] ?? '-'} (#${a['winning_ticket_number'] ?? '-'}) · ${AppDateUtils.formatDate(a['auction_date'])}',
            style: TextStyle(fontSize: 11, color: context.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Bid: ${AppDateUtils.formatCurrency(a['bid_discount'])} · Dividend/Member: ${AppDateUtils.formatCurrency(a['dividend_per_member'])} · Status: ${a['payout_status'] ?? 'PENDING'}',
            style: TextStyle(fontSize: 11, color: context.textMuted),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _printAuctionVoucher(a),
              icon: const Icon(LucideIcons.printer, size: 13),
              label: const Text('Voucher', style: TextStyle(fontSize: 11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberSummaryCard(Map<String, dynamic> m) {
    final isPrized = '${m['is_prized']}' == '1';
    final name = '${m['member_name'] ?? m['full_name'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
            children: [
              Expanded(
                child: Text(
                  '$name (Ticket #${m['ticket_number'] ?? '-'})',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: (isPrized ? AppColors.purple600 : AppColors.blue600)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isPrized ? 'Prized' : 'Eligible Unprized',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isPrized ? AppColors.purple500 : AppColors.blue500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${m['group_name']} (${m['group_code']}) · ${m['member_phone'] ?? m['phone'] ?? ''}',
            style: TextStyle(fontSize: 11, color: context.textSecondary),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Paid: ${AppDateUtils.formatCurrency(m['total_paid_in_chit'])}',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.emerald600),
                ),
              ),
              Expanded(
                child: Text(
                  'Received: ${AppDateUtils.formatCurrency(m['total_received_in_chit'])}',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.blue500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _openMemberPassbook(
                m['member_id'],
                name,
                groupId: m['group_id'],
                groupName: m['group_name']?.toString(),
              ),
              icon: const Icon(LucideIcons.fileText, size: 13),
              label: const Text('Chit Statement', style: TextStyle(fontSize: 11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String value, String sub, Color color) {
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
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: context.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            sub,
            style: TextStyle(fontSize: 10, color: context.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ReportMemberPassbookSheet extends StatefulWidget {
  final dynamic memberId;
  final String memberName;
  final dynamic groupId;
  final String? groupName;

  const _ReportMemberPassbookSheet({
    required this.memberId,
    required this.memberName,
    this.groupId,
    this.groupName,
  });

  @override
  State<_ReportMemberPassbookSheet> createState() =>
      _ReportMemberPassbookSheetState();
}

class _ReportMemberPassbookSheetState extends State<_ReportMemberPassbookSheet> {
  bool _loading = true;
  Map<String, dynamic>? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final url = widget.groupId != null
          ? '/admin/members/${widget.memberId}/passbook?groupId=${widget.groupId}'
          : '/admin/members/${widget.memberId}/passbook';
      final res = await DioClient.instance.get(url);
      if (res.data is Map && res.data['success'] == true) {
        _data = Map<String, dynamic>.from(res.data['data'] as Map? ?? {});
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_data?['summary'] as Map<String, dynamic>?) ?? {};
    final collections = (_data?['collections'] as List<dynamic>?) ?? [];
    final member = (_data?['member'] as Map<String, dynamic>?) ?? {};

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.memberName} — Passbook',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16, color: context.textPrimary),
                    ),
                    if (widget.groupName != null)
                      Text(widget.groupName!,
                          style: TextStyle(fontSize: 12, color: context.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(LucideIcons.x, color: context.textMuted),
              ),
            ],
          ),
          const Divider(),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else
            Expanded(
              child: ListView(
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill('Total Paid', AppDateUtils.formatCurrency(summary['totalPaid']),
                          AppColors.emerald600),
                      _pill('Dividends', AppDateUtils.formatCurrency(summary['totalDividends']),
                          AppColors.amber600),
                      _pill('Prize Won', AppDateUtils.formatCurrency(summary['totalPrizeWon']),
                          AppColors.purple500),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final text = WhatsAppUtils.getPassbookText(
                          member,
                          _data ?? const <String, dynamic>{},
                        );
                        WhatsAppUtils.sendMessage(
                            context, member['phone']?.toString() ?? '', text);
                      },
                      icon: const Icon(LucideIcons.messageCircle, size: 14),
                      label: const Text('WhatsApp Passbook'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Receipts (${collections.length})',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary)),
                  const SizedBox(height: 6),
                  ...collections.map((c) {
                    final m = c as Map<String, dynamic>;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${m['receipt_number'] ?? '-'} · ${m['group_name'] ?? ''}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12, color: context.textPrimary),
                      ),
                      subtitle: Text(
                        '${AppDateUtils.formatDate(m['collection_date'])} · ${m['payment_method'] ?? 'CASH'}',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                      trailing: Text(
                        AppDateUtils.formatCurrency(m['amount']),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: AppColors.emerald600),
                      ),
                    );
                  }),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pill(String label, String val, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text('$label: $val',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c)),
    );
  }
}
