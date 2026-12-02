import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/friendly_error.dart';

/// 1:1 parity with frontend/src/components/ChitCompletionModal.jsx
/// Checks:
/// - Condition 1: Days / Duration Maturity (periodsRemaining <= 0)
/// - Condition 2: Subscriber Dues Zero Balance (all members unpaid/pending balance == 0)
class ChitCompletionModal extends StatefulWidget {
  final Map<String, dynamic> group;
  final VoidCallback onCompleted;

  const ChitCompletionModal({
    super.key,
    required this.group,
    required this.onCompleted,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> group,
    required VoidCallback onCompleted,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ChitCompletionModal(group: group, onCompleted: onCompleted),
    );
  }

  @override
  State<ChitCompletionModal> createState() => _ChitCompletionModalState();
}

class _ChitCompletionModalState extends State<ChitCompletionModal> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<Map<String, dynamic>> _members = [];
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/groups/${widget.group['id']}');
      final data = res.data;
      if (data is Map && data['success'] == true && data['data'] is Map) {
        final rawMembers = (data['data']['members'] as List?) ?? [];
        setState(() {
          _members = rawMembers.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
          _loading = false;
        });
      } else {
        setState(() {
          _error = (data is Map ? data['message']?.toString() : null) ?? 'Failed to verify chit group audit details.';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = FriendlyError.getMessage(e, 'Unable to load subscriber dues audit.');
        _loading = false;
      });
    }
  }

  Future<void> _completeScheme() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await DioClient.instance.post<dynamic>('/admin/groups/${widget.group['id']}/complete');
      final data = res.data;
      if (data is Map && data['success'] == true) {
        if (mounted) {
          Navigator.of(context).pop();
          widget.onCompleted();
        }
      } else {
        setState(() {
          _error = (data is Map ? data['message']?.toString() : null) ?? 'Failed to complete chit scheme.';
          _submitting = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = FriendlyError.getMessage(e, 'Failed to mark chit as completed.');
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final freq = (g['collection_frequency'] ?? g['frequency'] ?? 'DAILY').toString().toUpperCase();
    final isDaily = freq == 'DAILY' || freq == 'DAILY_ROUTE';
    final totalDuration = int.tryParse(g['duration_months']?.toString() ?? g['total_periods']?.toString() ?? '') ??
        (isDaily ? 100 : 20);

    int elapsed = 0;
    final startStr = g['start_date']?.toString();
    if (startStr != null && startStr.isNotEmpty) {
      final start = DateTime.tryParse(startStr);
      if (start != null) {
        final now = AppDateUtils.getServerDateIST();
        if (isDaily) {
          elapsed = now.difference(start).inDays;
        } else {
          elapsed = (now.year - start.year) * 12 + (now.month - start.month);
        }
      }
    }
    if (elapsed < 0) elapsed = 0;
    final remainingPeriods = (totalDuration - elapsed).clamp(0, totalDuration);

    final membersWithDue = _members.where((m) {
      final due = double.tryParse((m['total_pending_due'] ?? m['pending_amount'] ?? m['amountRemaining'] ?? 0).toString()) ?? 0;
      return due > 0.01;
    }).toList();

    final double sumTotalPendingDue = membersWithDue.fold<double>(
      0,
      (acc, m) => acc + (double.tryParse((m['total_pending_due'] ?? m['pending_amount'] ?? m['amountRemaining'] ?? 0).toString()) ?? 0),
    );

    final canComplete = !_loading && remainingPeriods <= 0 && sumTotalPendingDue <= 0.01 && membersWithDue.isEmpty;

    final filteredMembers = _members.where((m) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (m['ticket_number']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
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
              width: 38,
              height: 4,
              decoration: BoxDecoration(color: context.textMuted.withOpacity(0.4), borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppColors.emerald500.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.shieldCheck, color: AppColors.emerald500, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chit Scheme Closure & Completion Audit',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: context.textPrimary),
                        ),
                        Text(
                          '${g['group_name'] ?? ''} (${g['group_code'] ?? ''})',
                          style: TextStyle(fontSize: 11, color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_error != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.rose500.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.rose500)),
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: _loadDetails,
                                  icon: const Icon(LucideIcons.refreshCw, size: 13),
                                  label: const Text('Retry', style: TextStyle(fontSize: 11.5)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _ConditionBox(
                          title: 'Condition 1: Days / Duration Maturity',
                          passed: remainingPeriods <= 0,
                          passLabel: '✓ Completed',
                          failLabel: '⚠️ Pending',
                          details:
                              'Elapsed: $elapsed / $totalDuration ${isDaily ? "Days" : "Months"} ($remainingPeriods remaining)',
                        ),
                        const SizedBox(height: 10),
                        _ConditionBox(
                          title: 'Condition 2: Subscriber Dues Zero Balance',
                          passed: membersWithDue.isEmpty && sumTotalPendingDue <= 0.01,
                          passLabel: '✓ Cleared',
                          failLabel: '⚠️ Dues Unpaid',
                          details: membersWithDue.isEmpty
                              ? 'All subscriber balances settled'
                              : '${membersWithDue.length} subscribers have ${AppDateUtils.formatCurrency(sumTotalPendingDue)} pending',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Subscriber Ledger & Due Audit (${_members.length} Members)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          textInputAction: TextInputAction.search,
                          onChanged: (v) => setState(() => _search = v),
                          decoration: InputDecoration(
                            hintText: 'Search subscriber or ticket #...',
                            prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...filteredMembers.map((m) {
                          final due = double.tryParse((m['total_pending_due'] ?? m['pending_amount'] ?? m['amountRemaining'] ?? 0).toString()) ?? 0;
                          final paid = double.tryParse((m['total_paid'] ?? m['totalPaid'] ?? 0).toString()) ?? 0;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: context.wellBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: due > 0.01 ? AppColors.amber500.withOpacity(0.4) : context.cardBorder,
                              ),
                            ),
                            child: Row(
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
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m['full_name']?.toString() ?? 'Member',
                                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary),
                                      ),
                                      Text(
                                        'Paid: ${AppDateUtils.formatCurrency(paid)}',
                                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  due > 0.01 ? 'Due: ${AppDateUtils.formatCurrency(due)}' : '✓ Cleared',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: due > 0.01 ? AppColors.rose500 : AppColors.emerald500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cardBorder))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    canComplete ? 'Ready for Completion' : 'Not Eligible for Completion',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: canComplete ? AppColors.emerald500 : AppColors.amber500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                          child: const Text('Cancel / Return', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: (!canComplete || _submitting) ? null : _completeScheme,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.emerald600,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                          child: Text(
                            _submitting
                                ? 'Marking Scheme as Completed...'
                                : (canComplete ? 'Confirm & Mark Chit as Completed' : 'Cannot Complete (Criteria Unmet)'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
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
    );
  }
}

class _ConditionBox extends StatelessWidget {
  final String title;
  final bool passed;
  final String passLabel;
  final String failLabel;
  final String details;

  const _ConditionBox({
    required this.title,
    required this.passed,
    required this.passLabel,
    required this.failLabel,
    required this.details,
  });

  @override
  Widget build(BuildContext context) {
    final c = passed ? AppColors.emerald500 : AppColors.amber500;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Icon(passed ? LucideIcons.circleCheck : LucideIcons.triangleAlert, color: c, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: context.textPrimary),
                      ),
                    ),
                    Text(
                      passed ? passLabel : failLabel,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(details, style: TextStyle(fontSize: 11, color: context.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
