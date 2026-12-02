import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// ChitFund Pro Agent Dedicated Day Closing & Physical Cash Handover (`/agent/day-closing`).
class AgentDayClosingScreen extends StatefulWidget {
  const AgentDayClosingScreen({super.key});

  @override
  State<AgentDayClosingScreen> createState() => _AgentDayClosingScreenState();
}

class _AgentDayClosingScreenState extends State<AgentDayClosingScreen> {
  String _workDate = AppDateUtils.getServerYMD();
  bool _loading = true;
  bool _submitting = false;
  bool _submittingAllDays = false;

  Map<String, dynamic>? _data;
  List<dynamic> _unsubmittedDays = [];
  final _notesCtrl = TextEditingController();
  String _error = '';
  String _successMsg = '';
  dynamic _expandedChitId;

  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _fetchDayData(_workDate);
    _unsubSocket = SocketService.instance.subscribe(
      ['day_closing', 'collections'],
      (_) {
        if (mounted) _fetchDayData(_workDate, quiet: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    _notesCtrl.dispose();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _fetchDayData(String date, {bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    setState(() => _error = '');

    try {
      try {
        final unRes = await DioClient.instance.get('/agent/day-unsubmitted');
        if (unRes.data is Map && unRes.data['success'] == true) {
          _unsubmittedDays = (unRes.data['unsubmitted'] as List<dynamic>?) ?? [];
        }
      } catch (_) {}

      try {
        final res = await DioClient.instance.get('/agent/day-preview?date=$date');
        if (res.data is Map && res.data['success'] == true) {
          _data = Map<String, dynamic>.from(res.data['data'] as Map? ?? {});
          final subNotes = _data?['submission']?['agentNotes']?.toString();
          if (subNotes != null && subNotes.isNotEmpty) {
            _notesCtrl.text = subNotes;
          }
          return;
        }
      } catch (_) {
        final subRes = await DioClient.instance.get('/agent/day-submissions?date=$date');
        if (subRes.data is Map &&
            subRes.data['success'] == true &&
            subRes.data['data'] is List &&
            (subRes.data['data'] as List).isNotEmpty) {
          final s = (subRes.data['data'] as List).first as Map<String, dynamic>;
          final details = (s['details'] as Map<String, dynamic>?) ?? {};
          _data = {
            'workDate': date,
            'isSubmitted': true,
            'submission': s,
            'cashCollected': s['cash_collected'],
            'upiCollected': s['upi_collected'],
            'chequeCollected': s['cheque_collected'],
            'totalCollected': s['total_collected'],
            'totalReceipts': s['total_receipts'],
            'totalStopsVisited': s['total_stops_visited'],
            'totalStopsPending': s['total_stops_pending'],
            'chitBreakdown': details['chitBreakdown'] ?? [],
            'graphsAnalyses': details['graphsAnalyses'] ?? {},
          };
          return;
        }
        rethrow;
      }
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Could not load shift records. Please retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _executeSubmitDayWork() async {
    if (_submitting) return;
    final confirmed = await ConfirmModal.show(
      context,
      title: 'Confirm Physical Cash Handover?',
      message:
          'Dispatch shift closing for ${AppDateUtils.formatDate(_workDate)} to the Administrator for physical cash counting and approval?',
      confirmLabel: 'Submit Day Closing',
      variant: ConfirmVariant.warning,
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _submitting = true;
      _error = '';
      _successMsg = '';
    });
    try {
      final res = await DioClient.instance.post('/agent/day-submit', data: {
        'work_date': _workDate,
        'agent_notes': _notesCtrl.text.trim(),
      });
      if (res.data is Map && res.data['success'] == true) {
        final msg = res.data['message']?.toString() ??
            'Day shift for $_workDate submitted successfully for Admin cash counting.';
        setState(() => _successMsg = msg);
        if (mounted) {
          ToastBanner.show(
            context,
            title: 'Day Shift Submitted!',
            message:
                'Day collections & physical cash handover submitted successfully! Forwarded to Admin for cash counting and closing.',
            type: ToastType.success,
          );
        }
        await _fetchDayData(_workDate);
      }
    } catch (err) {
      final errText = FriendlyError.getMessage(
          err, 'Failed to submit day collections handover. Please try again.');
      setState(() => _error = errText);
      if (mounted) {
        ToastBanner.show(context, title: 'Submission Failed', message: errText, type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitAllUnsubmittedDays() async {
    if (_unsubmittedDays.isEmpty || _submittingAllDays) return;
    setState(() {
      _submittingAllDays = true;
      _error = '';
      _successMsg = '';
    });
    try {
      int count = 0;
      for (final item in _unsubmittedDays) {
        final wd = item['work_date']?.toString() ?? '';
        await DioClient.instance.post('/agent/day-submit', data: {
          'work_date': wd,
          'agent_notes':
              'Submitted in batch for ${AppDateUtils.formatDate(wd)}. Separate verified accounting ledger.',
        });
        count++;
      }
      final msg =
          'Successfully submitted $count previous day shifts for Admin verification.';
      setState(() => _successMsg = msg);
      if (mounted) {
        ToastBanner.show(context,
            title: 'All Shifts Submitted!', message: msg, type: ToastType.success);
      }
      await _fetchDayData(_workDate);
    } catch (err) {
      final errText = FriendlyError.getMessage(
          err, 'Failed submitting past shifts. Please retry individually.');
      setState(() => _error = errText);
      if (mounted) {
        ToastBanner.show(
            context, title: 'Batch Submission Failed', message: errText, type: ToastType.error);
      }
    } finally {
      if (mounted) setState(() => _submittingAllDays = false);
    }
  }

  Future<void> _pickDate() async {
    final initial = DateTime.tryParse(_workDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final next = AppDateUtils.ymd(picked);
      setState(() => _workDate = next);
      _fetchDayData(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data ?? {};
    final hasAdditionalWork = data['hasAdditionalWork'] == true;
    final submission = (data['submission'] as Map<String, dynamic>?) ?? {};
    final status = submission['status']?.toString() ?? '';
    final isApproved = !hasAdditionalWork && status == 'APPROVED';
    final isPending = !hasAdditionalWork && status == 'PENDING_APPROVAL';
    final isDiscrepancy = !hasAdditionalWork && status == 'REJECTED_DISCREPANCY';

    final summary = (data['graphsAnalyses'] as Map<String, dynamic>?) ?? {};
    final chitBreakdown =
        ((data['chitBreakdown'] as List<dynamic>?) ?? []).whereType<Map<String, dynamic>>().toList();

    double adminTotalCollected = 0;
    for (final chit in chitBreakdown) {
      final chitAdmin = _toNum(chit['adminCollected']);
      if (chitAdmin > 0) {
        adminTotalCollected += chitAdmin;
      } else {
        final paid = (chit['paidMembers'] as List<dynamic>?) ?? [];
        for (final m in paid) {
          if (m['completedByAdmin'] == true ||
              (m['statusLabel']?.toString().contains('Admin') ?? false)) {
            adminTotalCollected += _toNum(m['adminAmount'] ?? m['amount']);
          }
        }
      }
    }

    final totalCollected = _toNum(data['totalCollected']);
    final agentNormalCollected = _toNum(summary['normalCollected'] ?? totalCollected);
    final agentAdvanceCollected = _toNum(summary['advanceCollected']);

    final paymentSplit = (summary['paymentSplit'] as Map<String, dynamic>?) ?? {};
    final cashAmt = _toNum(paymentSplit['cashAmount'] ?? data['cashCollected']);
    final upiAmt = _toNum(paymentSplit['upiAmount'] ?? data['upiCollected']);
    final cashPct = _toNum(paymentSplit['cashPercent']);
    final upiPct = _toNum(paymentSplit['upiPercent']);

    final stopsVisited = int.tryParse('${data['totalStopsVisited'] ?? 0}') ?? 0;

    return RefreshIndicator(
      onRefresh: () => _fetchDayData(_workDate, quiet: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Header + Date Selector
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [AppColors.amber600, Color(0xFFEA580C)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.banknote, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Day Closing & Handover',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: context.textPrimary)),
                      InkWell(
                        onTap: _pickDate,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(LucideIcons.calendar, size: 13, color: AppColors.blue500),
                            const SizedBox(width: 4),
                            Text(
                              AppDateUtils.formatDate(_workDate),
                              style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.blue500),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _fetchDayData(_workDate),
                  icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
                ),
              ],
            ),
          ),

          if (_unsubmittedDays.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amber600.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.amber500.withOpacity(0.4)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.triangleAlert, size: 18, color: AppColors.amber600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_unsubmittedDays.length} past unsubmitted shift(s) pending closure.',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.amber600),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _submittingAllDays ? null : _submitAllUnsubmittedDays,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.amber600, foregroundColor: Colors.white),
                    child: Text(_submittingAllDays ? 'Sending...' : 'Submit All',
                        style: const TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          ],

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rose600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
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
              ),
              child: Text(_successMsg,
                  style: const TextStyle(color: AppColors.emerald600, fontSize: 12)),
            ),
          ],

          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            if (hasAdditionalWork)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.indigo600.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.indigo500.withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shift #1 Handover Approved · Shift #${data['shiftNumber'] ?? 2} Open',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.indigo500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Shift #1 cash (${AppDateUtils.formatCurrency(data['previouslyApprovedCash'])}) approved. Shift #${data['shiftNumber'] ?? 2} cash to handover: ${AppDateUtils.formatCurrency(data['shiftCashToHandover'] ?? data['cashCollected'])}',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              )
            else if (data['isSubmitted'] == true)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (isApproved
                          ? AppColors.emerald600
                          : isDiscrepancy
                              ? AppColors.rose600
                              : AppColors.amber600)
                      .withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isApproved
                          ? 'Day Shift Approved & Closed by Admin ✓'
                          : isDiscrepancy
                              ? 'Discrepancy Flagged by Admin'
                              : 'Submitted · Awaiting Admin Verification',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: isApproved
                            ? AppColors.emerald600
                            : isDiscrepancy
                                ? AppColors.rose600
                                : AppColors.amber600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isApproved
                          ? 'Verified by ${submission['approvedByName'] ?? 'Administrator'}. Verified Cash: ${AppDateUtils.formatCurrency(submission['verifiedCashAmount'] ?? data['cashCollected'])}.'
                          : isDiscrepancy
                              ? 'Admin Note: ${submission['adminNotes'] ?? 'Cash difference detected.'}'
                              : 'Registered in database. Physically count and hand over cash to the Admin.',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              ),

            // 4 KPI Cards
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: [
                _kpiBox('TOTAL COLLECTED', AppDateUtils.formatCurrency(totalCollected),
                    AppColors.blue600),
                _kpiBox('CASH HANDOVER', AppDateUtils.formatCurrency(cashAmt),
                    AppColors.emerald600),
                _kpiBox('UPI / ONLINE', AppDateUtils.formatCurrency(upiAmt),
                    AppColors.purple500),
                _kpiBox('RECEIPTS RECORDED',
                    '${data['totalReceipts'] ?? 0} receipts · $stopsVisited paid', AppColors.amber600),
              ],
            ),

            const SizedBox(height: 12),
            // Payment Breakdown & Flexible Collection Summary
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Shift Collection Summary',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: context.textPrimary)),
                      Text(
                        AppDateUtils.formatCurrency(agentNormalCollected + agentAdvanceCollected),
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.emerald600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Regular: ${AppDateUtils.formatCurrency(agentNormalCollected)} · Multi-Date / Advance: ${AppDateUtils.formatCurrency(agentAdvanceCollected)}',
                    style: TextStyle(fontSize: 11, color: context.textSecondary),
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Payment Breakdown',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: context.textPrimary)),
                      Text('Cash ${cashPct.toInt()}% / UPI ${upiPct.toInt()}%',
                          style: TextStyle(fontSize: 11, color: context.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 10,
                      child: Row(
                        children: [
                          if (cashAmt > 0 || upiAmt == 0)
                            Expanded(
                              flex: cashAmt <= 0 ? 1 : cashAmt.round().clamp(1, 1000000),
                              child: Container(color: AppColors.amber500),
                            ),
                          if (upiAmt > 0)
                            Expanded(
                              flex: upiAmt.round().clamp(1, 1000000),
                              child: Container(color: AppColors.purple500),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (adminTotalCollected > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.purple600.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.purple500.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.building2, color: AppColors.purple500),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${AppDateUtils.formatCurrency(adminTotalCollected)} Collected by Admin / Head Office Today (excluded from agent handover cash)',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),
            Text(
              'Per-Chit Breakdown (${chitBreakdown.length} Assigned Routes)',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary),
            ),
            const SizedBox(height: 8),
            ...chitBreakdown.map((chit) {
              final gId = chit['groupId'];
              final expanded = _expandedChitId == gId;
              final paid = (chit['paidMembers'] as List<dynamic>?) ?? [];
              final unpaid = (chit['unpaidMembers'] as List<dynamic>?) ?? [];
              final chitAdmin = _toNum(chit['adminCollected']);
              final chitAgent = chit['agentCollected'] != null
                  ? _toNum(chit['agentCollected'])
                  : (_toNum(chit['totalCollected']) - chitAdmin).clamp(0, double.infinity);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => setState(() => _expandedChitId = expanded ? null : gId),
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${chit['groupName']} (${chit['groupCode'] ?? ''})',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: context.textPrimary),
                                  ),
                                  Text(
                                    'Installment ${AppDateUtils.formatCurrency(chit['installmentAmount'])} · ${paid.length} Paid · ${unpaid.length} Due',
                                    style: TextStyle(fontSize: 11, color: context.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  AppDateUtils.formatCurrency(chitAgent),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: AppColors.emerald600),
                                ),
                                if (chitAdmin > 0)
                                  Text(
                                    '+${AppDateUtils.formatCurrency(chitAdmin)} Admin',
                                    style: const TextStyle(
                                        fontSize: 10, color: AppColors.purple500),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                              size: 16,
                              color: context.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (expanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(),
                            Text('Paid Subscribers (${paid.length})',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.emerald600)),
                            const SizedBox(height: 4),
                            ...paid.map((m) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${m['memberName']} (#${m['ticketNumber']})${m['completedByAdmin'] == true ? ' · Paid by Admin' : ''}',
                                          style: TextStyle(fontSize: 11, color: context.textPrimary),
                                        ),
                                      ),
                                      Text(
                                        AppDateUtils.formatCurrency(m['amount']),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: m['completedByAdmin'] == true
                                              ? AppColors.purple500
                                              : AppColors.emerald600,
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                            const SizedBox(height: 8),
                            Text('Pending Subscribers (${unpaid.length})',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.rose600)),
                            const SizedBox(height: 4),
                            ...unpaid.map((m) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${m['memberName']} (#${m['ticketNumber']})',
                                          style: TextStyle(fontSize: 11, color: context.textPrimary),
                                        ),
                                      ),
                                      Text(
                                        AppDateUtils.formatCurrency(m['remainingDue']),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.rose600,
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 12),
            // Handover Submission Form
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Physical Cash Handover & Admin Verification Notes',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Confirm your cash handover details before dispatching to the Administrator.',
                    style: TextStyle(fontSize: 11, color: context.textMuted),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    readOnly: isApproved,
                    decoration: const InputDecoration(
                      labelText: 'Agent Handover Notes',
                      hintText: 'Note cash denomination summary or pending subscriber remarks...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _submitting || isApproved || isPending
                        ? null
                        : _executeSubmitDayWork,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.amber600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: _submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(LucideIcons.send, size: 16),
                    label: Text(
                      isApproved
                          ? 'Shift Approved & Closed'
                          : isPending
                              ? 'Awaiting Admin Counting'
                              : hasAdditionalWork
                                  ? 'Submit Shift #${data['shiftNumber'] ?? 2} Handover'
                                  : 'Submit Day Work & Handover Cash',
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

  Widget _kpiBox(String label, String val, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: context.textMuted)),
          Text(
            val,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
