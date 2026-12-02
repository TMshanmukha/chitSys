import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// ChitFund Pro Admin Day Closing Verification & Review Queue (`/admin/day-reviews`).
class AdminDaySubmissionsScreen extends StatefulWidget {
  const AdminDaySubmissionsScreen({super.key});

  @override
  State<AdminDaySubmissionsScreen> createState() =>
      _AdminDaySubmissionsScreenState();
}

class _AdminDaySubmissionsScreenState extends State<AdminDaySubmissionsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  bool _submittingAction = false;
  int? _remindingAgentId;
  String _error = '';
  String _successMsg = '';

  List<dynamic> _submissions = [];
  Map<String, dynamic> _summary = {};
  List<dynamic> _unsubmittedAgents = [];
  List<dynamic> _agentsList = [];
  List<dynamic> _groupsList = [];

  // Filters
  String _statusFilter = 'ALL';
  String _agentFilter = 'ALL';
  String _groupFilter = 'ALL';
  String _dateFilter = '';

  // Expanded shift card & verification form inputs keyed by submission id
  int? _expandedId;
  final Map<int, _VerifyForm> _verifyForms = {};
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
    _unsubSocket = SocketService.instance.subscribe(
      ['day_closing', 'collections'],
      (_) {
        if (mounted) _loadSubmissions(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    for (final form in _verifyForms.values) {
      form.dispose();
    }
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  _VerifyForm _formFor(Map<String, dynamic> sub) {
    final id = int.tryParse(sub['id']?.toString() ?? '0') ?? 0;
    return _verifyForms.putIfAbsent(id, () {
      final verifiedCash = sub['verified_cash_amount'] != null
          ? _toNum(sub['verified_cash_amount'])
          : _toNum(sub['cash_collected']);
      final verifiedUpi = sub['verified_upi_amount'] != null
          ? _toNum(sub['verified_upi_amount'])
          : _toNum(sub['upi_collected']);
      return _VerifyForm(
        cash: verifiedCash,
        upi: verifiedUpi,
        notes: sub['admin_notes']?.toString() ?? '',
      );
    });
  }

  Future<void> _loadSubmissions({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    setState(() => _error = '');

    try {
      final params = <String, dynamic>{};
      if (_statusFilter != 'ALL') params['status'] = _statusFilter;
      if (_agentFilter != 'ALL') params['agentId'] = _agentFilter;
      if (_groupFilter != 'ALL') params['groupId'] = _groupFilter;
      if (_dateFilter.isNotEmpty) params['date'] = _dateFilter;

      final responses = await Future.wait([
        DioClient.instance.get('/admin/day-submissions', queryParameters: params),
        DioClient.instance.get('/admin/agents?role=COLLECTION_AGENT'),
        DioClient.instance.get('/admin/groups'),
      ]);

      final subData = responses[0].data;
      if (subData is Map && subData['success'] == true) {
        final d = subData['data'] as Map<String, dynamic>? ?? {};
        _submissions = (d['submissions'] as List<dynamic>?) ?? [];
        _summary = (d['summary'] as Map<String, dynamic>?) ?? {};
        _unsubmittedAgents = (d['unsubmittedAgents'] as List<dynamic>?) ?? [];
        // Refresh verify forms cache cleanly for current submissions
        for (final raw in _submissions) {
          if (raw is Map<String, dynamic>) {
            _formFor(raw);
          }
        }
      }

      final agData = responses[1].data;
      if (agData is Map) {
        _agentsList = (agData['data'] as List<dynamic>?) ?? [];
      }

      final grData = responses[2].data;
      if (grData is Map) {
        _groupsList = (grData['data'] as List<dynamic>?) ?? [];
      }
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Failed to load agent day submissions.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  Future<void> _handleUnlockSubmission(int id) async {
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Unlock Day Shift?',
      message:
          'Agent will be allowed to record additional collections for this date after unlocking.',
      confirmLabel: 'Unlock Day Shift',
      variant: ConfirmVariant.warning,
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submittingAction = true;
      _error = '';
    });
    try {
      final res = await DioClient.instance.post('/admin/day-submissions/$id/unlock');
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final msg = data['message']?.toString() ??
            'Day shift unlocked. Agent can now record additional collections.';
        setState(() => _successMsg = msg);
        if (mounted) {
          ToastBanner.show(context, title: 'Shift Unlocked', message: msg, type: ToastType.success);
        }
        await _loadSubmissions(isManual: true);
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Failed to unlock submission.'));
    } finally {
      if (mounted) setState(() => _submittingAction = false);
    }
  }

  Future<void> _handleRemindAgent(int agentId, String? workDate) async {
    setState(() => _remindingAgentId = agentId);
    try {
      final res = await DioClient.instance.post(
        '/admin/day-submissions/remind',
        data: {'agentId': agentId, 'workDate': workDate},
      );
      if (res.data is Map && res.data['success'] == true) {
        final msg = res.data['message']?.toString() ?? 'Reminder sent to agent successfully.';
        setState(() => _successMsg = msg);
        if (mounted) {
          ToastBanner.show(context, title: 'Reminder Sent', message: msg, type: ToastType.success);
        }
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Could not send reminder.'));
    } finally {
      if (mounted) setState(() => _remindingAgentId = null);
    }
  }

  Future<void> _handleAction(Map<String, dynamic> sub, String actionStatus) async {
    final form = _formFor(sub);
    final agentName = sub['agent_name']?.toString() ?? 'Agent';
    final workDate = AppDateUtils.formatDate(sub['work_date']);
    final cashVal = double.tryParse(form.cashCtrl.text.trim()) ?? _toNum(sub['cash_collected']);
    final upiVal = double.tryParse(form.upiCtrl.text.trim()) ?? _toNum(sub['upi_collected']);
    final notesVal = form.notesCtrl.text.trim();

    final isApprove = actionStatus == 'APPROVED';
    final confirmMsg = isApprove
        ? 'Approve and close day shift for $agentName on $workDate?\n\n'
            'Verified Cash Count: ${AppDateUtils.formatCurrency(cashVal)}\n'
            'Verified UPI: ${AppDateUtils.formatCurrency(upiVal)}'
        : 'Flag cash discrepancy for $agentName?\n\nDiscrepancy Note: ${notesVal.isEmpty ? 'No note' : notesVal}';

    final confirmed = await ConfirmModal.show(
      context,
      title: isApprove ? 'Approve & Close Shift?' : 'Flag Cash Discrepancy?',
      message: confirmMsg,
      confirmLabel: isApprove ? 'Approve & Close Shift' : 'Flag Discrepancy',
      variant: isApprove ? ConfirmVariant.success : ConfirmVariant.danger,
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submittingAction = true;
      _error = '';
      _successMsg = '';
    });

    try {
      final res = await DioClient.instance.post(
        '/admin/day-submissions/${sub['id']}/approve',
        data: {
          'status': actionStatus,
          'verified_cash_amount': cashVal,
          'verified_upi_amount': upiVal,
          'admin_notes': notesVal,
        },
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final toastMsg = isApprove
            ? 'Day shift for $agentName verified and closed successfully.'
            : 'Cash discrepancy flagged for $agentName. Status recorded.';
        setState(() {
          _successMsg = data['message']?.toString() ??
              'Day submission ${actionStatus.toLowerCase()} successfully.';
        });
        if (mounted) {
          ToastBanner.show(
            context,
            title: isApprove ? 'Shift Approved & Closed' : 'Cash Discrepancy Flagged',
            message: toastMsg,
            type: isApprove ? ToastType.success : ToastType.error,
          );
        }
        await _loadSubmissions(isManual: true);
      }
    } catch (err) {
      final errText = FriendlyError.getMessage(err, 'Failed to update day submission.');
      setState(() => _error = errText);
      if (mounted) {
        ToastBanner.show(context, title: 'Action Failed', message: errText, type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _submittingAction = false);
    }
  }

  void _resetFilters() {
    setState(() {
      _statusFilter = 'ALL';
      _agentFilter = 'ALL';
      _groupFilter = 'ALL';
      _dateFilter = '';
    });
    _loadSubmissions();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _dateFilter.isNotEmpty
        ? (DateTime.tryParse(_dateFilter) ?? now)
        : now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _dateFilter = AppDateUtils.ymd(picked));
      _loadSubmissions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return RefreshIndicator(
      onRefresh: () => _loadSubmissions(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.amber600, AppColors.amber500],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.clipboardCheck, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Day Closing Verification & Audit',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Verify field agent physical cash counts, match UPI credits, and lock shifts',
                        style: TextStyle(fontSize: 12, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _refreshing ? null : () => _loadSubmissions(isManual: true),
                  icon: _refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
                  tooltip: 'Refresh queue',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Filters Card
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
                    Icon(LucideIcons.filter, size: 14, color: context.textMuted),
                    const SizedBox(width: 6),
                    Text(
                      'FILTER SUBMISSIONS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: context.textMuted,
                      ),
                    ),
                    const Spacer(),
                    if (_statusFilter != 'ALL' ||
                        _agentFilter != 'ALL' ||
                        _groupFilter != 'ALL' ||
                        _dateFilter.isNotEmpty)
                      TextButton.icon(
                        onPressed: _resetFilters,
                        icon: const Icon(LucideIcons.rotateCcw, size: 13),
                        label: const Text('Reset Filters', style: TextStyle(fontSize: 11)),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                // Status Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ('ALL', 'All Shifts'),
                      ('PENDING_APPROVAL', 'Pending Approval'),
                      ('APPROVED', 'Approved & Closed'),
                      ('REJECTED_DISCREPANCY', 'Discrepancies'),
                    ].map((opt) {
                      final active = _statusFilter == opt.$1;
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
                          selectedColor: AppColors.amber600,
                          backgroundColor: context.wellBg,
                          onSelected: (_) {
                            setState(() => _statusFilter = opt.$1);
                            _loadSubmissions();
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
                      child: DropdownButtonFormField<String>(
                        value: _agentFilter,
                        isExpanded: true,
                        decoration: _compactDec(context, 'Field Agent'),
                        items: [
                          const DropdownMenuItem(value: 'ALL', child: Text('All Field Agents')),
                          ..._agentsList.map((a) {
                            final m = a as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: m['id'].toString(),
                              child: Text(
                                '${m['full_name'] ?? m['username']}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _agentFilter = v);
                          _loadSubmissions();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _groupFilter,
                        isExpanded: true,
                        decoration: _compactDec(context, 'Chit Scheme'),
                        items: [
                          const DropdownMenuItem(value: 'ALL', child: Text('All Chit Schemes')),
                          ..._groupsList.map((g) {
                            final m = g as Map<String, dynamic>;
                            return DropdownMenuItem(
                              value: m['id'].toString(),
                              child: Text(
                                '${m['group_name'] ?? ''}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _groupFilter = v);
                          _loadSubmissions();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: context.wellBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.calendar, size: 15, color: context.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _dateFilter.isEmpty
                                ? 'Filter by Shift Date (All Dates)'
                                : 'Shift Date: ${AppDateUtils.formatDate(_dateFilter)}',
                            style: TextStyle(fontSize: 12, color: context.textPrimary),
                          ),
                        ),
                        if (_dateFilter.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              setState(() => _dateFilter = '');
                              _loadSubmissions();
                            },
                            child: Icon(LucideIcons.x, size: 15, color: context.textMuted),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_unsubmittedAgents.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF231317) : const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.rose500.withOpacity(0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.triangleAlert, size: 16, color: AppColors.rose600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Unsubmitted Field Agents Today (${_unsubmittedAgents.length})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.rose600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _unsubmittedAgents.map((raw) {
                      final ag = raw as Map<String, dynamic>;
                      final agId = int.tryParse(ag['id']?.toString() ?? '0') ?? 0;
                      final busy = _remindingAgentId == agId;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.cardBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              ag['full_name']?.toString() ?? 'Agent',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: context.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: busy ? null : () => _handleRemindAgent(agId, _dateFilter.isNotEmpty ? _dateFilter : null),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.rose600,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: busy
                                    ? const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Send Reminder',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            _alertBanner(
              text: _error,
              isError: true,
              onClose: () => setState(() => _error = ''),
            ),
          ],
          if (_successMsg.isNotEmpty) ...[
            const SizedBox(height: 12),
            _alertBanner(
              text: _successMsg,
              isError: false,
              onClose: () => setState(() => _successMsg = ''),
            ),
          ],

          const SizedBox(height: 12),
          // 4 KPI Cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              _kpiCard(
                context,
                label: 'PENDING APPROVALS',
                value: '${_summary['pendingCount'] ?? 0} Shifts',
                sub: 'Awaiting physical cash counting',
                accent: AppColors.amber600,
                icon: LucideIcons.clock,
              ),
              _kpiCard(
                context,
                label: 'CASH TO COUNT',
                value: AppDateUtils.formatCurrency(_summary['pendingTotalCash']),
                sub: 'Physical banknotes from pending shifts',
                accent: AppColors.emerald600,
                icon: LucideIcons.wallet,
              ),
              _kpiCard(
                context,
                label: 'PENDING UPI',
                value: AppDateUtils.formatCurrency(_summary['pendingTotalUpi']),
                sub: 'Credited direct to bank',
                accent: AppColors.purple600,
                icon: LucideIcons.creditCard,
              ),
              _kpiCard(
                context,
                label: 'APPROVED CLOSED',
                value: '${_summary['approvedCount'] ?? 0} Shifts',
                sub: '${AppDateUtils.formatCurrency(_summary['approvedTotalAmount'])} closed',
                accent: AppColors.blue600,
                icon: LucideIcons.shieldCheck,
              ),
            ],
          ),

          const SizedBox(height: 14),
          if (_loading)
            Container(
              padding: const EdgeInsets.all(36),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Loading agent day submissions from database...',
                      style: TextStyle(fontSize: 12)),
                ],
              ),
            )
          else if (_submissions.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Center(
                child: Text(
                  'No agent day submissions found matching the selected filters.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: context.textMuted),
                ),
              ),
            )
          else
            ..._submissions.map((raw) => _buildSubmissionCard(raw as Map<String, dynamic>)),
        ],
      ),
    );
  }

  Widget _buildSubmissionCard(Map<String, dynamic> sub) {
    final id = int.tryParse(sub['id']?.toString() ?? '0') ?? 0;
    final isExpanded = _expandedId == id;
    final details = (sub['details'] as Map<String, dynamic>?) ?? {};
    final status = sub['status']?.toString() ?? 'PENDING_APPROVAL';
    final isPending = status == 'PENDING_APPROVAL';
    final isApproved = status == 'APPROVED';
    final isDiscrepancy = status == 'REJECTED_DISCREPANCY';
    final form = _formFor(sub);

    final shiftNum = details['shiftNumber'] ?? (details['isAdditionalShift'] == true ? 2 : 1);
    final graphs = (details['summary'] as Map<String, dynamic>?) ?? {};
    final chits = (details['chits'] as List<dynamic>?) ?? [];

    final prevApprovedCash = _toNum(graphs['previouslyApprovedCash']);
    final isAdditional = details['isAdditionalShift'] == true || prevApprovedCash > 0 || (int.tryParse('$shiftNum') ?? 1) > 1;
    final totalCombinedCash = prevApprovedCash + _toNum(sub['cash_collected']);

    final adminPaidTotalStops = chits.fold<int>(0, (acc, c) {
      final paid = (c['paidMembers'] as List<dynamic>?) ?? [];
      return acc + paid.where((m) => m['isAdminPaid'] == true).length;
    });
    final totalStopsVisited = int.tryParse(sub['total_stops_visited']?.toString() ?? '0') ?? 0;
    final agentStopsVisited = (totalStopsVisited - adminPaidTotalStops).clamp(0, totalStopsVisited);

    final normalCollected = graphs['totalNormalCollected'] != null
        ? _toNum(graphs['totalNormalCollected'])
        : (_toNum(sub['total_collected']) - _toNum(graphs['totalAdvanceCollected']));

    final Color badgeColor = isApproved
        ? AppColors.emerald600
        : isDiscrepancy
            ? AppColors.rose600
            : AppColors.amber600;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isPending ? AppColors.amber500.withOpacity(0.45) : context.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expandedId = isExpanded ? null : id),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: badgeColor.withOpacity(0.14),
                        child: Text(
                          (sub['agent_name']?.toString() ?? 'A').isNotEmpty
                              ? sub['agent_name'].toString()[0].toUpperCase()
                              : 'A',
                          style: TextStyle(fontWeight: FontWeight.w800, color: badgeColor),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  sub['agent_name']?.toString() ?? 'Agent',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: context.textPrimary,
                                  ),
                                ),
                                Text(
                                  '(@${sub['agent_username'] ?? ''})',
                                  style: TextStyle(fontSize: 11, color: context.textMuted),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    status.replaceAll('_', ' '),
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: badgeColor,
                                    ),
                                  ),
                                ),
                                if (isAdditional)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.indigo600.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Shift #$shiftNum',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.indigo500,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Shift Date: ${AppDateUtils.formatDate(sub['work_date'])} · '
                              'Submitted: ${sub['submitted_at'] != null ? AppDateUtils.formatDateTime(sub['submitted_at']) : 'N/A'}',
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        isExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 18,
                        color: context.textMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Compact Cash / UPI / Total Row
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: context.wellBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _miniAmt(context, 'Cash', _toNum(sub['cash_collected']), AppColors.emerald600),
                        ),
                        Expanded(
                          child: _miniAmt(context, 'UPI', _toNum(sub['upi_collected']), AppColors.purple600),
                        ),
                        Expanded(
                          child: _miniAmt(context, 'Total', _toNum(sub['total_collected']), AppColors.blue600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        "Today's Collection: ${AppDateUtils.formatCurrency(normalCollected)}",
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emerald600,
                        ),
                      ),
                      if (_toNum(graphs['totalAdvanceCollected']) > 0)
                        Text(
                          '+ ${AppDateUtils.formatCurrency(graphs['totalAdvanceCollected'])} Adv',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.teal600,
                          ),
                        ),
                      Text(
                        '$agentStopsVisited Visited · ${sub['total_stops_pending'] ?? 0} Pending · ${sub['total_receipts'] ?? 0} receipts',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.wellBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AGENT NOTES',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: context.textMuted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          (sub['agent_notes']?.toString().isNotEmpty ?? false)
                              ? sub['agent_notes'].toString()
                              : 'No notes submitted by agent.',
                          style: TextStyle(fontSize: 12, color: context.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  if (chits.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'SCHEME BREAKDOWN (${chits.length})',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: context.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...chits.map((rawChit) {
                      final chit = rawChit as Map<String, dynamic>;
                      final paidMembers = (chit['paidMembers'] as List<dynamic>?) ?? [];
                      final unpaidMembers = (chit['unpaidMembers'] as List<dynamic>?) ?? [];
                      final adminMembers = paidMembers.where((m) => m['isAdminPaid'] == true).toList();
                      final agentPaidCount = paidMembers.length - adminMembers.length;
                      final adminAmt = chit['adminCollected'] != null
                          ? _toNum(chit['adminCollected'])
                          : adminMembers.fold<double>(
                              0,
                              (s, m) => s + _toNum(m['adminAmount'] ?? m['amount']),
                            );
                      final adminUpi = adminMembers
                          .where((m) => (m['paymentMethod']?.toString() ?? '').toUpperCase() != 'CASH')
                          .fold<double>(0, (s, m) => s + _toNum(m['adminAmount'] ?? m['amount']));
                      final adminCash = adminMembers
                          .where((m) => (m['paymentMethod']?.toString() ?? '').toUpperCase() == 'CASH')
                          .fold<double>(0, (s, m) => s + _toNum(m['adminAmount'] ?? m['amount']));
                      final agentUpi = chit['agentUpiCollected'] != null
                          ? _toNum(chit['agentUpiCollected'])
                          : (_toNum(chit['upiCollected']) - adminUpi).clamp(0, double.infinity);
                      final agentCash = chit['agentCashCollected'] != null
                          ? _toNum(chit['agentCashCollected'])
                          : (_toNum(chit['cashCollected']) - adminCash).clamp(0, double.infinity);
                      final agentColl = chit['agentCollected'] != null
                          ? _toNum(chit['agentCollected'])
                          : (agentCash + agentUpi);

                      final advMembers = paidMembers
                          .where((m) => _toNum(m['advanceAmount']) > 0)
                          .toList();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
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
                                    '${chit['groupName']} (${chit['groupCode'] ?? ''})',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: context.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  AppDateUtils.formatCurrency(agentColl),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: AppColors.emerald600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 12,
                              runSpacing: 2,
                              children: [
                                Text('Agent Cash: ${AppDateUtils.formatCurrency(agentCash)}',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary)),
                                Text('UPI: ${AppDateUtils.formatCurrency(agentUpi)}',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary)),
                                Text('Dues: ${AppDateUtils.formatCurrency(chit['pendingAmount'])}',
                                    style: TextStyle(fontSize: 11, color: context.textSecondary)),
                              ],
                            ),
                            if (_toNum(chit['advanceCollection']) > 0) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.teal600.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '⚡ Advance / Multi-Date Collected: ${AppDateUtils.formatCurrency(chit['advanceCollection'])}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.teal600,
                                  ),
                                ),
                              ),
                            ],
                            if (adminAmt > 0) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.purple600.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '⚡ Paid by Admin, not by Agent: ${AppDateUtils.formatCurrency(adminAmt)}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.purple500,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 5),
                            Text(
                              'Paid members: $agentPaidCount by Agent'
                              '${adminMembers.isNotEmpty ? ' (+ ${adminMembers.length} paid to Admin)' : ''}'
                              ' · Pending: ${unpaidMembers.length}',
                              style: TextStyle(fontSize: 11, color: context.textMuted),
                            ),
                            if (advMembers.isNotEmpty) ...[
                              const Divider(height: 14),
                              const Text(
                                'SUBSCRIBERS WITH ADVANCE:',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.amber600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              ...advMembers.map((m) => Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${m['memberName']} (#${m['ticketNumber']})',
                                            style: TextStyle(fontSize: 11, color: context.textPrimary),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          '${AppDateUtils.formatCurrency(m['amount'])} (${AppDateUtils.formatCurrency(m['advanceAmount'])} Adv)',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.amber600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],

                  const SizedBox(height: 8),
                  // Verification / Approved Box
                  if (isApproved)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.emerald600.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.emerald500.withOpacity(0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(LucideIcons.check, size: 18, color: AppColors.emerald600),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Day Shift Formally Approved & Closed',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: context.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '(Closed by ${sub['approved_by_name'] ?? 'Admin'}${sub['approved_at'] != null ? ' on ${AppDateUtils.formatDateTime(sub['approved_at'])}' : ''})',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 12,
                            children: [
                              Text(
                                'Verified Cash: ${AppDateUtils.formatCurrency(sub['verified_cash_amount'] ?? sub['cash_collected'])}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.emerald600,
                                ),
                              ),
                              Text(
                                'Verified UPI: ${AppDateUtils.formatCurrency(sub['verified_upi_amount'] ?? sub['upi_collected'])}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.purple500,
                                ),
                              ),
                            ],
                          ),
                          if ((sub['admin_notes']?.toString().isNotEmpty ?? false)) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Admin Note: "${sub['admin_notes']}"',
                              style: TextStyle(
                                fontSize: 11,
                                fontStyle: FontStyle.italic,
                                color: context.textMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _submittingAction ? null : () => _handleUnlockSubmission(id),
                            icon: const Icon(LucideIcons.lockOpen, size: 14),
                            label: const Text('Unlock Day Shift'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.amber600,
                              side: const BorderSide(color: AppColors.amber500),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.amber600.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.amber500.withOpacity(0.4)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Shift #$shiftNum Handover Verification',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: context.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (isAdditional && prevApprovedCash > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: context.cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.indigo500.withOpacity(0.3)),
                              ),
                              child: Column(
                                children: [
                                  _rowKV('Shift #1 Approved Cash:', AppDateUtils.formatCurrency(prevApprovedCash)),
                                  const SizedBox(height: 4),
                                  _rowKV('Shift #$shiftNum Cash to Count:', AppDateUtils.formatCurrency(sub['cash_collected'])),
                                  const Divider(height: 12),
                                  _rowKV('Total Combined Day Cash:', AppDateUtils.formatCurrency(totalCombinedCash), bold: true),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: form.cashCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                  decoration: _compactDec(context, 'Counted Cash (₹) *').copyWith(
                                    helperText: 'Reported: ${AppDateUtils.formatCurrency(sub['cash_collected'])}',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: form.upiCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                  decoration: _compactDec(context, 'Verified UPI (₹) *').copyWith(
                                    helperText: 'Match: ${AppDateUtils.formatCurrency(sub['upi_collected'])}',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: form.notesCtrl,
                            decoration: _compactDec(
                              context,
                              'Admin Verification Notes (Optional / Required if Discrepancy)',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _submittingAction
                                      ? null
                                      : () => _handleAction(sub, 'REJECTED_DISCREPANCY'),
                                  icon: const Icon(LucideIcons.triangleAlert, size: 14),
                                  label: const Text('Flag Discrepancy', style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.rose600,
                                    side: const BorderSide(color: AppColors.rose500),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _submittingAction
                                      ? null
                                      : () => _handleAction(sub, 'APPROVED'),
                                  icon: const Icon(LucideIcons.check, size: 14),
                                  label: const Text('Approve & Close', style: TextStyle(fontSize: 12)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.emerald600,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _rowKV(String k, String v, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            k,
            style: TextStyle(
              fontSize: 11,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: context.textSecondary,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: bold ? 13 : 11,
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _miniAmt(BuildContext context, String label, double amount, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
        Text(
          AppDateUtils.formatCurrency(amount),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  InputDecoration _compactDec(BuildContext context, String label) {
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

  Widget _kpiCard(
    BuildContext context, {
    required String label,
    required String value,
    required String sub,
    required Color accent,
    required IconData icon,
  }) {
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
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: context.textMuted,
                    letterSpacing: 0.4,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 15, color: accent),
            ],
          ),
          Text(
            value,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: accent),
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

  Widget _alertBanner({
    required String text,
    required bool isError,
    required VoidCallback onClose,
  }) {
    final c = isError ? AppColors.rose600 : AppColors.emerald600;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Icon(isError ? LucideIcons.circleAlert : LucideIcons.circleCheck, size: 16, color: c),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(LucideIcons.x, size: 14, color: c),
            constraints: const BoxConstraints(),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }
}

class _VerifyForm {
  final TextEditingController cashCtrl;
  final TextEditingController upiCtrl;
  final TextEditingController notesCtrl;

  _VerifyForm({required double cash, required double upi, required String notes})
      : cashCtrl = TextEditingController(text: cash.toStringAsFixed(cash % 1 == 0 ? 0 : 2)),
        upiCtrl = TextEditingController(text: upi.toStringAsFixed(upi % 1 == 0 ? 0 : 2)),
        notesCtrl = TextEditingController(text: notes);

  void dispose() {
    cashCtrl.dispose();
    upiCtrl.dispose();
    notesCtrl.dispose();
  }
}
