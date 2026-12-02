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

/// FinLend Pro Staff/Agent Day Closing & Cash Handover (`/interest/day-closing` & `/interest/agent/day-closing`).
class FinLendAgentDayClosingScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const FinLendAgentDayClosingScreen({super.key, this.onBack});

  @override
  State<FinLendAgentDayClosingScreen> createState() =>
      _FinLendAgentDayClosingScreenState();
}

class _FinLendAgentDayClosingScreenState
    extends State<FinLendAgentDayClosingScreen> {
  String _workDate = AppDateUtils.getServerYMD();
  bool _loading = true;
  bool _submitting = false;
  Map<String, dynamic>? _data;
  final _notesCtrl = TextEditingController();
  String _error = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _fetchDayData();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:day-submissions', 'finlend:collections'],
      (_) {
        if (mounted) _fetchDayData(quiet: true);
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

  Future<void> _fetchDayData({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    setState(() => _error = '');
    try {
      final res = await DioClient.instance.get('/interest/day-preview?date=$_workDate');
      if (res.data is Map && res.data['success'] == true) {
        _data = Map<String, dynamic>.from((res.data['data'] as Map?) ?? {});
        final subNotes = _data?['submission']?['agent_notes']?.toString();
        if (subNotes != null && subNotes.isNotEmpty) {
          _notesCtrl.text = subNotes;
        }
      }
    } catch (err) {
      _error = FriendlyError.getMessage(
          err, 'Could not load day collection records. Please retry.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitDayWork() async {
    final ok = await ConfirmModal.show(
      context,
      title: 'Submit Day Handover?',
      message: 'Confirm submitting $_workDate collection summary for Admin review.',
      confirmLabel: 'Submit',
      variant: ConfirmVariant.primary,
    );
    if (ok != true || !mounted) return;
    setState(() {
      _submitting = true;
      _error = '';
    });
    try {
      final res = await DioClient.instance.post('/interest/day-submit', data: {
        'work_date': _workDate,
        'agent_notes': _notesCtrl.text.trim(),
      });
      if (res.data is Map && res.data['success'] == true) {
        if (mounted) {
          ToastBanner.show(
            context,
            title: 'Day Submitted',
            message:
                'Day collection work submitted to Admin! Please handover cash for verification.',
            type: ToastType.success,
          );
        }
        await _fetchDayData(quiet: true);
      } else {
        setState(() {
          _error = (res.data is Map ? res.data['message']?.toString() : null) ??
              'Could not submit day work.';
        });
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Failed to submit day work.'));
    } finally {
      if (mounted) setState(() => _submitting = false);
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
      setState(() => _workDate = AppDateUtils.ymd(picked));
      _fetchDayData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data ?? {};
    final submission = (d['submission'] as Map<String, dynamic>?) ?? {};
    final status = submission['status']?.toString() ?? '';
    final isApproved = status == 'APPROVED';
    final isPending = status == 'PENDING_APPROVAL';
    final isRejected = status == 'REJECTED';

    final totalCollected = _toNum(d['totalCollected'] ?? d['total_collected']);
    final cashCollected = _toNum(d['cashCollected'] ?? d['cash_collected']);
    final upiCollected = _toNum(d['upiCollected'] ?? d['upi_collected']);
    final totalReceipts = int.tryParse('${d['totalReceipts'] ?? d['total_receipts'] ?? 0}') ?? 0;
    final collections = ((d['collections'] ?? submission['details']) as List<dynamic>?) ?? [];

    return RefreshIndicator(
      onRefresh: () => _fetchDayData(quiet: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              if (widget.onBack != null)
                OutlinedButton.icon(
                  onPressed: widget.onBack,
                  icon: const Icon(LucideIcons.arrowLeft, size: 15),
                  label: const Text('Back', style: TextStyle(fontSize: 12)),
                ),
              if (widget.onBack != null) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Day Closing & Cash Handover',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: context.textPrimary),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(LucideIcons.calendar, size: 14),
                label: Text(AppDateUtils.formatDate(_workDate),
                    style: const TextStyle(fontSize: 11)),
              ),
            ],
          ),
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
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (isApproved
                        ? AppColors.emerald600
                        : isRejected
                            ? AppColors.rose600
                            : isPending
                                ? AppColors.amber600
                                : AppColors.indigo600)
                    .withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                isApproved
                    ? '✓ Approved · Verified Cash: ${AppDateUtils.formatCurrency(submission['verified_cash'] ?? cashCollected)}'
                    : isRejected
                        ? 'Discrepancy Reported by Admin: ${submission['admin_notes'] ?? 'Check cash count.'}'
                        : isPending
                            ? 'Pending Admin Verification'
                            : 'Shift Active · Ready for End-of-Day Handover',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: isApproved
                      ? AppColors.emerald600
                      : isRejected
                          ? AppColors.rose600
                          : isPending
                              ? AppColors.amber600
                              : AppColors.indigo500,
                ),
              ),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.65,
              children: [
                _metric('TOTAL COLLECTED', AppDateUtils.formatCurrency(totalCollected),
                    '$totalReceipts receipts', AppColors.indigo500),
                _metric('CASH HANDOVER', AppDateUtils.formatCurrency(cashCollected),
                    'Handover to Admin', AppColors.emerald600),
                _metric('UPI / DIGITAL', AppDateUtils.formatCurrency(upiCollected),
                    'Direct credits', AppColors.purple500),
                _metric(
                    'BORROWERS',
                    '${d['totalBorrowersVisited'] ?? 0} Visited / ${d['totalBorrowersPending'] ?? 0} Due',
                    'Daily stops',
                    AppColors.amber600),
              ],
            ),
            const SizedBox(height: 12),
            Text('Receipts Recorded Today (${collections.length})',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14, color: context.textPrimary)),
            const SizedBox(height: 8),
            ...collections.map((raw) {
              final c = raw as Map<String, dynamic>;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c['customer_name'] ?? 'Borrower'}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: context.textPrimary)),
                          Text(
                            '#${c['loan_account_number'] ?? 'Loan'}${(c['receipt_number']?.toString().trim().isNotEmpty ?? false) ? ' · Receipt #${c['receipt_number']}' : ''}',
                            style: TextStyle(fontSize: 11, color: context.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      AppDateUtils.formatCurrency(
                          c['amount_collected'] ?? c['amount']),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, color: AppColors.emerald600),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              readOnly: isApproved,
              decoration: const InputDecoration(
                labelText: 'Agent Handover Notes (Optional)',
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _submitting || isApproved ? null : _submitDayWork,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.indigo600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(LucideIcons.send, size: 16),
              label: Text(
                isApproved
                    ? 'Day Shift Approved'
                    : isRejected
                        ? 'Update & Re-Submit Day Handover'
                        : 'Submit Day Work (Handover ${AppDateUtils.formatCurrency(cashCollected)} Cash)',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(String label, String val, String sub, Color color) {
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
          Text(val,
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: color),
              overflow: TextOverflow.ellipsis),
          Text(sub, style: TextStyle(fontSize: 10, color: context.textMuted)),
        ],
      ),
    );
  }
}
