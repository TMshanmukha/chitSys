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
import '../../../../shared/widgets/pagination_bar.dart';

/// Admin Profile, Foreman Commissions & Collection Inflows (`/admin/profile`, `/admin/commissions`, `/admin/earnings`).
class AdminCommissionsScreen extends StatefulWidget {
  const AdminCommissionsScreen({super.key});

  @override
  State<AdminCommissionsScreen> createState() => _AdminCommissionsScreenState();
}

class _AdminCommissionsScreenState extends State<AdminCommissionsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  String _error = '';

  Map<String, dynamic> _data = {};
  List<dynamic> _duesItems = [];
  String _activeSection = 'overview'; // 'overview' | 'auctions' | 'collections'
  String _ledgerSearch = '';

  // Filters
  String _startDate = '';
  String _endDate = '';
  String _groupId = '';
  String _agentId = '';
  String _frequency = '';
  String _paymentMethod = '';

  // Pending chits expandable box
  bool _isPendingChitsOpen = false;
  String _pendingSearch = '';
  int _pendingPage = 1;
  int _pendingPageSize = 10;

  // Ledger pagination
  int _auctionPage = 1;
  int _auctionPageSize = 10;
  int _paymentPage = 1;
  int _paymentPageSize = 10;

  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsubSocket = SocketService.instance.subscribe(
      ['commissions', 'collections', 'auctions'],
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
    setState(() => _error = '');

    try {
      final params = <String, dynamic>{};
      if (_startDate.isNotEmpty) params['startDate'] = _startDate;
      if (_endDate.isNotEmpty) params['endDate'] = _endDate;
      if (_groupId.isNotEmpty) params['groupId'] = _groupId;
      if (_agentId.isNotEmpty) params['agentId'] = _agentId;
      if (_frequency.isNotEmpty) params['frequency'] = _frequency;
      if (_paymentMethod.isNotEmpty) params['paymentMethod'] = _paymentMethod;

      final responses = await Future.wait([
        DioClient.instance.get('/admin/commissions', queryParameters: params).catchError((e) => throw e),
        DioClient.instance.get(
          '/admin/pending-dues',
          queryParameters: _groupId.isNotEmpty ? {'groupId': _groupId} : null,
        ),
      ]);

      final commRes = responses[0].data;
      Map<String, dynamic> backendData = {};
      if (commRes is Map && commRes['success'] == true) {
        backendData = Map<String, dynamic>.from(commRes['data'] as Map? ?? {});
      }

      final duesRes = responses[1].data;
      if (duesRes is Map && duesRes['success'] == true) {
        final duesData = duesRes['data'] as Map<String, dynamic>? ?? {};
        _duesItems = (duesData['items'] as List<dynamic>?) ?? [];
        final duesSummary = duesData['summary'] as Map<String, dynamic>? ?? {};
        final overview = Map<String, dynamic>.from(
            backendData['financialOverview'] as Map? ?? {});
        final pendingSum = _toNum(
            duesSummary['totalPendingOverall'] ?? duesSummary['totalUnpaidAmount']);
        if (pendingSum > 0 || _toNum(overview['pendingAdvancesAmount']) == 0) {
          overview['pendingAdvancesAmount'] = pendingSum;
        }
        backendData['financialOverview'] = overview;
      }

      _data = backendData;
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Failed to load profile and commission intelligence.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _pendingChits {
    final map = <String, Map<String, dynamic>>{};
    for (final raw in _duesItems.whereType<Map<String, dynamic>>()) {
      final pendingAmt = _toNum(raw['pendingAmount']);
      final st = raw['status']?.toString() ?? '';
      if (pendingAmt > 0 || st == 'NOT_PAID' || st == 'PARTIAL' || st == 'ADMIN_COVERED') {
        final gId = '${raw['groupId'] ?? raw['group_id'] ?? 'unknown'}';
        map.putIfAbsent(gId, () => {
              'group_id': raw['groupId'] ?? raw['group_id'],
              'group_name': raw['groupName'] ?? raw['group_name'] ?? 'Chit Scheme',
              'group_code': raw['groupCode'] ?? raw['group_code'] ?? '',
              'frequency': raw['frequency'] ?? 'DAILY',
              'chit_type': raw['chitType'] ?? raw['chit_type'] ?? '',
              'pending_amount': 0.0,
              'members_count': 0,
            });
        map[gId]!['pending_amount'] = (map[gId]!['pending_amount'] as double) + pendingAmt;
        map[gId]!['members_count'] = (map[gId]!['members_count'] as int) + 1;
      }
    }
    final q = _pendingSearch.trim().toLowerCase();
    return map.values.where((c) {
      if (q.isEmpty) return true;
      return '${c['group_name']} ${c['group_code']} ${c['frequency']} ${c['chit_type']}'
          .toLowerCase()
          .contains(q);
    }).toList();
  }

  Future<void> _pickFilterDate(bool isStart) async {
    final cur = isStart ? _startDate : _endDate;
    final initial = cur.isNotEmpty ? (DateTime.tryParse(cur) ?? DateTime.now()) : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = AppDateUtils.ymd(picked);
        } else {
          _endDate = AppDateUtils.ymd(picked);
        }
      });
      _loadData();
    }
  }

  void _exportAuctionCsv(List<Map<String, dynamic>> rows) {
    final defaultName =
        'Foreman_Commission_Ledger_${AppDateUtils.ymd(DateTime.now())}.csv';
    ExportCsvModal.show(
      context,
      defaultFileName: defaultName,
      title: 'Export Commission Ledger',
      description:
          'Enter a custom file name before downloading your Foreman Commission ledger.',
      onExport: (fileName) {
        DeviceActions.exportCsv(
          context: context,
          fileName: fileName,
          headers: const [
            'Date',
            'Chit Scheme',
            'Scheme Code',
            'Chit Type',
            'Draw #',
            'Pool Amount (Rs)',
            'Winning Bid (Rs)',
            'Foreman Commission (Rs)',
            'Winner Name',
            'Winning Ticket',
            'Status',
          ],
          rows: rows
              .map((a) => [
                    AppDateUtils.formatDate(a['auction_date']),
                    a['group_name'] ?? '',
                    a['group_code'] ?? '',
                    a['chit_type'] ?? '',
                    a['draw_number'] ?? 1,
                    a['total_pool_amount'] ?? 0,
                    a['bid_discount'] ?? 0,
                    a['foreman_commission'] ?? 0,
                    a['winner_name'] ?? '',
                    a['winning_ticket_number'] ?? '',
                    a['payout_status'] ?? 'PENDING',
                  ])
              .toList(),
        );
      },
    );
  }

  void _exportPaymentsCsv(List<Map<String, dynamic>> rows) {
    final defaultName = 'Collections_Inflows_${AppDateUtils.ymd(DateTime.now())}.csv';
    ExportCsvModal.show(
      context,
      defaultFileName: defaultName,
      title: 'Export Collections Inflows',
      description: 'Save filtered collection inflows as CSV.',
      onExport: (fileName) {
        DeviceActions.exportCsv(
          context: context,
          fileName: fileName,
          headers: const [
            'Receipt No.',
            'Date',
            'Chit Scheme',
            'Subscriber',
            'Phone',
            'Amount (Rs)',
            'Mode',
            'Collected By',
          ],
          rows: rows
              .map((p) => [
                    p['receipt_number'] ?? '',
                    AppDateUtils.formatDate(p['collection_date']),
                    p['group_name'] ?? '',
                    p['member_name'] ?? '',
                    p['member_phone'] ?? '',
                    p['amount'] ?? 0,
                    p['payment_method'] ?? 'CASH',
                    p['collected_by'] ?? 'Admin / Office',
                  ])
              .toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = (_data['adminUser'] as Map<String, dynamic>?) ?? {};
    final profile = (_data['adminProfile'] as Map<String, dynamic>?) ?? {};
    final overview = (_data['financialOverview'] as Map<String, dynamic>?) ?? {};
    final filtersMeta = (_data['collectionFilters'] as Map<String, dynamic>?) ?? {};
    final filterGroups = (filtersMeta['groups'] as List<dynamic>?) ?? [];
    final filterAgents = (filtersMeta['agents'] as List<dynamic>?) ?? [];

    final rawAuctions = ((_data['auctionLedger'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final rawPayments = ((_data['paymentsLedger'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final q = _ledgerSearch.trim().toLowerCase();
    final filteredAuctions = rawAuctions.where((a) {
      if (q.isEmpty) return true;
      return '${a['group_name']} ${a['group_code']} ${a['winner_name']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    final filteredPayments = rawPayments.where((p) {
      if (q.isEmpty) return true;
      return '${p['receipt_number']} ${p['group_name']} ${p['member_name']} ${p['collected_by']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    final isSuper = user['role']?.toString() == 'SUPER_ADMIN';
    final pendingChits = _pendingChits;

    return RefreshIndicator(
      onRefresh: () => _loadData(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Hero Identity Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E3A8A), Color(0xFF1D4ED8), Color(0xFF4338CA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      child: const Icon(LucideIcons.shieldCheck, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user['full_name']?.toString() ?? 'Business Administrator',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isSuper
                                ? 'Super Administrator · Statutory Earnings & Oversight'
                                : 'Administrator · Statutory Earnings & Oversight',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 11,
                            ),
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
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(LucideIcons.refreshCw, color: Colors.white, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _heroChip('Username: ${user['username'] ?? 'admin'}'),
                    _heroChip('Foreman 5%: ${AppDateUtils.formatCurrency(overview['totalForemanCommission'])}'),
                  ],
                ),
              ],
            ),
          ),

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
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

          const SizedBox(height: 12),
          // Filters + Quick Frequency Chips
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
                Text(
                  'Filter KPI metrics, foreman commissions, inflows, and ledger entries by chit, date range, or agent.',
                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ('', 'All Schemes'),
                      ('DAILY', 'Daily Chits'),
                      ('MONTHLY', 'Monthly Chits'),
                    ].map((opt) {
                      final active = _frequency == opt.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(
                            opt.$2,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : context.textSecondary,
                            ),
                          ),
                          selected: active,
                          selectedColor: opt.$1 == 'MONTHLY' ? AppColors.purple600 : AppColors.blue600,
                          backgroundColor: context.wellBg,
                          onSelected: (_) {
                            setState(() => _frequency = opt.$1);
                            _loadData();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickFilterDate(true),
                        child: _dateBox(context, 'From Date', _startDate),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickFilterDate(false),
                        child: _dateBox(context, 'To Date', _endDate),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _groupId,
                        isExpanded: true,
                        decoration: _dropDec(context, 'Chit Scheme'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('All Chit Schemes')),
                          ...filterGroups.map((g) {
                            final m = g as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: m['id'].toString(),
                              child: Text('${m['group_name'] ?? ''}', overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          setState(() => _groupId = v ?? '');
                          _loadData();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _agentId,
                        isExpanded: true,
                        decoration: _dropDec(context, 'Collection Agent'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('All Field Agents')),
                          ...filterAgents.map((a) {
                            final m = a as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: m['id'].toString(),
                              child: Text('${m['full_name'] ?? ''}', overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          setState(() => _agentId = v ?? '');
                          _loadData();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _paymentMethod,
                        isExpanded: true,
                        decoration: _dropDec(context, 'Payment Method'),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('All Modes')),
                          DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                          DropdownMenuItem(value: 'UPI', child: Text('UPI / Digital')),
                          DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                          DropdownMenuItem(value: 'CHEQUE', child: Text('Cheque')),
                        ],
                        onChanged: (v) {
                          setState(() => _paymentMethod = v ?? '');
                          _loadData();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _startDate = '';
                          _endDate = '';
                          _groupId = '';
                          _agentId = '';
                          _frequency = '';
                          _paymentMethod = '';
                        });
                        _loadData();
                      },
                      icon: const Icon(LucideIcons.rotateCcw, size: 14),
                      label: const Text('Clear'),
                    ),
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
          else ...[
            // 7 KPI Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
              children: [
                _metricCard(
                  'STATUTORY COMMISSION',
                  AppDateUtils.formatCurrency(overview['totalForemanCommission']),
                  '5% Foreman Commission',
                  AppColors.amber600,
                ),
                _metricCard(
                  'AUCTIONS CONDUCTED',
                  '${overview['totalAuctionsConducted'] ?? 0}',
                  'Settled draw cycles',
                  AppColors.purple600,
                ),
                _metricCard(
                  'PAYMENTS RECEIVED',
                  AppDateUtils.formatCurrency(overview['totalPaymentsReceived']),
                  '${overview['totalTransactionsCount'] ?? 0} receipts',
                  AppColors.emerald600,
                ),
                _metricCard(
                  'PAYOUTS DISBURSED',
                  AppDateUtils.formatCurrency(overview['totalPayoutsDisbursed']),
                  'Awarded to winners',
                  AppColors.blue600,
                ),
                _metricCard(
                  'CHIT SCHEMES',
                  '${overview['totalGroupsCount'] ?? 0}',
                  'Registered pools',
                  AppColors.indigo500,
                ),
                _metricCard(
                  'FIELD AGENTS & MEMBERS',
                  '${overview['totalAgentsCount'] ?? 0} / ${overview['totalMembersCount'] ?? 0}',
                  'Agents / Subscribers',
                  AppColors.teal600,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 7th KPI: Auction Dues & Pending Chits Expandable Dropdown
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => setState(() => _isPendingChitsOpen = !_isPendingChitsOpen),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AUCTION DUES & MEMBER RECEIVABLES',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: context.textMuted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppDateUtils.formatCurrency(overview['pendingAdvancesAmount']),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.rose600,
                                ),
                              ),
                              Text(
                                'Total unpaid installment dues pending recovery across ${pendingChits.length} chits',
                                style: TextStyle(fontSize: 11, color: context.textMuted),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _isPendingChitsOpen
                              ? LucideIcons.chevronUp
                              : LucideIcons.chevronDown,
                          color: context.textMuted,
                        ),
                      ],
                    ),
                  ),
                  if (_isPendingChitsOpen) ...[
                    const Divider(height: 20),
                    TextField(
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() {
                        _pendingSearch = v;
                        _pendingPage = 1;
                      }),
                      decoration: InputDecoration(
                        hintText: 'Search pending chit scheme...',
                        prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (pendingChits.isEmpty)
                      Text('No pending dues found across schemes.',
                          style: TextStyle(fontSize: 12, color: context.textMuted))
                    else
                      ...() {
                        final total = pendingChits.length;
                        final s = ((_pendingPage - 1) * _pendingPageSize).clamp(0, total);
                        final e = (s + _pendingPageSize).clamp(0, total);
                        return [
                          ...pendingChits.sublist(s, e).map((chit) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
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
                                            '${chit['group_name']} (${chit['group_code']})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                              color: context.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${chit['frequency']} · ${chit['members_count']} unpaid',
                                            style: TextStyle(fontSize: 10, color: context.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'Due: ${AppDateUtils.formatCurrency(chit['pending_amount'])}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: AppColors.rose600,
                                      ),
                                    ),
                                  ],
                                ),
                              )),
                          if (total > _pendingPageSize)
                            PaginationBar(
                              currentPage: _pendingPage,
                              totalItems: total,
                              pageSize: _pendingPageSize,
                              onPageChange: (p) => setState(() => _pendingPage = p),
                              onPageSizeChange: (sz) => setState(() {
                                _pendingPageSize = sz;
                                _pendingPage = 1;
                              }),
                            ),
                        ];
                      }(),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),
            // 3 Sub-Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _tabBtn('overview', 'Full Admin Profile', LucideIcons.user),
                  const SizedBox(width: 8),
                  _tabBtn('auctions', 'Foreman Commission Ledger (${rawAuctions.length})',
                      LucideIcons.trophy),
                  const SizedBox(width: 8),
                  _tabBtn('collections', 'Collections Inflows (${rawPayments.length})',
                      LucideIcons.receipt),
                ],
              ),
            ),

            const SizedBox(height: 12),
            if (_activeSection == 'overview')
              _buildProfileSection(user, profile, isSuper)
            else if (_activeSection == 'auctions')
              _buildAuctionLedger(filteredAuctions, overview)
            else
              _buildPaymentsLedger(filteredPayments, overview),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileSection(
      Map<String, dynamic> user, Map<String, dynamic> profile, bool isSuper) {
    return Column(
      children: [
        _infoCard(
          title: 'Administrator Personal Details',
          badge: 'Database Verified',
          icon: LucideIcons.user,
          rows: [
            ('Full Legal Name', user['full_name']?.toString() ?? 'Business Administrator'),
            ('System Username', user['username']?.toString() ?? 'admin'),
            (
              'Authority Level',
              isSuper ? 'Super Administrator (Full Rights)' : 'Administrator'
            ),
            ('Registered Phone', user['phone']?.toString() ?? '9876543210'),
            (
              'Official Email',
              profile['official_email']?.toString() ?? 'admin@chitfundpro.com'
            ),
            ('Account Status', 'Active & Operational'),
            (
              'Account Created',
              user['created_at'] != null
                  ? AppDateUtils.formatDateTime(user['created_at'])
                  : 'System Initialized'
            ),
          ],
        ),
        const SizedBox(height: 12),
        _infoCard(
          title: 'Registered Firm Information',
          badge: 'Licensed',
          icon: LucideIcons.building2,
          rows: [
            (
              'Firm Legal Name',
              profile['firm_name']?.toString() ?? 'ChitFund Pro Enterprise Services'
            ),
            (
              'Registration No.',
              profile['registration_number']?.toString() ?? 'CF/TS/2026/8849'
            ),
            (
              'Jurisdiction',
              profile['registrar_office']?.toString() ??
                  'Office of the Registrar of Chits, Telangana'
            ),
            (
              'Statutory Compliance',
              profile['act_compliance']?.toString() ??
                  'Chit Funds Act, 1982 (Act No. 40 of 1982)'
            ),
          ],
        ),
        const SizedBox(height: 12),
        _infoCard(
          title: 'Operational Oversight & Security Protocol',
          badge: '256-Bit SSL Active',
          icon: LucideIcons.shieldCheck,
          rows: [
            ('Authority Role', isSuper ? 'Super Administrator' : 'Administrator'),
            ('System Database', 'chitfund_db (Active)'),
            ('Audit Trail', 'Immutable MySQL Logs'),
            ('Statutory Law', 'Chit Funds Act, 1982'),
          ],
        ),
      ],
    );
  }

  Widget _buildAuctionLedger(
      List<Map<String, dynamic>> rows, Map<String, dynamic> overview) {
    final total = rows.length;
    final s = ((_auctionPage - 1) * _auctionPageSize).clamp(0, total);
    final e = (s + _auctionPageSize).clamp(0, total);
    final pageRows = rows.sublist(s, e);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Statutory Foreman Commission Ledger',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary),
                ),
              ),
              OutlinedButton.icon(
                onPressed: rows.isEmpty ? null : () => _exportAuctionCsv(rows),
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text('CSV', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Total Lifetime Foreman Commission: ${AppDateUtils.formatCurrency(overview['totalForemanCommission'])}',
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.amber600),
          ),
          const SizedBox(height: 10),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _ledgerSearch = v;
              _auctionPage = 1;
              _paymentPage = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Search scheme, code, or winner...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          if (pageRows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Conducted chit auctions automatically register the 5% foreman commission into this ledger.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.textMuted),
              ),
            )
          else ...[
            ...pageRows.map((a) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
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
                          Expanded(
                            child: Text(
                              '${a['group_name']} (${a['group_code'] ?? ''})',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: context.textPrimary),
                            ),
                          ),
                          Text(
                            AppDateUtils.formatCurrency(a['foreman_commission']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: AppColors.amber600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Date: ${AppDateUtils.formatDate(a['auction_date'])} · Draw #${a['draw_number'] ?? 1} · Winner: ${a['winner_name'] ?? '-'} (#${a['winning_ticket_number'] ?? '-'})',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pool: ${AppDateUtils.formatCurrency(a['total_pool_amount'])} · Bid Discount: ${AppDateUtils.formatCurrency(a['bid_discount'])}',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                    ],
                  ),
                )),
            PaginationBar(
              currentPage: _auctionPage,
              totalItems: total,
              pageSize: _auctionPageSize,
              onPageChange: (p) => setState(() => _auctionPage = p),
              onPageSizeChange: (sz) => setState(() {
                _auctionPageSize = sz;
                _auctionPage = 1;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentsLedger(
      List<Map<String, dynamic>> rows, Map<String, dynamic> overview) {
    final total = rows.length;
    final s = ((_paymentPage - 1) * _paymentPageSize).clamp(0, total);
    final e = (s + _paymentPageSize).clamp(0, total);
    final pageRows = rows.sublist(s, e);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Collections Inflows',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary),
                ),
              ),
              OutlinedButton.icon(
                onPressed: rows.isEmpty ? null : () => _exportPaymentsCsv(rows),
                icon: const Icon(LucideIcons.download, size: 14),
                label: const Text('CSV', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _modeChip('Cash', overview['cashPayments'], AppColors.emerald600),
              _modeChip('Digital / UPI', overview['digitalPayments'], AppColors.blue600),
              _modeChip('Cheque', overview['chequePayments'], AppColors.amber600),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _ledgerSearch = v;
              _auctionPage = 1;
              _paymentPage = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Search receipt #, member, scheme, or agent...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          if (pageRows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No collection records found in database.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.textMuted),
              ),
            )
          else ...[
            ...pageRows.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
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
                          Expanded(
                            child: Text(
                              '${p['receipt_number'] ?? '-'} · ${p['member_name'] ?? ''}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: context.textPrimary),
                            ),
                          ),
                          Text(
                            AppDateUtils.formatCurrency(p['amount']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: AppColors.emerald600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p['group_name'] ?? ''} · ${AppDateUtils.formatDate(p['collection_date'])} ${p['collection_time'] != null ? AppDateUtils.formatTime(p['collection_time']) : ''}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Mode: ${p['payment_method'] ?? 'CASH'} · By: ${p['collected_by'] ?? 'Admin / Office'}',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                    ],
                  ),
                )),
            PaginationBar(
              currentPage: _paymentPage,
              totalItems: total,
              pageSize: _paymentPageSize,
              onPageChange: (p) => setState(() => _paymentPage = p),
              onPageSizeChange: (sz) => setState(() {
                _paymentPageSize = sz;
                _paymentPage = 1;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeChip(String label, dynamic val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        '$label: ${AppDateUtils.formatCurrency(val)}',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _infoCard({
    required String title,
    required String badge,
    required IconData icon,
    required List<(String, String)> rows,
  }) {
    return Container(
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
              Icon(icon, size: 17, color: AppColors.blue600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.blue600.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.blue500),
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          ...rows.map((r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(r.$1, style: TextStyle(fontSize: 12, color: context.textMuted)),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        r.$2,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _tabBtn(String id, String label, IconData icon) {
    final active = _activeSection == id;
    return ElevatedButton.icon(
      onPressed: () => setState(() => _activeSection = id),
      style: ElevatedButton.styleFrom(
        backgroundColor: active ? AppColors.blue600 : context.cardBg,
        foregroundColor: active ? Colors.white : context.textSecondary,
        elevation: 0,
        side: active ? null : BorderSide(color: context.cardBorder),
      ),
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _metricCard(String label, String val, String sub, Color color) {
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
            val,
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

  Widget _heroChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _dateBox(BuildContext context, String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.cardBorder),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.calendar, size: 14, color: context.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              val.isEmpty ? label : AppDateUtils.formatDate(val),
              style: TextStyle(fontSize: 11, color: context.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _dropDec(BuildContext context, String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: context.wellBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.cardBorder),
      ),
    );
  }
}
