import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/device_actions.dart';
import '../../../core/utils/friendly_error.dart';
import '../../../core/utils/whatsapp_utils.dart';
import '../../../shared/widgets/export_csv_modal.dart';
import 'chit_completion_modal.dart';

/// 1:1 parity with frontend/src/components/ChitHistoryModal.jsx:
/// 6 Tabs: 1. Member Charts, 2. Financial Overview, 3. Subscribers, 4. Collections, 5. Auctions, 6. Chit Nodes
/// + Isolated Member Passbook sub-modal + Export CSV + WhatsApp + Call + Complete Chit + Print
class ChitHistoryModal extends StatefulWidget {
  final int groupId;
  final VoidCallback? onGroupUpdated;

  const ChitHistoryModal({
    super.key,
    required this.groupId,
    this.onGroupUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required int groupId,
    VoidCallback? onGroupUpdated,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChitHistoryModal(groupId: groupId, onGroupUpdated: onGroupUpdated),
    );
  }

  @override
  State<ChitHistoryModal> createState() => _ChitHistoryModalState();
}

class _ChitHistoryModalState extends State<ChitHistoryModal> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};
  String _activeTab = 'charts';
  String _chartSearch = '';
  String _memberSearch = '';
  String _memberFilter = 'ALL'; // ALL, PRIZED, UNPRIZED, PAID, ZERO_PAID
  String _memberSort = 'TICKET_ASC';

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/groups/${widget.groupId}');
      final body = res.data;
      if (body is Map && body['success'] == true && body['data'] is Map) {
        setState(() {
          _data = Map<String, dynamic>.from(body['data']);
          _loading = false;
        });
      } else {
        setState(() {
          _error = (body is Map ? body['message']?.toString() : null) ?? 'Failed to load chit scheme details.';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = FriendlyError.getMessage(e, 'Unable to fetch chit ledger.');
        _loading = false;
      });
    }
  }

  void _openMemberPassbook(Map<String, dynamic> member) {
    final mid = member['member_id'] ?? member['id'];
    if (mid == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _IsolatedChitPassbookModal(
        member: member,
        group: _data,
        memberId: int.tryParse(mid.toString()) ?? 0,
        groupId: widget.groupId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final group = _data;
    final members = (_data['members'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final collections = (_data['collections'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final auctions = (_data['auctions'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final stops = (_data['stops'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
    final financials = (_data['financials'] as Map?) ?? {};

    final freq = (group['collection_frequency'] ?? group['frequency'] ?? 'DAILY').toString().toUpperCase();
    final isDaily = freq == 'DAILY' || freq == 'DAILY_ROUTE';
    final isDailyChitType = (group['chit_type'] ?? '').toString().toUpperCase() == 'DAILY_CHIT';
    final periodLabel = isDaily ? 'Days' : 'Months';
    final totalPeriods = int.tryParse((group['duration_months'] ?? group['duration_periods'] ?? group['total_periods'] ?? '').toString()) ??
        (isDaily ? 100 : 20);
    final installment = double.tryParse((group['installment_amount'] ?? 0).toString()) ?? 0;

    // Enrich members for Charts tab (descending daysLeft, daysUnpaid, ticket)
    final chartRows = members.map((m) {
      final paidAmt = double.tryParse((m['total_paid'] ?? m['totalPaid'] ?? 0).toString()) ?? 0;
      final paidPeriods = installment > 0 ? (paidAmt / installment).floor() : 0;
      final periodsLeft = (totalPeriods - paidPeriods).clamp(0, totalPeriods);
      final remainingAmt = (periodsLeft * installment).clamp(0, double.infinity);
      final advPeriods = paidPeriods > totalPeriods ? paidPeriods - totalPeriods : 0;
      return {
        ...m,
        'totalPaid': paidAmt,
        'daysPaid': paidPeriods,
        'daysLeft': periodsLeft,
        'advPeriods': advPeriods,
        'amountRemaining': remainingAmt,
      };
    }).where((m) {
      if (_chartSearch.trim().isEmpty) return true;
      final q = _chartSearch.toLowerCase();
      return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (m['ticket_number']?.toString().toLowerCase().contains(q) ?? false) ||
          (m['phone']?.toString().toLowerCase().contains(q) ?? false);
    }).toList()
      ..sort((a, b) {
        final d1 = (b['daysLeft'] as int).compareTo(a['daysLeft'] as int);
        if (d1 != 0) return d1;
        return (a['ticket_number']?.toString() ?? '').compareTo(b['ticket_number']?.toString() ?? '');
      });

    final status = (group['status'] ?? 'ACTIVE').toString().toUpperCase();

    final tabs = <MapEntry<String, String>>[
      const MapEntry('charts', '1. Member Charts'),
      const MapEntry('overview', '2. Financial Overview'),
      MapEntry('members', '3. Subscribers (${members.length})'),
      MapEntry('collections', '4. Collections (${collections.length})'),
      if (!isDailyChitType) MapEntry('auctions', '5. Auctions (${auctions.length})'),
      MapEntry('nodes', '${isDailyChitType ? 5 : 6}. Chit Nodes (${stops.length})'),
    ];

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.cardBorder),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: context.textMuted.withOpacity(0.4), borderRadius: BorderRadius.circular(2)),
            ),
            // Modal Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group['group_name']?.toString() ?? 'Chit Ledger',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary),
                            ),
                            Text(
                              '${group['group_code'] ?? ''} · $status · $freq',
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (!_loading && status != 'COMPLETED' && status != 'INACTIVE')
                        TextButton.icon(
                          onPressed: () {
                            ChitCompletionModal.show(
                              context,
                              group: group,
                              onCompleted: () {
                                _fetchDetails();
                                widget.onGroupUpdated?.call();
                              },
                            );
                          },
                          icon: const Icon(LucideIcons.circleCheck, size: 15, color: AppColors.emerald500),
                          label: const Text(
                            'Complete Chit',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.emerald500),
                          ),
                        ),
                      IconButton(
                        onPressed: () {
                          DeviceActions.printKeyValueDocument(
                            context: context,
                            title: '${group['group_name'] ?? 'Chit Scheme'} - Ledger Summary',
                            subtitle: 'Frequency: $freq',
                            summaryRows: [
                              MapEntry('Total Pool', AppDateUtils.formatCurrency(group['total_pool_amount'] ?? group['total_chit_value'] ?? group['pool_amount'] ?? 0)),
                              MapEntry('Installment', AppDateUtils.formatCurrency(installment)),
                              MapEntry('Total Collected', AppDateUtils.formatCurrency(financials['totalCollected'] ?? 0)),
                              MapEntry('Total Cash', AppDateUtils.formatCurrency(financials['totalCash'] ?? 0)),
                              MapEntry('Total Digital', AppDateUtils.formatCurrency(financials['totalDigital'] ?? 0)),
                              MapEntry('Dividends Distributed', AppDateUtils.formatCurrency(financials['totalDividendsDistributed'] ?? 0)),
                            ],
                          );
                        },
                        icon: Icon(LucideIcons.printer, size: 17, color: context.textBody),
                        tooltip: 'Print',
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Horizontal Tab Strip
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: tabs.map((t) {
                        final sel = _activeTab == t.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(t.value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            selected: sel,
                            selectedColor: AppColors.blue600,
                            labelStyle: TextStyle(color: sel ? Colors.white : context.textBody),
                            onSelected: (_) => setState(() => _activeTab = t.key),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Body
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, style: const TextStyle(color: AppColors.rose500)),
                                const SizedBox(height: 10),
                                ElevatedButton(onPressed: _fetchDetails, child: const Text('Retry')),
                              ],
                            ),
                          ),
                        )
                      : _buildActiveTab(
                          group: group,
                          chartRows: chartRows,
                          members: members,
                          collections: collections,
                          auctions: auctions,
                          stops: stops,
                          financials: financials,
                          totalPeriods: totalPeriods,
                          periodLabel: periodLabel,
                          installment: installment,
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTab({
    required Map<String, dynamic> group,
    required List<Map<String, dynamic>> chartRows,
    required List<Map<String, dynamic>> members,
    required List<Map<String, dynamic>> collections,
    required List<Map<String, dynamic>> auctions,
    required List<Map<String, dynamic>> stops,
    required Map financials,
    required int totalPeriods,
    required String periodLabel,
    required double installment,
  }) {
    switch (_activeTab) {
      case 'charts':
        final double sumPaid = chartRows.fold<double>(0, (s, r) => s + (r['totalPaid'] as num).toDouble());
        final double sumPending = chartRows.fold<double>(0, (s, r) => s + (r['amountRemaining'] as num).toDouble());
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    textInputAction: TextInputAction.search,
                    onChanged: (v) => setState(() => _chartSearch = v),
                    decoration: InputDecoration(
                      hintText: 'Search members by name, ticket #, phone...',
                      prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    ExportCsvModal.show(
                      context,
                      defaultFileName: '${group['group_code'] ?? 'Chit'}_Member_Charts_Sheet',
                      onExport: (fileName) {
                        DeviceActions.exportCsv(
                          context: context,
                          fileName: fileName,
                          headers: [
                            'Ticket #',
                            'Member Name',
                            'Phone',
                            'Total $periodLabel',
                            'Paid $periodLabel',
                            '$periodLabel Left',
                            'Paid Amount',
                            'Pending Amount',
                          ],
                          rows: chartRows
                              .map((r) => [
                                    r['ticket_number'] ?? '',
                                    r['full_name'] ?? '',
                                    r['phone'] ?? '',
                                    totalPeriods,
                                    r['daysPaid'],
                                    r['daysLeft'],
                                    r['totalPaid'],
                                    r['amountRemaining'],
                                  ])
                              .toList(),
                        );
                      },
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    elevation: 0,
                  ),
                  icon: const Icon(LucideIcons.download, size: 15),
                  label: const Text('CSV', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Totals summary bar + visual stacked collection ratio
            Builder(builder: (context) {
              final totalExpected = (sumPaid + sumPending).clamp(1.0, double.infinity);
              final paidFrac = (sumPaid / totalExpected).clamp(0.0, 1.0);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.wellBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Paid: ${AppDateUtils.formatCurrency(sumPaid)}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                        Text('Total Pending: ${AppDateUtils.formatCurrency(sumPending)}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.rose500)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: [
                            if (paidFrac > 0)
                              Expanded(
                                flex: (paidFrac * 1000).round().clamp(1, 1000),
                                child: Container(color: AppColors.emerald500),
                              ),
                            if (paidFrac < 1.0)
                              Expanded(
                                flex: ((1.0 - paidFrac) * 1000).round().clamp(1, 1000),
                                child: Container(color: AppColors.rose500.withOpacity(0.55)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(paidFrac * 100).toStringAsFixed(1)}% of total pool schedule collected',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: context.textSecondary),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 10),
            ...chartRows.map((m) {
              final prized = m['is_prized'] == true || m['is_prized'] == 1;
              final adv = (m['advPeriods'] as int?) ?? 0;
              final paidCount = (m['daysPaid'] as int?) ?? 0;
              final memberProgress = totalPeriods > 0 ? (paidCount / totalPeriods).clamp(0.0, 1.0) : 0.0;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.wellBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.blue500.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '#${m['ticket_number'] ?? '-'}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.blue500),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            m['full_name']?.toString() ?? 'Subscriber',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary),
                          ),
                        ),
                        if (prized)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.amber500.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              '🏆 Prized',
                              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppColors.amber500),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: memberProgress,
                        minHeight: 6,
                        backgroundColor: context.cardBorder,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          memberProgress >= 1.0 ? AppColors.emerald500 : AppColors.blue500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Paid: ${m['daysPaid']} / $totalPeriods $periodLabel${adv > 0 ? " (+$adv Adv)" : ""}',
                            style: TextStyle(fontSize: 11, color: context.textSecondary)),
                        Text('${m['daysLeft']} $periodLabel Left',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber500)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Paid: ${AppDateUtils.formatCurrency(m['totalPaid'])}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                        Text('Pending: ${AppDateUtils.formatCurrency(m['amountRemaining'])}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.rose500)),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            final msg = WhatsAppUtils.getChartReminderText(m, group, totalPeriods, periodLabel: periodLabel);
                            WhatsAppUtils.sendMessage(context, m['phone']?.toString(), msg);
                          },
                          icon: const Icon(LucideIcons.messageCircle, size: 14, color: AppColors.emerald500),
                          label: const Text('WhatsApp', style: TextStyle(fontSize: 11, color: AppColors.emerald500)),
                        ),
                        TextButton.icon(
                          onPressed: () => WhatsAppUtils.dialPhone(context, m['phone']?.toString()),
                          icon: const Icon(LucideIcons.phone, size: 14, color: AppColors.blue500),
                          label: const Text('Call', style: TextStyle(fontSize: 11, color: AppColors.blue500)),
                        ),
                        ElevatedButton(
                          onPressed: () => _openMemberPassbook(m),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.indigo600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            elevation: 0,
                          ),
                          child: const Text('Passbook', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        );

      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _SummaryBlock(
              title: 'Scheme Specifications',
              rows: [
                MapEntry('Pool Value', AppDateUtils.formatCurrency(group['total_chit_value'] ?? group['pool_amount'] ?? 0)),
                MapEntry('Installment', AppDateUtils.formatCurrency(installment)),
                MapEntry('Foreman Commission', '${group['commission_percent'] ?? group['foreman_commission_percent'] ?? 5}%'),
                MapEntry('Duration', '$totalPeriods $periodLabel'),
                MapEntry('Start Date', AppDateUtils.formatDate(group['start_date'])),
              ],
            ),
            const SizedBox(height: 12),
            _SummaryBlock(
              title: 'Realized Collections',
              rows: [
                MapEntry('Total Collected', AppDateUtils.formatCurrency(financials['totalCollected'] ?? 0)),
                MapEntry('Physical Cash', AppDateUtils.formatCurrency(financials['totalCash'] ?? 0)),
                MapEntry('Digital / UPI', AppDateUtils.formatCurrency(financials['totalDigital'] ?? 0)),
                MapEntry('Receipts Issued', '${financials['receiptsCount'] ?? collections.length}'),
              ],
            ),
            const SizedBox(height: 12),
            _SummaryBlock(
              title: 'Dividends & Payouts',
              rows: [
                MapEntry('Dividends Distributed', AppDateUtils.formatCurrency(financials['totalDividendsDistributed'] ?? 0)),
                MapEntry('Prize Disbursed', AppDateUtils.formatCurrency(financials['totalPrizeDisbursed'] ?? 0)),
              ],
            ),
          ],
        );

      case 'members':
        final filtered = members.where((m) {
          final prized = m['is_prized'] == true || m['is_prized'] == 1;
          final paid = double.tryParse((m['total_paid'] ?? 0).toString()) ?? 0;
          if (_memberFilter == 'PRIZED' && !prized) return false;
          if (_memberFilter == 'UNPRIZED' && prized) return false;
          if (_memberFilter == 'PAID' && paid <= 0) return false;
          if (_memberFilter == 'ZERO_PAID' && paid > 0) return false;
          if (_memberSearch.trim().isNotEmpty) {
            final q = _memberSearch.toLowerCase();
            return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
                (m['ticket_number']?.toString().toLowerCase().contains(q) ?? false);
          }
          return true;
        }).toList()
          ..sort((a, b) {
            if (_memberSort == 'PAID_DESC') {
              return (double.tryParse('${b['total_paid'] ?? 0}') ?? 0)
                  .compareTo(double.tryParse('${a['total_paid'] ?? 0}') ?? 0);
            }
            if (_memberSort == 'NAME_ASC') {
              return (a['full_name']?.toString() ?? '').compareTo(b['full_name']?.toString() ?? '');
            }
            return (int.tryParse('${a['ticket_number'] ?? 0}') ?? 0)
                .compareTo(int.tryParse('${b['ticket_number'] ?? 0}') ?? 0);
          });

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextField(
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _memberSearch = v),
              decoration: InputDecoration(
                hintText: 'Search subscribers...',
                prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _memberFilter,
                    decoration: const InputDecoration(labelText: 'Filter'),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('All Subscribers')),
                      DropdownMenuItem(value: 'PRIZED', child: Text('Prized')),
                      DropdownMenuItem(value: 'UNPRIZED', child: Text('Unprized')),
                      DropdownMenuItem(value: 'PAID', child: Text('Paid (> ₹0)')),
                      DropdownMenuItem(value: 'ZERO_PAID', child: Text('Zero Paid')),
                    ],
                    onChanged: (v) => setState(() => _memberFilter = v ?? 'ALL'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _memberSort,
                    decoration: const InputDecoration(labelText: 'Sort'),
                    items: const [
                      DropdownMenuItem(value: 'TICKET_ASC', child: Text('Ticket # Asc')),
                      DropdownMenuItem(value: 'PAID_DESC', child: Text('Highest Paid')),
                      DropdownMenuItem(value: 'NAME_ASC', child: Text('Name (A-Z)')),
                    ],
                    onChanged: (v) => setState(() => _memberSort = v ?? 'TICKET_ASC'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...filtered.map((m) => ListTile(
                  tileColor: context.wellBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: context.cardBorder),
                  ),
                  title: Text('#${m['ticket_number'] ?? '-'} · ${m['full_name'] ?? 'Member'}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  subtitle: Text(
                    'Paid: ${AppDateUtils.formatCurrency(m['total_paid'] ?? 0)} · Dividends: ${AppDateUtils.formatCurrency(m['total_dividends'] ?? 0)}',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                  trailing: TextButton(
                    onPressed: () => _openMemberPassbook(m),
                    child: const Text('Chit Passbook', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                )),
          ],
        );

      case 'collections':
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: collections.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final c = collections[i];
            return Container(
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
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary)),
                        Text('${c['receipt_number'] ?? ''} · ${AppDateUtils.formatDateTime(c['collection_date'] ?? c['created_at'])}',
                            style: TextStyle(fontSize: 10.5, color: context.textSecondary)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(AppDateUtils.formatCurrency(c['amount'] ?? 0),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                      Text(c['payment_method']?.toString() ?? 'CASH',
                          style: TextStyle(fontSize: 10, color: context.textMuted)),
                    ],
                  ),
                ],
              ),
            );
          },
        );

      case 'auctions':
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: auctions.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final a = auctions[i];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.wellBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Draw #${a['auction_month'] ?? a['period_number'] ?? i + 1}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.amber500)),
                      Text(a['payout_status']?.toString() ?? 'PENDING',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Winner: ${a['winner_name'] ?? 'N/A'}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  const SizedBox(height: 4),
                  Text(
                    'Bid Discount: ${AppDateUtils.formatCurrency(a['bid_amount'] ?? a['winning_bid'] ?? 0)} · Dividend: ${AppDateUtils.formatCurrency(a['dividend_per_member'] ?? 0)} · Payout: ${AppDateUtils.formatCurrency(a['net_prize_amount'] ?? a['payout_amount'] ?? 0)}',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                ],
              ),
            );
          },
        );

      default: // nodes
        return GridView.builder(
          padding: const EdgeInsets.all(14),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.1,
          ),
          itemCount: stops.length,
          itemBuilder: (_, i) {
            final s = stops[i];
            return Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.wellBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Node #${s['stop_order'] ?? s['ticket_number'] ?? i + 1}',
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppColors.blue500)),
                  Text(s['member_name']?.toString() ?? 'Subscriber',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary)),
                ],
              ),
            );
          },
        );
    }
  }
}

class _SummaryBlock extends StatelessWidget {
  final String title;
  final List<MapEntry<String, String>> rows;

  const _SummaryBlock({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
          const Divider(height: 16),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(r.key, style: TextStyle(fontSize: 11.5, color: context.textSecondary)),
                  Text(r.value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: context.textPrimary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IsolatedChitPassbookModal extends StatefulWidget {
  final Map<String, dynamic> member;
  final Map<String, dynamic> group;
  final int memberId;
  final int groupId;

  const _IsolatedChitPassbookModal({
    required this.member,
    required this.group,
    required this.memberId,
    required this.groupId,
  });

  @override
  State<_IsolatedChitPassbookModal> createState() => _IsolatedChitPassbookModalState();
}

class _IsolatedChitPassbookModalState extends State<_IsolatedChitPassbookModal> {
  bool _loading = true;
  Map<String, dynamic> _passbook = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.get<dynamic>(
        '/admin/members/${widget.memberId}/passbook',
        queryParameters: {'groupId': widget.groupId},
      );
      if (res.data is Map && res.data['success'] == true && res.data['data'] is Map) {
        setState(() {
          _passbook = Map<String, dynamic>.from(res.data['data']);
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_passbook['summary'] as Map?) ?? {};
    final colls = (_passbook['collections'] as List?) ?? [];

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${widget.member['full_name'] ?? 'Member'} · Chit Passbook',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        Text('${widget.group['group_name'] ?? ''} · Ticket #${widget.member['ticket_number'] ?? '-'}',
                            style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      final msg = WhatsAppUtils.getPassbookText(
                        widget.member,
                        _passbook,
                        specificGroup: widget.group,
                      );
                      WhatsAppUtils.sendMessage(context, widget.member['phone']?.toString(), msg);
                    },
                    icon: const Icon(LucideIcons.messageCircle, color: AppColors.emerald500),
                    tooltip: 'WhatsApp Passbook',
                  ),
                  IconButton(
                    onPressed: () {
                      DeviceActions.printKeyValueDocument(
                        context: context,
                        title: 'Chit Statement - ${widget.member['full_name']}',
                        subtitle: '${widget.group['group_name']}',
                        summaryRows: [
                          MapEntry('Total Paid', AppDateUtils.formatCurrency(summary['totalPaid'] ?? 0)),
                          MapEntry('Dividend Benefit', AppDateUtils.formatCurrency(summary['totalDividendsEarned'] ?? 0)),
                          MapEntry('Prize Won', AppDateUtils.formatCurrency(summary['totalPrizeMoneyWon'] ?? 0)),
                          MapEntry('Balance Summary', AppDateUtils.formatCurrency(summary['netPosition'] ?? 0)),
                        ],
                      );
                    },
                    icon: Icon(LucideIcons.printer, color: context.textBody),
                    tooltip: 'Print Chit Statement',
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, color: context.textMuted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 2.0,
                          children: [
                            _StatTile('Total Paid', AppDateUtils.formatCurrency(summary['totalPaid'] ?? 0), AppColors.emerald500),
                            _StatTile('Dividends Credited', AppDateUtils.formatCurrency(summary['totalDividendsEarned'] ?? 0), AppColors.blue500),
                            _StatTile('Prize Money Won', AppDateUtils.formatCurrency(summary['totalPrizeMoneyWon'] ?? 0), AppColors.amber500),
                            _StatTile('Net Position', AppDateUtils.formatCurrency(summary['netPosition'] ?? 0), AppColors.indigo500),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text('Payment Receipts (${colls.length})',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        const SizedBox(height: 8),
                        ...colls.map((c) {
                          final m = (c as Map);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: context.wellBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: context.cardBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m['receipt_number']?.toString() ?? '-',
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary)),
                                    Text(AppDateUtils.formatDate(m['collection_date'] ?? m['created_at']),
                                        style: TextStyle(fontSize: 10.5, color: context.textSecondary)),
                                  ],
                                ),
                                Text(AppDateUtils.formatCurrency(m['amount'] ?? 0),
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String val;
  final Color color;

  const _StatTile(this.label, this.val, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted, fontWeight: FontWeight.w700)),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
