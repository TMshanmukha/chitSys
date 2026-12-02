import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../shared/chit_completion_modal.dart';
import '../../shared/chit_history_modal.dart';

/// 1:1 parity with ChitGroupsPage in frontend/src/pages/ModulePages.jsx
class ChitGroupsScreen extends StatefulWidget {
  final void Function(String route) onNavigate;

  const ChitGroupsScreen({super.key, required this.onNavigate});

  @override
  State<ChitGroupsScreen> createState() => _ChitGroupsScreenState();
}

class _ChitGroupsScreenState extends State<ChitGroupsScreen> {
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _agents = [];
  List<Map<String, dynamic>> _allMembers = [];
  bool _loading = true;
  String? _error;

  String _viewMode = 'grid'; // grid | table
  String _statusFilter = 'ACTIVE'; // ACTIVE | INACTIVE | ALL
  String _schemeFilter = 'ALL'; // ALL | DAILY_ALL | DAILY_AUC | DAILY_DBL | MONTHLY_AUC
  String _search = '';
  int _page = 1;
  int _pageSize = 6;

  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(
      ['groups', 'agents', 'members', 'collections', 'auctions'],
      (_) => _loadData(silent: true),
    );
  }

  @override
  void dispose() {
    _unsub();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final res = await Future.wait([
        DioClient.instance.get<dynamic>('/admin/groups'),
        DioClient.instance.get<dynamic>('/admin/agents'),
        DioClient.instance.get<dynamic>('/admin/members'),
      ]);
      final gData = res[0].data;
      final aData = res[1].data;
      final mData = res[2].data;
      if (mounted) {
        setState(() {
          _groups = ((gData is Map ? gData['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _agents = ((aData is Map ? aData['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _allMembers = ((mData is Map ? mData['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _error = null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = FriendlyError.getMessage(e, 'Failed to load chit schemes.');
          _loading = false;
        });
      }
    }
  }

  String _generateNextGroupCode(String frequency, String chitType) {
    final isDaily = frequency == 'DAILY';
    final typeCode = chitType == 'DOUBLE_CHIT' ? 'DBL' : 'AUC';
    final prefix = '${isDaily ? 'DLY' : 'MTH'}-$typeCode';
    final used = _groups.map((g) => (g['group_code'] ?? '').toString().trim().toUpperCase()).toSet();
    var num = 101;
    while (used.contains('$prefix-$num')) {
      num++;
    }
    return '$prefix-$num';
  }

  Future<void> _toggleStatus(Map<String, dynamic> group) async {
    final curr = (group['status'] ?? 'ACTIVE').toString().toUpperCase();
    final next = curr == 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
    final confirmed = await ConfirmModal.show(
      context,
      title: next == 'INACTIVE' ? 'Inactivate Chit Scheme?' : 'Reactivate Chit Scheme?',
      message:
          'Are you sure you want to mark "${group['group_name']}" (${group['group_code']}) as $next?',
      confirmLabel: next == 'INACTIVE' ? 'Inactivate Scheme' : 'Reactivate Scheme',
      variant: next == 'INACTIVE' ? ConfirmVariant.warning : ConfirmVariant.primary,
    );
    if (confirmed != true) return;
    try {
      await DioClient.instance.put<dynamic>(
        '/admin/chit-groups/${group['id']}/status',
        data: {'status': next},
      );
      if (mounted) {
        ToastBanner.show(context, title: 'Status Updated', message: 'Scheme marked as $next.');
        _loadData(silent: true);
      }
    } catch (e) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Error',
          message: FriendlyError.getMessage(e),
          type: ToastType.error,
        );
      }
    }
  }

  void _openSchemeWizard([Map<String, dynamic>? editingGroup]) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => SchemeWizardSheet(
        editingGroup: editingGroup,
        allMembers: _allMembers,
        allAgents: _agents,
        generateCode: _generateNextGroupCode,
        onSaved: (msg) {
          ToastBanner.show(context, title: 'Success', message: msg);
          _loadData();
        },
        onQuickMemberCreated: (newMember) {
          if (mounted) {
            setState(() => _allMembers = [newMember, ..._allMembers]);
          }
        },
        onQuickAgentCreated: (newAgent) {
          if (mounted) {
            setState(() => _agents = [newAgent, ..._agents]);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _groups.where((g) {
      final st = (g['status'] ?? 'ACTIVE').toString().toUpperCase();
      if (_statusFilter == 'ACTIVE' && st != 'ACTIVE') return false;
      if (_statusFilter == 'INACTIVE' && st != 'INACTIVE' && st != 'COMPLETED') return false;

      final freq = (g['frequency'] ?? g['collection_frequency'] ?? 'DAILY').toString().toUpperCase();
      final isDaily = freq == 'DAILY' || freq == 'DAILY_ROUTE';
      final cType = (g['chit_type'] ?? 'AUCTION_CHIT').toString().toUpperCase();

      if (_schemeFilter == 'DAILY_ALL' && !isDaily) return false;
      if (_schemeFilter == 'DAILY_AUC' && !(isDaily && cType == 'AUCTION_CHIT')) return false;
      if (_schemeFilter == 'DAILY_DBL' && !(isDaily && cType == 'DOUBLE_CHIT')) return false;
      if (_schemeFilter == 'MONTHLY_AUC' && isDaily) return false;

      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        final loc = (g['location_name'] ?? g['location'] ?? '').toString().toLowerCase();
        return (g['group_name']?.toString().toLowerCase().contains(q) ?? false) ||
            (g['group_code']?.toString().toLowerCase().contains(q) ?? false) ||
            loc.contains(q);
      }
      return true;
    }).toList();

    final paged = filtered.skip((_page - 1) * _pageSize).take(_pageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 96),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: context.cardBorder),
              boxShadow: AppShadows.card(context.isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Schemes',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${_groups.length} total schemes configured',
                            style: TextStyle(fontSize: 12, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      onPressed: () =>
                          setState(() => _viewMode = _viewMode == 'grid' ? 'table' : 'grid'),
                      icon: Icon(
                        _viewMode == 'grid' ? LucideIcons.list : LucideIcons.layoutGrid,
                        size: 18,
                        color: context.textBody,
                      ),
                      tooltip: _viewMode == 'grid' ? 'Compact Table' : 'Cards Grid',
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    ElevatedButton.icon(
                      onPressed: () => _openSchemeWizard(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.blue600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm + 2,
                        ),
                      ),
                      icon: const Icon(LucideIcons.circlePlus, size: 15),
                      label: const Text('New', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    _search = v;
                    _page = 1;
                  }),
                  decoration: InputDecoration(
                    hintText: 'Search scheme name, code or location...',
                    prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                // Status Tabs
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: ['ACTIVE', 'INACTIVE', 'ALL'].map((st) {
                    final sel = _statusFilter == st;
                    return ChoiceChip(
                      label: Text(st),
                      selected: sel,
                      selectedColor: AppColors.indigo600,
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: sel ? Colors.white : context.textBody,
                      ),
                      onSelected: (_) => setState(() {
                        _statusFilter = st;
                        _page = 1;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                // Scheme Type Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: const [
                      MapEntry('ALL', 'All Types'),
                      MapEntry('DAILY_ALL', 'Daily Chits'),
                      MapEntry('DAILY_DBL', 'Daily Double Chit'),
                      MapEntry('DAILY_AUC', 'Daily Auction'),
                      MapEntry('MONTHLY_AUC', 'Monthly Auction'),
                    ].map((entry) {
                      final sel = _schemeFilter == entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(entry.value),
                          selected: sel,
                          selectedColor: AppColors.blue600,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: sel ? Colors.white : context.textSecondary,
                          ),
                          onSelected: (_) => setState(() {
                            _schemeFilter = entry.key;
                            _page = 1;
                          }),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.rose500.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
              ),
              child: Text(_error!, style: const TextStyle(color: AppColors.rose500)),
            )
          else if (paged.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: context.cardBorder),
              ),
              child: Center(
                child: Text(
                  'No chit schemes match your active filters.',
                  style: TextStyle(fontSize: 13, color: context.textSecondary),
                ),
              ),
            )
          else if (_viewMode == 'table')
            Container(
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: context.cardBorder),
                boxShadow: AppShadows.card(context.isDark),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: AppSpacing.lg,
                  columns: const [
                    DataColumn(label: Text('Code')),
                    DataColumn(label: Text('Scheme Name')),
                    DataColumn(label: Text('Pool')),
                    DataColumn(label: Text('Members')),
                    DataColumn(label: Text('Status')),
                    DataColumn(label: Text('Actions')),
                  ],
                  rows: paged.map((g) {
                    final gid = int.tryParse('${g['id']}') ?? 0;
                    final st = (g['status'] ?? 'ACTIVE').toString().toUpperCase();
                    final pool = g['total_pool_amount'] ?? g['total_chit_value'] ?? g['pool_amount'] ?? 0;
                    final enrolled = g['enrolled_members'] ?? g['enrolled_count'] ?? g['members_count'] ?? 0;
                    return DataRow(cells: [
                      DataCell(Text('${g['group_code'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(
                        InkWell(
                          onTap: () => ChitHistoryModal.show(context, groupId: gid, onGroupUpdated: _loadData),
                          child: Text('${g['group_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                      DataCell(Text(AppDateUtils.formatCurrency(pool))),
                      DataCell(Text('$enrolled/${g['total_members_limit'] ?? 20}')),
                      DataCell(Text(st, style: TextStyle(color: st == 'ACTIVE' ? AppColors.emerald500 : AppColors.amber500, fontWeight: FontWeight.w700))),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _openSchemeWizard(g),
                            icon: const Icon(LucideIcons.squarePen, size: 16),
                            tooltip: 'Edit',
                          ),
                          IconButton(
                            onPressed: () => ChitHistoryModal.show(context, groupId: gid, onGroupUpdated: _loadData),
                            icon: const Icon(LucideIcons.eye, size: 16, color: AppColors.indigo500),
                            tooltip: 'Ledger',
                          ),
                        ],
                      )),
                    ]);
                  }).toList(),
                ),
              ),
            )
          else
            ...paged.map((g) {
              final st = (g['status'] ?? 'ACTIVE').toString().toUpperCase();
              final cType = (g['chit_type'] ?? 'AUCTION_CHIT').toString().toUpperCase();
              final freq = (g['frequency'] ?? g['collection_frequency'] ?? 'DAILY').toString().toUpperCase();
              final isDouble = cType == 'DOUBLE_CHIT';
              final accent = isDouble
                  ? AppColors.emerald500
                  : (freq == 'DAILY' ? AppColors.blue500 : AppColors.purple500);
              final gid = int.tryParse('${g['id']}') ?? 0;
              final loc = (g['location_name'] ?? g['location'] ?? '').toString();
              final pool = g['total_pool_amount'] ?? g['total_chit_value'] ?? g['pool_amount'] ?? 0;
              final enrolled = g['enrolled_members'] ?? g['enrolled_count'] ?? g['members_count'] ?? 0;
              final pending = g['total_pending_amount'] ?? g['total_pending_due'] ?? g['pending_amount'] ?? 0;
              final reserved = g['reserved_amount'] ?? g['chit_pool_reserve'] ?? 0;

              return Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: context.cardBorder),
                  boxShadow: AppShadows.card(context.isDark),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => ChitHistoryModal.show(context, groupId: gid, onGroupUpdated: _loadData),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              isDouble ? 'DOUBLE CHIT' : (freq == 'DAILY' ? 'DAILY CHIT' : 'MONTHLY AUCTION'),
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: accent),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: (st == 'ACTIVE' ? AppColors.emerald500 : AppColors.amber500).withOpacity(0.14),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Text(
                              st,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: st == 'ACTIVE' ? AppColors.emerald500 : AppColors.amber500,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            g['group_code']?.toString() ?? '',
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        g['group_name']?.toString() ?? 'Chit Scheme',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary),
                      ),
                      if (loc.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Icon(LucideIcons.mapPin, size: 13, color: context.textMuted),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(loc, style: TextStyle(fontSize: 12, color: context.textSecondary)),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          _MetricPill('Chit Pool', AppDateUtils.formatCurrency(pool)),
                          const SizedBox(width: AppSpacing.sm),
                          _MetricPill('Installment', AppDateUtils.formatCurrency(g['installment_amount'] ?? 0)),
                          const SizedBox(width: AppSpacing.sm),
                          _MetricPill('Subscribers', '$enrolled/${g['total_members_limit'] ?? 20}'),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          _MetricPill(
                            'Total Pending',
                            AppDateUtils.formatCurrency(pending),
                            valueColor: AppColors.rose500,
                          ),
                          if (isDouble || freq == 'DAILY') ...[
                            const SizedBox(width: AppSpacing.sm),
                            _MetricPill(
                              'Reserved Amount',
                              AppDateUtils.formatCurrency(reserved),
                              valueColor: AppColors.amber500,
                            ),
                          ],
                        ],
                      ),
                      const Divider(height: AppSpacing.xl),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => widget.onNavigate('/admin/collections?group_id=$gid'),
                            icon: const Icon(LucideIcons.wallet, size: 13, color: AppColors.emerald500),
                            label: const Text('Collect', style: TextStyle(fontSize: 11.5, color: AppColors.emerald500)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openSchemeWizard(g),
                            icon: Icon(LucideIcons.squarePen, size: 13, color: context.textBody),
                            label: Text('Edit', style: TextStyle(fontSize: 11.5, color: context.textBody)),
                          ),
                          if (st == 'ACTIVE')
                            OutlinedButton.icon(
                              onPressed: () => ChitCompletionModal.show(context, group: g, onCompleted: _loadData),
                              icon: const Icon(LucideIcons.circleCheck, size: 13, color: AppColors.blue500),
                              label: const Text('Complete', style: TextStyle(fontSize: 11.5, color: AppColors.blue500)),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => _toggleStatus(g),
                            icon: Icon(
                              st == 'ACTIVE' ? LucideIcons.powerOff : LucideIcons.power,
                              size: 13,
                              color: st == 'ACTIVE' ? AppColors.amber500 : AppColors.emerald500,
                            ),
                            label: Text(
                              st == 'ACTIVE' ? 'Deactivate' : 'Activate',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: st == 'ACTIVE' ? AppColors.amber500 : AppColors.emerald500,
                              ),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => ChitHistoryModal.show(context, groupId: gid, onGroupUpdated: _loadData),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.indigo600,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Ledger →', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),

          if (filtered.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            PaginationBar(
              currentPage: _page,
              totalItems: filtered.length,
              pageSize: _pageSize,
              pageSizeOptions: const [6, 9, 12, 24],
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
}

class _MetricPill extends StatelessWidget {
  final String label;
  final String val;
  final Color? valueColor;

  const _MetricPill(this.label, this.val, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: context.wellBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: context.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10, color: context.textMuted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                val,
                maxLines: 1,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: valueColor ?? context.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3-Step Create / Edit Scheme Wizard matching ChitGroupsPage in frontend/src/pages/ModulePages.jsx.
class SchemeWizardSheet extends StatefulWidget {
  final Map<String, dynamic>? editingGroup;
  final List<Map<String, dynamic>> allMembers;
  final List<Map<String, dynamic>> allAgents;
  final String Function(String freq, String chitType) generateCode;
  final void Function(String message) onSaved;
  final void Function(Map<String, dynamic> member) onQuickMemberCreated;
  final void Function(Map<String, dynamic> agent) onQuickAgentCreated;

  const SchemeWizardSheet({
    super.key,
    this.editingGroup,
    required this.allMembers,
    required this.allAgents,
    required this.generateCode,
    required this.onSaved,
    required this.onQuickMemberCreated,
    required this.onQuickAgentCreated,
  });

  @override
  State<SchemeWizardSheet> createState() => _SchemeWizardSheetState();
}

class _SchemeWizardSheetState extends State<SchemeWizardSheet> {
  int _step = 1;
  String _frequency = 'DAILY';
  String _chitType = 'DOUBLE_CHIT';

  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _installmentCtrl;
  late final TextEditingController _limitCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _commCtrl;
  late final TextEditingController _maxDiscountCtrl;
  late final TextEditingController _startDateCtrl;

  int? _assignedAgentId;
  String _memberSearch = '';
  final List<int> _selectedMemberIds = [];
  late List<Map<String, dynamic>> _members;
  late List<Map<String, dynamic>> _agents;
  bool _hydratingEdit = false;
  bool _submitting = false;
  String? _error;

  int _parseMemberId(Map<String, dynamic> m) =>
      int.tryParse('${m['id'] ?? m['member_id'] ?? 0}') ?? 0;

  @override
  void initState() {
    super.initState();
    _members = List.of(widget.allMembers);
    _agents = List.of(widget.allAgents);
    final g = widget.editingGroup;

    if (g != null) {
      final f = (g['frequency'] ?? g['collection_frequency'] ?? 'DAILY').toString().toUpperCase();
      _frequency = f.contains('DAILY') ? 'DAILY' : 'MONTHLY';
      _chitType = _frequency == 'DAILY' ? 'DOUBLE_CHIT' : 'AUCTION_CHIT';
      final rawAgentIds = (g['assigned_agent_ids'] ?? '').toString().split(',');
      _assignedAgentId = int.tryParse(rawAgentIds.first.trim());
    }

    _codeCtrl = TextEditingController(
      text: g?['group_code']?.toString() ?? widget.generateCode(_frequency, _chitType),
    );
    _nameCtrl = TextEditingController(text: g?['group_name']?.toString() ?? '');
    _locationCtrl = TextEditingController(
      text: (g?['location_name'] ?? g?['location'] ?? '').toString(),
    );
    _installmentCtrl = TextEditingController(
      text: (g?['installment_amount'] ?? (_frequency == 'DAILY' ? '500' : '25000')).toString(),
    );
    _limitCtrl = TextEditingController(
      text: (g?['total_members_limit'] ?? '20').toString(),
    );
    _durationCtrl = TextEditingController(
      text: (g?['duration_periods'] ?? g?['duration_months'] ?? (_frequency == 'DAILY' ? '50' : '20')).toString(),
    );
    _commCtrl = TextEditingController(
      text: (g?['foreman_commission_percent'] ?? g?['commission_percent'] ?? '5.0').toString(),
    );
    _maxDiscountCtrl = TextEditingController(
      text: (g?['max_bid_percent'] ?? g?['max_bid_discount_percent'] ?? '35.0').toString(),
    );
    _startDateCtrl = TextEditingController(
      text: g?['start_date']?.toString().split('T').first ?? AppDateUtils.getServerYMD(),
    );

    if (g != null && g['id'] != null) {
      _hydrateEditGroup(int.tryParse('${g['id']}') ?? 0);
    }
  }

  Future<void> _hydrateEditGroup(int groupId) async {
    if (groupId <= 0) return;
    setState(() => _hydratingEdit = true);
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/groups/$groupId');
      if (mounted && res.data is Map && res.data['data'] is Map) {
        final d = Map<String, dynamic>.from(res.data['data'] as Map);
        final enrolled = (d['members'] as List?)
                ?.whereType<Map>()
                .map((m) => int.tryParse('${m['member_id'] ?? m['id'] ?? 0}') ?? 0)
                .where((id) => id > 0)
                .toList() ??
            [];
        final agentsList = (d['agents'] as List?)?.whereType<Map>().toList() ?? [];
        final firstAgentId = agentsList.isNotEmpty
            ? int.tryParse('${agentsList.first['agent_id'] ?? agentsList.first['id']}')
            : _assignedAgentId;
        setState(() {
          _selectedMemberIds
            ..clear()
            ..addAll(enrolled);
          if (firstAgentId != null && firstAgentId > 0) {
            _assignedAgentId = firstAgentId;
          }
          _hydratingEdit = false;
        });
      } else if (mounted) {
        setState(() => _hydratingEdit = false);
      }
    } catch (_) {
      if (mounted) setState(() => _hydratingEdit = false);
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _installmentCtrl.dispose();
    _limitCtrl.dispose();
    _durationCtrl.dispose();
    _commCtrl.dispose();
    _maxDiscountCtrl.dispose();
    _startDateCtrl.dispose();
    super.dispose();
  }

  void _setFrequency(String freq) {
    setState(() {
      _frequency = freq;
      _chitType = freq == 'DAILY' ? 'DOUBLE_CHIT' : 'AUCTION_CHIT';
      _error = null;
      if (widget.editingGroup == null) {
        final currInst = double.tryParse(_installmentCtrl.text) ?? 0;
        if (freq == 'DAILY') {
          if (currInst <= 0 || currInst >= 5000) _installmentCtrl.text = '500';
          _durationCtrl.text = '50';
        } else {
          if (currInst < 5000) _installmentCtrl.text = '25000';
          _durationCtrl.text = '20';
        }
        _codeCtrl.text = widget.generateCode(_frequency, _chitType);
      }
    });
  }

  void _handleStep1Next() {
    setState(() => _error = null);
    if (_codeCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Please provide or generate a valid Scheme Code before proceeding.');
      return;
    }
    if (_nameCtrl.text.trim().length < 3) {
      setState(() => _error = 'Please provide a Scheme Name (at least 3 characters) before proceeding.');
      return;
    }
    if (_locationCtrl.text.trim().length < 2) {
      setState(() => _error = 'Please specify the Route Location before proceeding.');
      return;
    }
    if ((double.tryParse(_installmentCtrl.text.trim()) ?? 0) <= 0) {
      setState(() => _error = 'Installment amount must be greater than ₹0.');
      return;
    }
    if ((int.tryParse(_limitCtrl.text.trim()) ?? 0) <= 0) {
      setState(() => _error = 'Subscribers limit must be at least 1.');
      return;
    }
    if ((int.tryParse(_durationCtrl.text.trim()) ?? 0) <= 0) {
      setState(() => _error = 'Duration must be at least 1.');
      return;
    }
    setState(() => _step = 2);
  }

  Future<void> _openQuickMemberDialog() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _QuickAddMemberDialog(),
    );
    if (created != null && mounted) {
      widget.onQuickMemberCreated(created);
      final id = _parseMemberId(created);
      final limit = int.tryParse(_limitCtrl.text.trim()) ?? 20;
      setState(() {
        final exists = _members.any((m) => _parseMemberId(m) == id);
        if (!exists) _members = [created, ..._members];
        if (id > 0 && !_selectedMemberIds.contains(id) && _selectedMemberIds.length < limit) {
          _selectedMemberIds.add(id);
        }
        _error = null;
      });
      ToastBanner.show(
        context,
        title: 'Member Added',
        message: '${created['full_name']} added and selected.',
      );
    }
  }

  Future<void> _openQuickAgentDialog() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _QuickAddAgentDialog(),
    );
    if (created != null && mounted) {
      widget.onQuickAgentCreated(created);
      final aid = int.tryParse('${created['id'] ?? 0}') ?? 0;
      setState(() {
        if (!_agents.any((a) => '${a['id']}' == '$aid')) {
          _agents = [created, ..._agents];
        }
        if (aid > 0) _assignedAgentId = aid;
      });
      ToastBanner.show(
        context,
        title: 'Agent Created',
        message: '${created['full_name']} added and assigned.',
      );
    }
  }

  Future<void> _submitScheme() async {
    setState(() => _error = null);
    final limit = int.tryParse(_limitCtrl.text.trim()) ?? 20;
    if (_selectedMemberIds.length != limit) {
      setState(() {
        _error =
            'Cannot save chit scheme: Scheme requires $limit subscribers, but ${_selectedMemberIds.length} selected.';
      });
      return;
    }

    final inst = double.tryParse(_installmentCtrl.text.trim()) ?? 0;
    final dur = int.tryParse(_durationCtrl.text.trim()) ?? (_frequency == 'DAILY' ? 50 : 20);
    if (inst <= 0 || dur <= 0) {
      setState(() => _error = 'Installment amount and duration must be greater than 0.');
      return;
    }

    final pool = (inst * limit).roundToDouble();
    final isDaily = _frequency == 'DAILY';

    setState(() => _submitting = true);

    final payload = {
      'group_code': _codeCtrl.text.trim().toUpperCase(),
      'group_name': _nameCtrl.text.trim(),
      'location_name': _locationCtrl.text.trim(),
      'frequency': _frequency,
      'route_category': isDaily ? 'DAILY_ROUTE' : 'MONTHLY_ROUTE',
      'chit_type': _chitType,
      'installment_amount': inst,
      'total_members_limit': limit,
      'duration_periods': dur,
      'total_pool_amount': pool,
      'foreman_commission_percent': double.tryParse(_commCtrl.text.trim()) ?? 5.0,
      'max_bid_percent': double.tryParse(_maxDiscountCtrl.text.trim()) ?? 35.0,
      'start_date': _startDateCtrl.text.trim(),
      'assigned_agent_id': _assignedAgentId,
      'member_ids': _selectedMemberIds,
    };

    try {
      final res = widget.editingGroup != null
          ? await DioClient.instance.put<dynamic>(
              '/admin/groups/${widget.editingGroup!['id']}',
              data: payload,
            )
          : await DioClient.instance.post<dynamic>('/admin/groups', data: payload);

      final body = res.data;
      if (body is Map && body['success'] == false) {
        if (mounted) {
          setState(() {
            _error = body['message']?.toString() ?? 'Failed to save chit scheme.';
            _submitting = false;
          });
        }
        return;
      }

      if (mounted) {
        final msg = (body is Map ? body['message']?.toString() : null) ??
            (widget.editingGroup != null
                ? 'Chit scheme updated successfully.'
                : 'Chit group and route stops created successfully with all enrolled subscribers.');
        Navigator.of(context).pop();
        widget.onSaved(msg);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = FriendlyError.getMessage(e, 'Failed to save chit scheme.');
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inst = double.tryParse(_installmentCtrl.text.trim()) ?? 0;
    final limit = int.tryParse(_limitCtrl.text.trim()) ?? 20;
    final dur = int.tryParse(_durationCtrl.text.trim()) ?? (_frequency == 'DAILY' ? 50 : 20);
    final autoPool = (inst * limit).roundToDouble();
    final isMismatch = _selectedMemberIds.length != limit;

    final filteredMembers = _members.where((m) {
      if (_memberSearch.trim().isEmpty) return true;
      final q = _memberSearch.toLowerCase();
      return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (m['phone']?.toString().contains(q) ?? false) ||
          (m['member_code']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final validAgentIds = _agents
        .map((a) => int.tryParse('${a['id']}'))
        .whereType<int>()
        .toSet();
    final dropdownAgentId =
        (_assignedAgentId != null && validAgentIds.contains(_assignedAgentId))
            ? _assignedAgentId
            : null;

    return PopScope(
      canPop: !_submitting,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.92,
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.modal)),
          border: Border.all(color: context.cardBorder),
          boxShadow: AppShadows.modal(context.isDark),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.sm, AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.editingGroup != null ? 'Edit Scheme' : 'New Scheme',
                          maxLines: 1,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Step $_step of 3',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.blue500),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, color: context.textMuted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (_hydratingEdit)
              const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg + MediaQuery.of(context).viewInsets.bottom,
                ),
                children: [
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.circleAlert, size: 16, color: AppColors.rose500),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(_error!, style: const TextStyle(fontSize: 12.5, color: AppColors.rose500, fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (_step == 1) ...[
                    Text('Collection Frequency *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textBody)),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Daily (Double Chit)')),
                            selected: _frequency == 'DAILY',
                            selectedColor: AppColors.blue600,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _frequency == 'DAILY' ? Colors.white : context.textBody,
                            ),
                            onSelected: (_) => _setFrequency('DAILY'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('Monthly (Auction)')),
                            selected: _frequency == 'MONTHLY',
                            selectedColor: AppColors.indigo600,
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _frequency == 'MONTHLY' ? Colors.white : context.textBody,
                            ),
                            onSelected: (_) => _setFrequency('MONTHLY'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codeCtrl,
                            decoration: const InputDecoration(labelText: 'Scheme Code *'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        IconButton(
                          onPressed: () => setState(() => _codeCtrl.text = widget.generateCode(_frequency, _chitType)),
                          icon: const Icon(LucideIcons.refreshCw, size: 18),
                          tooltip: 'Refresh ID',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Scheme Name *',
                        hintText: 'e.g. Market Daily Pool',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _locationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Route Location *',
                        hintText: 'e.g. Main Market Road',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int?>(
                            value: dropdownAgentId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Assigned Agent (Optional)'),
                            items: [
                              const DropdownMenuItem<int?>(value: null, child: Text('Open Pool (All Agents)')),
                              ..._agents.map((a) {
                                final id = int.tryParse('${a['id']}');
                                return DropdownMenuItem<int?>(
                                  value: id,
                                  child: Text('${a['full_name'] ?? 'Agent'}', overflow: TextOverflow.ellipsis),
                                );
                              }),
                            ],
                            onChanged: (v) => setState(() => _assignedAgentId = v),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _openQuickAgentDialog,
                          icon: const Icon(LucideIcons.userPlus, size: 14),
                          label: const Text('Agent', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _installmentCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Installment (₹) *'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: _limitCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Subscribers Limit *'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _durationCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Duration (${_frequency == "DAILY" ? "Days" : "Months"}) *',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: context.wellBg,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(color: context.cardBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Chit Pool', style: TextStyle(fontSize: 10, color: context.textMuted)),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    AppDateUtils.formatCurrency(autoPool),
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.emerald500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Commission (%) *'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: _maxDiscountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Max Bid Discount (%) *'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _startDateCtrl,
                      readOnly: true,
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_startDateCtrl.text) ?? AppDateUtils.getServerDateIST(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _startDateCtrl.text = AppDateUtils.ymd(picked));
                      },
                      decoration: const InputDecoration(
                        labelText: 'Start Date *',
                        suffixIcon: Icon(LucideIcons.calendar, size: 16),
                      ),
                    ),
                  ] else if (_step == 2) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: (!isMismatch ? AppColors.emerald500 : AppColors.amber500).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: (!isMismatch ? AppColors.emerald500 : AppColors.amber500).withOpacity(0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !isMismatch
                                ? 'Capacity Met: ${_selectedMemberIds.length} / $limit Members Selected'
                                : 'Selected ${_selectedMemberIds.length} / $limit Subscribers',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: !isMismatch ? AppColors.emerald600 : AppColors.amber600,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: LinearProgressIndicator(
                              value: limit > 0 ? (_selectedMemberIds.length / limit).clamp(0.0, 1.0) : 0.0,
                              minHeight: 7,
                              backgroundColor: context.cardBg,
                              color: !isMismatch ? AppColors.emerald500 : AppColors.amber500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            textInputAction: TextInputAction.search,
                            onChanged: (v) => setState(() => _memberSearch = v),
                            decoration: const InputDecoration(
                              hintText: 'Search members to enroll...',
                              prefixIcon: Icon(LucideIcons.search, size: 16),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ElevatedButton.icon(
                          onPressed: _openQuickMemberDialog,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emerald600,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.userPlus, size: 14),
                          label: const Text('Quick Add', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _selectedMemberIds.clear();
                              for (final m in _members.take(limit)) {
                                final id = _parseMemberId(m);
                                if (id > 0 && !_selectedMemberIds.contains(id)) {
                                  _selectedMemberIds.add(id);
                                }
                              }
                              if (_selectedMemberIds.length < limit) {
                                _error =
                                    'Auto-selected all ${_selectedMemberIds.length} registered members. Need ${limit - _selectedMemberIds.length} more.';
                              } else {
                                _error = null;
                              }
                            });
                          },
                          child: Text('Auto-Select $limit', style: const TextStyle(fontSize: 11.5)),
                        ),
                        if (_selectedMemberIds.isNotEmpty)
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _selectedMemberIds.clear();
                              _error = null;
                            }),
                            child: const Text('Clear All', style: TextStyle(fontSize: 11.5)),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (filteredMembers.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                        child: Center(
                          child: Text(
                            _members.isEmpty
                                ? 'No members registered yet. Tap Quick Add above.'
                                : 'No members match "$_memberSearch".',
                            style: TextStyle(fontSize: 12.5, color: context.textSecondary),
                          ),
                        ),
                      )
                    else
                      ...filteredMembers.map((m) {
                        final id = _parseMemberId(m);
                        final sel = _selectedMemberIds.contains(id);
                        final ticketIdx = sel ? _selectedMemberIds.indexOf(id) + 1 : null;
                        return Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          decoration: BoxDecoration(
                            color: sel ? AppColors.blue500.withOpacity(0.08) : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: sel ? AppColors.blue500.withOpacity(0.45) : context.cardBorder,
                            ),
                          ),
                          child: CheckboxListTile(
                            dense: true,
                            value: sel,
                            title: Text(
                              m['full_name']?.toString() ?? 'Member',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary),
                            ),
                            subtitle: Text(
                              '${m['phone'] ?? ''}${ticketIdx != null ? ' · Ticket #$ticketIdx' : ''}',
                              style: TextStyle(fontSize: 11.5, color: context.textSecondary),
                            ),
                            onChanged: (checked) {
                              setState(() {
                                _error = null;
                                if (checked == true) {
                                  if (_selectedMemberIds.length >= limit) {
                                    _error = 'Already selected all $limit members.';
                                  } else if (id > 0 && !_selectedMemberIds.contains(id)) {
                                    _selectedMemberIds.add(id);
                                  }
                                } else {
                                  _selectedMemberIds.remove(id);
                                }
                              });
                            },
                          ),
                        );
                      }),
                  ] else ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.md),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: (isMismatch ? AppColors.amber500 : AppColors.emerald500).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: (isMismatch ? AppColors.amber500 : AppColors.emerald500).withOpacity(0.35),
                        ),
                      ),
                      child: Text(
                        isMismatch
                            ? 'Notice: ${_selectedMemberIds.length} of $limit members selected. Go back to Step 2 or adjust limit in Step 1.'
                            : 'Ready: All $limit members verified for Tickets #1 to #$limit.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: isMismatch ? AppColors.amber600 : AppColors.emerald600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: context.wellBg,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: context.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Scheme Summary', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                          const Divider(height: AppSpacing.lg),
                          _summaryRow('Scheme', '${_nameCtrl.text.trim()} (${_codeCtrl.text.trim()})'),
                          _summaryRow('Location', _locationCtrl.text.trim()),
                          _summaryRow('Type', '$_frequency · $_chitType'),
                          _summaryRow('Installment', AppDateUtils.formatCurrency(inst)),
                          _summaryRow('Total Pool', AppDateUtils.formatCurrency(autoPool)),
                          _summaryRow('Duration', '$dur ${_frequency == "DAILY" ? "Days" : "Months"}'),
                          _summaryRow('Members', '${_selectedMemberIds.length} / $limit'),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cardBorder))),
              child: Row(
                children: [
                  if (_step > 1)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting ? null : () => setState(() {
                          _error = null;
                          _step--;
                        }),
                        child: const Text('Back'),
                      ),
                    )
                  else
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _submitting || (_step == 3 && isMismatch)
                          ? null
                          : () {
                              if (_step == 1) {
                                _handleStep1Next();
                              } else if (_step == 2) {
                                setState(() {
                                  _error = null;
                                  _step = 3;
                                });
                              } else {
                                _submitScheme();
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _step == 3 ? AppColors.emerald600 : AppColors.blue600,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(
                        _submitting
                            ? 'Saving...'
                            : (_step == 1
                                ? 'Next: Select Members →'
                                : _step == 2
                                    ? 'Next: Review & Launch →'
                                    : (widget.editingGroup != null ? 'Update Scheme' : 'Create Scheme')),
                        style: const TextStyle(fontWeight: FontWeight.w800),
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

  Widget _summaryRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(fontSize: 12, color: context.textSecondary)),
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Self-contained Quick Add Member Dialog inside Scheme Wizard.
class _QuickAddMemberDialog extends StatefulWidget {
  const _QuickAddMemberDialog();

  @override
  State<_QuickAddMemberDialog> createState() => _QuickAddMemberDialogState();
}

class _QuickAddMemberDialogState extends State<_QuickAddMemberDialog> {
  final _nameC = TextEditingController();
  final _phoneC = TextEditingController();
  final _addrC = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameC.dispose();
    _phoneC.dispose();
    _addrC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameC.text.trim();
    final phone = _phoneC.text.trim();
    final addr = _addrC.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Please enter member full name (min 2 letters).');
      return;
    }
    if (phone.length < 10) {
      setState(() => _error = 'Please enter a valid 10-digit phone number.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.post<dynamic>(
        '/admin/members',
        data: {
          'full_name': name,
          'phone': phone,
          'address': addr,
        },
      );
      final body = res.data;
      if (body is Map && body['success'] == true) {
        final rawData = body['data'];
        final memberMap = rawData is Map
            ? Map<String, dynamic>.from(rawData)
            : <String, dynamic>{
                'id': body['memberId'] ?? body['id'] ?? 0,
                'member_code': body['memberCode'] ?? 'NEW',
                'full_name': name,
                'phone': phone,
                'address': addr,
              };
        if (mounted) Navigator.of(context).pop(memberMap);
      } else {
        setState(() {
          _saving = false;
          _error = (body is Map ? body['message']?.toString() : null) ?? 'Failed to add member.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = FriendlyError.getMessage(e, 'Failed to add member.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        backgroundColor: context.cardBg,
        title: const Text('Quick Add Member', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.rose500.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                  ),
                  child: Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.rose500, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              TextField(
                controller: _nameC,
                decoration: const InputDecoration(labelText: 'Full Name *'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _phoneC,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number (10 digits) *'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _addrC,
                decoration: const InputDecoration(labelText: 'Address / Landmark'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _saving ? null : _submit,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
            child: Text(_saving ? 'Creating...' : 'Create & Select'),
          ),
        ],
      ),
    );
  }
}

/// Self-contained Quick Add Collection Agent Dialog inside Scheme Wizard.
class _QuickAddAgentDialog extends StatefulWidget {
  const _QuickAddAgentDialog();

  @override
  State<_QuickAddAgentDialog> createState() => _QuickAddAgentDialogState();
}

class _QuickAddAgentDialogState extends State<_QuickAddAgentDialog> {
  final _nameC = TextEditingController();
  final _phoneC = TextEditingController();
  final _userC = TextEditingController();
  final _passC = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameC.dispose();
    _phoneC.dispose();
    _userC.dispose();
    _passC.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameC.text.trim();
    final phone = _phoneC.text.trim();
    final username = _userC.text.trim();
    final password = _passC.text;
    if (name.length < 2 || phone.length < 10 || username.length < 3 || password.length < 4) {
      setState(() => _error = 'Enter full name, 10-digit phone, 3+ char username, and 4+ char password.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.post<dynamic>(
        '/admin/agents',
        data: {
          'full_name': name,
          'phone': phone,
          'username': username,
          'password': password,
          'role': 'COLLECTION_AGENT',
          'assigned_business': 'CHITFUND',
        },
      );
      final body = res.data;
      if (body is Map && body['success'] == true) {
        final created = <String, dynamic>{
          'id': body['agentId'] ?? body['userId'] ?? body['id'] ?? 0,
          'full_name': name,
          'phone': phone,
          'username': username,
          'role': 'COLLECTION_AGENT',
        };
        if (mounted) Navigator.of(context).pop(created);
      } else {
        setState(() {
          _saving = false;
          _error = (body is Map ? body['message']?.toString() : null) ?? 'Failed to create agent.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = FriendlyError.getMessage(e, 'Failed to create agent.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        backgroundColor: context.cardBg,
        title: const Text('New Agent', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  decoration: BoxDecoration(
                    color: AppColors.rose500.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                  ),
                  child: Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.rose500, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              TextField(controller: _nameC, decoration: const InputDecoration(labelText: 'Full Name *')),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _phoneC,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number (10 digits) *'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(controller: _userC, decoration: const InputDecoration(labelText: 'Login Username *')),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _passC,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password (min 4 chars) *'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _saving ? null : _submit,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue600, foregroundColor: Colors.white),
            child: Text(_saving ? 'Creating...' : 'Create Agent'),
          ),
        ],
      ),
    );
  }
}
