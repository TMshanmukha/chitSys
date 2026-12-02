import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/export_csv_modal.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// FinLend Pro Collection Reports & Export CSV (`/interest/reports` — mirrors FinLendReportsPage.jsx).
class FinLendReportsScreen extends StatefulWidget {
  const FinLendReportsScreen({super.key});

  @override
  State<FinLendReportsScreen> createState() => _FinLendReportsScreenState();
}

class _FinLendReportsScreenState extends State<FinLendReportsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _collections = [];
  List<Map<String, dynamic>> _loans = [];
  String _dateRange = 'MONTH'; // TODAY | WEEK | MONTH | ALL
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
        DioClient.instance.get('/interest/reports/collections'),
        DioClient.instance.get('/interest/loans'),
      ]);
      if (results[0].data is Map && results[0].data['success'] == true) {
        final d = (results[0].data['data'] as Map<String, dynamic>?) ?? {};
        _collections = ((d['collections'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
      if (results[1].data is Map && results[1].data['success'] == true) {
        final raw = results[1].data['data'];
        final list = raw is Map ? (raw['loans'] as List<dynamic>? ?? []) : (raw as List<dynamic>? ?? []);
        _loans = list.whereType<Map<String, dynamic>>().toList();
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Error',
          message: FriendlyError.getMessage(err, 'Failed to load FinLend reports.'),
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

  List<Map<String, dynamic>> get _filteredCollections {
    final now = AppDateUtils.getServerDateIST();
    final todayStr = AppDateUtils.ymd(now);
    final q = _searchQuery.trim().toLowerCase();

    return _collections.where((c) {
      final cDateStr = (c['collection_date']?.toString() ?? '').split('T').first;
      if (_dateRange == 'TODAY' && cDateStr != todayStr) return false;
      if (_dateRange == 'WEEK') {
        final parsed = DateTime.tryParse(cDateStr);
        if (parsed == null || now.difference(parsed).inDays > 7) return false;
      }
      if (_dateRange == 'MONTH') {
        if (!cDateStr.startsWith(todayStr.substring(0, 7))) return false;
      }
      if (q.isEmpty) return true;
      return '${c['receipt_number']} ${c['customer_name']} ${c['customer_phone']} ${c['loan_account_number']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  void _openExport(List<Map<String, dynamic>> items) {
    final defaultName = 'FinLend_Collections_${_dateRange.toLowerCase()}.csv';
    ExportCsvModal.show(
      context,
      defaultFileName: defaultName,
      title: 'Export FinLend Collections',
      description: 'Save filtered collection receipts to CSV.',
      onExport: (fileName) {
        DeviceActions.exportCsv(
          context: context,
          fileName: fileName,
          headers: const [
            'Receipt #',
            'Date',
            'Customer',
            'Phone',
            'Loan Account',
            'Amount Collected',
            'Payment Method',
            'Collected By',
          ],
          rows: items
              .map((c) => [
                    c['receipt_number'] ?? '',
                    AppDateUtils.formatDate(c['collection_date']),
                    c['customer_name'] ?? '',
                    c['customer_phone'] ?? '',
                    c['loan_account_number'] ?? '',
                    c['amount_collected'] ?? c['amount'] ?? 0,
                    c['payment_method'] ?? 'CASH',
                    c['collected_by_name'] ?? 'Admin',
                  ])
              .toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredCollections;
    final totalCollected = items.fold<double>(
        0, (s, c) => s + _toNum(c['amount_collected'] ?? c['amount']));
    final totalCash = items
        .where((c) => (c['payment_method']?.toString() ?? 'CASH') == 'CASH')
        .fold<double>(0, (s, c) => s + _toNum(c['amount_collected'] ?? c['amount']));
    final totalOutstanding =
        _loans.fold<double>(0, (s, l) => s + _toNum(l['principal_outstanding']));

    return RefreshIndicator(
      onRefresh: () => _loadData(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Financial Reports',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: context.textPrimary)),
                    Text('${items.length} receipts issued',
                        style: TextStyle(fontSize: 11, color: context.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                onPressed: _refreshing ? null : () => _loadData(isManual: true),
                icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
              ElevatedButton.icon(
                onPressed: items.isEmpty ? null : () => _openExport(items),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.indigo600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text('Export CSV', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 3 Metric Cards
          Row(
            children: [
              _metric('Collected', AppDateUtils.formatCurrency(totalCollected),
                  AppColors.emerald600),
              const SizedBox(width: 8),
              _metric('Cash Mode', AppDateUtils.formatCurrency(totalCash),
                  AppColors.indigo500),
              const SizedBox(width: 8),
              _metric('Principal Left', AppDateUtils.formatCurrency(totalOutstanding),
                  AppColors.amber600),
            ],
          ),
          const SizedBox(height: 12),

          // Date Range Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('TODAY', 'Today'),
                ('WEEK', 'This Week'),
                ('MONTH', 'This Month'),
                ('ALL', 'All Time'),
              ].map((o) {
                final active = _dateRange == o.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      o.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: AppColors.indigo600,
                    backgroundColor: context.wellBg,
                    onSelected: (_) => setState(() => _dateRange = o.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Filter statement by customer name, receipt #, phone...',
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
          else if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: const Center(child: Text('No collection receipts in selected range.')),
            )
          else
            ...items.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${c['receipt_number'] ?? ''} · ${c['customer_name'] ?? ''}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: context.textPrimary)),
                            Text(
                              '${AppDateUtils.formatDate(c['collection_date'])} · ${c['payment_method'] ?? 'CASH'} · ${c['collected_by_name'] ?? 'Admin'}',
                              style: TextStyle(fontSize: 11, color: context.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppDateUtils.formatCurrency(c['amount_collected'] ?? c['amount']),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: AppColors.emerald600),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Widget _metric(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
            const SizedBox(height: 2),
            Text(
              val,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
