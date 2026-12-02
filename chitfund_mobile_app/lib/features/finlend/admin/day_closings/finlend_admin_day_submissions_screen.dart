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

/// FinLend Pro Admin Day Submissions Queue (`/interest/day-closings` & `/interest/more/day-reviews`).
class FinLendAdminDaySubmissionsScreen extends StatefulWidget {
  final VoidCallback onBack;

  const FinLendAdminDaySubmissionsScreen({super.key, required this.onBack});

  @override
  State<FinLendAdminDaySubmissionsScreen> createState() =>
      _FinLendAdminDaySubmissionsScreenState();
}

class _FinLendAdminDaySubmissionsScreenState
    extends State<FinLendAdminDaySubmissionsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _submissions = [];
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _agentsList = [];

  String _statusFilter = 'ALL'; // ALL | PENDING_APPROVAL | APPROVED | REJECTED
  String _agentFilter = 'ALL';
  final String _dateFilter = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadSubmissions();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:day-submissions'],
      (_) {
        if (mounted) _loadSubmissions(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  Future<void> _loadSubmissions({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      String url = '/interest/day-submissions?status=$_statusFilter';
      if (_dateFilter.isNotEmpty) url += '&date=$_dateFilter';
      if (_agentFilter != 'ALL') url += '&agentId=$_agentFilter';

      final res = await DioClient.instance.get(url);
      if (res.data is Map && res.data['success'] == true) {
        _submissions = ((res.data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        if (res.data['summary'] is Map) {
          _summary = Map<String, dynamic>.from(res.data['summary'] as Map);
        }
      }
      if (_agentsList.isEmpty) {
        final uRes = await DioClient.instance.get('/interest/users?role=AGENT');
        if (uRes.data is Map && uRes.data['success'] == true) {
          _agentsList = ((uRes.data['data'] as List<dynamic>?) ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
        }
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Load Error',
          message: FriendlyError.getMessage(err, 'Failed to load agent day submissions.'),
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

  Future<void> _openApproveModal(Map<String, dynamic> sub) async {
    final cashCtrl = TextEditingController(text: '${sub['cash_collected'] ?? 0}');
    final upiCtrl = TextEditingController(text: '${sub['upi_collected'] ?? 0}');
    final notesCtrl = TextEditingController();
    bool busy = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return PopScope(
            canPop: !busy,
            child: Container(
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
                        Expanded(
                          child: Text('Approve Shift · ${sub['agent_name']}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15, color: ctx.textPrimary)),
                        ),
                        IconButton(
                          onPressed: busy ? null : () => Navigator.pop(ctx),
                          icon: Icon(LucideIcons.x, color: ctx.textMuted),
                        ),
                      ],
                    ),
                    if (formErr != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.rose500.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                        ),
                        child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: cashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Verified Cash (₹) *'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: upiCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Verified UPI (₹) *'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Admin Notes (Optional)'),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: busy
                          ? null
                          : () async {
                              setModalState(() {
                                busy = true;
                                formErr = null;
                              });
                              try {
                                final res = await DioClient.instance.post(
                                  '/interest/day-submissions/${sub['id']}/approve',
                                  data: {
                                    'verified_cash': cashCtrl.text.trim(),
                                    'verified_upi': upiCtrl.text.trim(),
                                    'admin_notes': notesCtrl.text.trim(),
                                  },
                                );
                                if (res.data is Map && res.data['success'] == true) {
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ToastBanner.show(
                                      context,
                                      title: 'Approved',
                                      message:
                                          '✓ Cash handover of ${AppDateUtils.formatCurrency(cashCtrl.text)} approved for ${sub['agent_name']}!',
                                      type: ToastType.success,
                                    );
                                    _loadSubmissions(isManual: true);
                                  }
                                } else {
                                  setModalState(() {
                                    busy = false;
                                    formErr = (res.data is Map ? res.data['message']?.toString() : null) ?? 'Failed to approve submission.';
                                  });
                                }
                              } catch (e) {
                                final msg = FriendlyError.getMessage(e, 'Failed to approve submission.');
                                setModalState(() {
                                  busy = false;
                                  formErr = msg;
                                });
                                if (mounted) {
                                  ToastBanner.show(
                                    context,
                                    title: 'Error',
                                    message: msg,
                                    type: ToastType.error,
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald600,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(busy ? 'Approving...' : 'Approve Cash Handover'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    cashCtrl.dispose();
    upiCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _openRejectModal(Map<String, dynamic> sub) async {
    final reasonCtrl = TextEditingController();
    bool busy = false;
    String? formErr;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            backgroundColor: ctx.cardBg,
            title: const Text('Report Issue / Return',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (formErr != null) ...[
                  Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Discrepancy Reason *'),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (reasonCtrl.text.trim().isEmpty) {
                          setDialogState(() => formErr = 'Please enter a discrepancy reason.');
                          return;
                        }
                        setDialogState(() {
                          busy = true;
                          formErr = null;
                        });
                        try {
                          await DioClient.instance.post(
                            '/interest/day-submissions/${sub['id']}/reject',
                            data: {
                              'admin_notes': reasonCtrl.text.trim(),
                            },
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ToastBanner.show(
                              context,
                              title: 'Returned',
                              message: 'Submission returned to agent for correction.',
                              type: ToastType.success,
                            );
                            _loadSubmissions(isManual: true);
                          }
                        } catch (e) {
                          final msg = FriendlyError.getMessage(e, 'Failed to report discrepancy.');
                          setDialogState(() {
                            busy = false;
                            formErr = msg;
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.rose600, foregroundColor: Colors.white),
                child: Text(busy ? 'Rejecting...' : 'Confirm'),
              ),
            ],
          ),
        ),
      ),
    );
    reasonCtrl.dispose();
  }

  void _openBreakdown(Map<String, dynamic> sub) {
    final details = (sub['details'] as List<dynamic>?) ?? [];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.65,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ctx.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: ctx.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${sub['agent_name']} · ${AppDateUtils.formatDate(sub['submission_date'])}',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15, color: ctx.textPrimary),
            ),
            const Divider(),
            Expanded(
              child: details.isEmpty
                  ? Center(
                      child: Text('No individual receipts data attached to this submission.',
                          style: TextStyle(color: ctx.textMuted, fontSize: 12)),
                    )
                  : ListView.builder(
                      itemCount: details.length,
                      itemBuilder: (_, idx) {
                        final c = details[idx] as Map<String, dynamic>;
                        return ListTile(
                          dense: true,
                          title: Text('${c['customer_name'] ?? 'Borrower'}'),
                          subtitle: Text(
                              '#${c['loan_account_number'] ?? 'Loan'} · Receipt #${c['receipt_number'] ?? c['id']}'),
                          trailing: Text(
                            AppDateUtils.formatCurrency(
                                c['amount_collected'] ?? c['amount']),
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, color: AppColors.emerald600),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _loadSubmissions(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 15),
                label: const Text('Back', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Day Closings Queue',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: context.textPrimary)),
              ),
              IconButton(
                onPressed: _refreshing ? null : () => _loadSubmissions(isManual: true),
                icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.8,
            children: [
              _kpi('PENDING SHIFTS', '${_summary['pendingCount'] ?? 0}', AppColors.amber600),
              _kpi('CASH TO VERIFY', AppDateUtils.formatCurrency(_summary['pendingCash']),
                  AppColors.emerald600),
              _kpi('APPROVED SHIFTS', '${_summary['approvedCount'] ?? 0}', AppColors.indigo500),
              _kpi('APPROVED TOTAL', AppDateUtils.formatCurrency(_summary['approvedTotal']),
                  AppColors.purple500),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('ALL', 'All'),
                ('PENDING_APPROVAL', 'Pending'),
                ('APPROVED', 'Approved'),
                ('REJECTED', 'Discrepancy'),
              ].map((o) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                      selected: _statusFilter == o.$1,
                      onSelected: (_) {
                        setState(() => _statusFilter = o.$1);
                        _loadSubmissions();
                      },
                    ),
                  )).toList(),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _agentFilter,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Agent Filter', isDense: true),
            items: [
              const DropdownMenuItem(value: 'ALL', child: Text('All Agents')),
              ..._agentsList.map((a) => DropdownMenuItem(
                    value: '${a['user_id'] ?? a['id']}',
                    child: Text('${a['full_name'] ?? a['username']}'),
                  )),
            ],
            onChanged: (v) {
              setState(() => _agentFilter = v ?? 'ALL');
              _loadSubmissions();
            },
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_submissions.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: const Center(child: Text('No FinLend day submissions match filters.')),
            )
          else
            ..._submissions.map((sub) {
              final st = sub['status']?.toString() ?? 'PENDING_APPROVAL';
              final isPending = st == 'PENDING_APPROVAL';
              final isApproved = st == 'APPROVED';
              final color = isApproved
                  ? AppColors.emerald600
                  : st == 'REJECTED'
                      ? AppColors.rose600
                      : AppColors.amber600;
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${sub['agent_name'] ?? 'Agent'}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: context.textPrimary)),
                              Text(AppDateUtils.formatDate(sub['submission_date']),
                                  style: TextStyle(fontSize: 11, color: context.textMuted)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(st,
                              style: TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cash: ${AppDateUtils.formatCurrency(sub['cash_collected'])} · UPI: ${AppDateUtils.formatCurrency(sub['upi_collected'])}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: context.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton(
                          onPressed: () => _openBreakdown(sub),
                          child: const Text('Receipts', style: TextStyle(fontSize: 11)),
                        ),
                        if (isPending) ...[
                          OutlinedButton(
                            onPressed: () => _openRejectModal(sub),
                            style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.rose600),
                            child: const Text('Flag', style: TextStyle(fontSize: 11)),
                          ),
                          ElevatedButton(
                            onPressed: () => _openApproveModal(sub),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.emerald600,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Approve', style: TextStyle(fontSize: 11)),
                          ),
                        ] else if (isApproved)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await ConfirmModal.show(
                                context,
                                title: 'Unlock Approved Shift?',
                                message: 'Re-open ${sub['agent_name']} shift for edits?',
                                confirmLabel: 'Unlock',
                                variant: ConfirmVariant.warning,
                              );
                              if (ok != true || !mounted) return;
                              try {
                                await DioClient.instance
                                    .post('/interest/day-submissions/${sub['id']}/unlock');
                                if (!context.mounted) return;
                                ToastBanner.show(
                                  context,
                                  title: 'Unlocked',
                                  message: 'Day shift re-opened.',
                                  type: ToastType.success,
                                );
                                _loadSubmissions(isManual: true);
                              } catch (e) {
                                if (!context.mounted) return;
                                ToastBanner.show(
                                  context,
                                  title: 'Unlock Failed',
                                  message: FriendlyError.getMessage(e, 'Could not unlock day shift.'),
                                  type: ToastType.error,
                                );
                              }
                            },
                            icon: const Icon(LucideIcons.lockOpen, size: 13),
                            label: const Text('Unlock', style: TextStyle(fontSize: 11)),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _kpi(String label, String val, Color c) {
    return Container(
      padding: const EdgeInsets.all(10),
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
          Text(val, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: c)),
        ],
      ),
    );
  }
}
