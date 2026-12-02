import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../../auth/presentation/auth_provider.dart';

/// 1:1 parity with frontend/src/pages/LeaveManagementPage.jsx
/// Supports BOTH Admin (/admin/leaves) & Collection Agent (/agent/leaves)
class LeaveManagementScreen extends ConsumerStatefulWidget {
  final void Function(String route)? onNavigate;
  const LeaveManagementScreen({super.key, this.onNavigate});

  @override
  ConsumerState<LeaveManagementScreen> createState() => _LeaveManagementScreenState();
}

class _LeaveManagementScreenState extends ConsumerState<LeaveManagementScreen> {
  bool _loading = true;
  DateTime _currentMonth = DateTime(
    AppDateUtils.getServerDateIST().year,
    AppDateUtils.getServerDateIST().month,
    1,
  );
  List<Map<String, dynamic>> _leaves = [];
  List<Map<String, dynamic>> _holidays = [];
  List<Map<String, dynamic>> _coverages = [];
  List<Map<String, dynamic>> _staff = [];

  int? _selectedAgentId;
  String _covSearch = '';
  int _covPage = 1;
  int _covPageSize = 5;

  // Agent Request Form
  final _fromCtrl = TextEditingController(text: AppDateUtils.getServerYMD());
  final _toCtrl = TextEditingController(text: AppDateUtils.getServerYMD());
  final _reasonCtrl = TextEditingController();
  bool _submittingLeave = false;

  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(['leaves', 'agents'], (_) => _loadData(silent: true));
  }

  @override
  void dispose() {
    _unsub();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    final user = ref.read(authProvider).user;
    final isAdmin = user?.isAdmin == true;
    final prefix = isAdmin ? '/admin' : '/agent';

    if (!silent && mounted) setState(() => _loading = true);
    try {
      final futures = <Future<dynamic>>[
        DioClient.instance.get<dynamic>('$prefix/leaves'),
        DioClient.instance.get<dynamic>('$prefix/leaves/coverage-history'),
        DioClient.instance.get<dynamic>('$prefix/holidays'),
      ];
      if (isAdmin) {
        futures.add(DioClient.instance.get<dynamic>('/admin/agents', queryParameters: const {'role': 'ALL'}));
      }
      final res = await Future.wait(futures);
      if (mounted) {
        setState(() {
          _leaves = ((res[0].data is Map ? res[0].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _coverages = ((res[1].data is Map ? res[1].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          final hData = res[2].data;
          _holidays = ((hData is Map ? (hData['data']?['holidays'] ?? hData['holidays'] ?? hData['data']) : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          if (isAdmin && res.length > 3) {
            _staff = ((res[3].data is Map ? res[3].data['data'] : null) as List?)
                    ?.whereType<Map>()
                    .map((e) => Map<String, dynamic>.from(e))
                    .toList() ??
                [];
          }
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitAgentLeave() async {
    setState(() => _submittingLeave = true);
    try {
      await DioClient.instance.post<dynamic>(
        '/agent/leaves',
        data: {
          'start_date': _fromCtrl.text,
          'end_date': _toCtrl.text,
          'reason': _reasonCtrl.text.trim(),
        },
      );
      _reasonCtrl.clear();
      if (mounted) {
        ToastBanner.show(context, title: 'Leave Submitted', message: 'Your leave application was sent to Admin.');
        _loadData();
      }
    } catch (e) {
      if (mounted) ToastBanner.show(context, title: 'Error', message: FriendlyError.getMessage(e), type: ToastType.error);
    } finally {
      if (mounted) setState(() => _submittingLeave = false);
    }
  }

  Future<void> _reviewLeave(Map<String, dynamic> leave, String decision, int? coveringAgentId) async {
    try {
      await DioClient.instance.put<dynamic>(
        '/admin/leaves/${leave['id']}/review',
        data: {
          'decision': decision,
          if (coveringAgentId != null) 'assignments': {'all': coveringAgentId},
        },
      );
      if (mounted) {
        ToastBanner.show(context, title: 'Leave $decision', message: 'Coverage updated successfully.');
        _loadData();
      }
    } catch (e) {
      if (mounted) ToastBanner.show(context, title: 'Error', message: FriendlyError.getMessage(e), type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final isAdmin = user?.isAdmin == true;

    final daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final firstWeekday = _currentMonth.weekday % 7; // Sunday = 0
    final holidayMap = <String, String>{};
    for (final h in _holidays) {
      final d = h['holiday_date']?.toString().split('T').first ?? '';
      if (d.isNotEmpty) holidayMap[d] = h['title']?.toString() ?? 'Holiday';
    }

    final filteredCov = _coverages.where((c) {
      if (_covSearch.trim().isEmpty) return true;
      final q = _covSearch.toLowerCase();
      return (c['absent_agent_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (c['covering_agent_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (c['group_name']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();
    final pagedCov = filteredCov.skip((_covPage - 1) * _covPageSize).take(_covPageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Agent Leave & Coverage Calendar', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                const SizedBox(height: 10),
                if (isAdmin && _staff.isNotEmpty)
                  DropdownButtonFormField<int?>(
                    isExpanded: true,
                    value: _selectedAgentId,
                    decoration: const InputDecoration(labelText: 'Filter Agent'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('All Agents')),
                      ..._staff.map((u) => DropdownMenuItem<int?>(value: int.tryParse('${u['id']}'), child: Text('${u['full_name']}'))),
                    ],
                    onChanged: (v) => setState(() => _selectedAgentId = v),
                  ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1)),
                      icon: const Icon(LucideIcons.chevronLeft, size: 18),
                    ),
                    Text(
                      '${_currentMonth.year}-${_currentMonth.month.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1)),
                      icon: const Icon(LucideIcons.chevronRight, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 4, crossAxisSpacing: 4),
                  itemCount: firstWeekday + daysInMonth,
                  itemBuilder: (_, idx) {
                    if (idx < firstWeekday) return const SizedBox.shrink();
                    final day = idx - firstWeekday + 1;
                    final dt = DateTime(_currentMonth.year, _currentMonth.month, day);
                    final ymd = AppDateUtils.ymd(dt);
                    final isTuesday = dt.weekday == DateTime.tuesday;
                    final isDeclared = holidayMap.containsKey(ymd);
                    final matchingLeave = _leaves.where((l) {
                      if (_selectedAgentId != null && int.tryParse('${l['agent_id']}') != _selectedAgentId) return false;
                      final s = l['start_date']?.toString().split('T').first ?? '';
                      final e = l['end_date']?.toString().split('T').first ?? '';
                      return ymd.compareTo(s) >= 0 && ymd.compareTo(e) <= 0;
                    }).firstOrNull;

                    Color bg = context.wellBg;
                    if (matchingLeave != null) {
                      bg = (matchingLeave['status'] == 'APPROVED' ? AppColors.rose500 : AppColors.amber500).withOpacity(0.24);
                    } else if (isDeclared) {
                      bg = AppColors.amber500.withOpacity(0.20);
                    } else if (isTuesday) {
                      bg = AppColors.sky500.withOpacity(0.20);
                    }

                    return Container(
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: ymd == AppDateUtils.getServerYMD() ? AppColors.blue500 : context.cardBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('$day', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary)),
                          if (isDeclared)
                            const Text('🌴', style: TextStyle(fontSize: 8))
                          else if (isTuesday)
                            const Text('🏖️', style: TextStyle(fontSize: 8)),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (!isAdmin)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Request Time Off / Leave', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _fromCtrl,
                          readOnly: true,
                          onTap: () async {
                            final p = await showDatePicker(context: context, initialDate: AppDateUtils.getServerDateIST(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                            if (p != null) setState(() => _fromCtrl.text = AppDateUtils.ymd(p));
                          },
                          decoration: const InputDecoration(labelText: 'From Date *'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _toCtrl,
                          readOnly: true,
                          onTap: () async {
                            final p = await showDatePicker(context: context, initialDate: AppDateUtils.getServerDateIST(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                            if (p != null) setState(() => _toCtrl.text = AppDateUtils.ymd(p));
                          },
                          decoration: const InputDecoration(labelText: 'Through Date *'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: _reasonCtrl, maxLength: 500, decoration: const InputDecoration(labelText: 'Reason / Note (Optional)')),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _submittingLeave ? null : _submitAgentLeave,
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                    icon: const Icon(LucideIcons.send, size: 15),
                    label: Text(_submittingLeave ? 'Submitting...' : 'Submit Leave Request'),
                  ),
                ],
              ),
            )
          else ...[
            // Admin Leave Review Queue
            Text('Leave Requests Queue (${_leaves.length})', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
            const SizedBox(height: 8),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else
              ..._leaves.map((l) {
                int? coverId = int.tryParse('${l['covering_agent_id']}');
                final st = (l['status'] ?? 'PENDING').toString().toUpperCase();
                return StatefulBuilder(
                  builder: (ctx, setRowState) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(l['agent_name']?.toString() ?? 'Agent', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: (st == 'APPROVED' ? AppColors.emerald500 : (st == 'REJECTED' ? AppColors.rose500 : AppColors.amber500)).withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(st, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                            ),
                          ],
                        ),
                        Text('${AppDateUtils.formatDate(l['start_date'])} → ${AppDateUtils.formatDate(l['end_date'])}',
                            style: TextStyle(fontSize: 11, color: context.textSecondary)),
                        if (l['reason'] != null && l['reason'].toString().isNotEmpty)
                          Text('Reason: ${l['reason']}', style: TextStyle(fontSize: 11, color: context.textMuted)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int?>(
                          isExpanded: true,
                          value: coverId,
                          decoration: const InputDecoration(labelText: 'Assign Covering Staff'),
                          items: _staff
                              .where((u) => int.tryParse('${u['id']}') != int.tryParse('${l['agent_id']}'))
                              .map((u) => DropdownMenuItem<int?>(value: int.tryParse('${u['id']}'), child: Text('${u['full_name']}')))
                              .toList(),
                          onChanged: (v) => setRowState(() => coverId = v),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (st != 'REJECTED')
                              TextButton(
                                onPressed: () => _reviewLeave(l, 'REJECTED', null),
                                child: const Text('Reject', style: TextStyle(color: AppColors.rose500)),
                              ),
                            ElevatedButton(
                              onPressed: () => _reviewLeave(l, 'APPROVED', coverId),
                              style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                              child: Text(st == 'APPROVED' ? 'Update Coverage' : 'Approve & Assign'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
          const SizedBox(height: 14),

          // Coverage Task History & Verification Roster
          Text('Coverage Task History & Verification Roster', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
          const SizedBox(height: 8),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _covSearch = v;
              _covPage = 1;
            }),
            decoration: const InputDecoration(hintText: 'Search agent, scheme, date...', prefixIcon: Icon(LucideIcons.search, size: 15)),
          ),
          const SizedBox(height: 8),
          ...pagedCov.map((c) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('For ${c['absent_agent_name'] ?? 'Agent'} · Covered by ${c['covering_agent_name'] ?? 'Staff'}',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                    Text('${c['group_name'] ?? 'Route'} · ${AppDateUtils.formatDate(c['coverage_date'] ?? c['work_date'])}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary)),
                    if (isAdmin && widget.onNavigate != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => widget.onNavigate!('/admin/collections'),
                          child: const Text('Record Collection →', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                  ],
                ),
              )),
          if (filteredCov.isNotEmpty)
            PaginationBar(
              currentPage: _covPage,
              totalItems: filteredCov.length,
              pageSize: _covPageSize,
              pageSizeOptions: const [3, 5, 10, 20],
              onPageChange: (p) => setState(() => _covPage = p),
              onPageSizeChange: (sz) => setState(() {
                _covPageSize = sz;
                _covPage = 1;
              }),
            ),
        ],
      ),
    );
  }
}
