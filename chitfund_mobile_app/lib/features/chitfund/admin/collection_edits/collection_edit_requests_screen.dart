import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// Collection Edit & Advance Request Review Queue (`/admin/collection-edits` & `/admin/edit-requests`).
class CollectionEditRequestsScreen extends StatefulWidget {
  const CollectionEditRequestsScreen({super.key});

  @override
  State<CollectionEditRequestsScreen> createState() =>
      _CollectionEditRequestsScreenState();
}

class _CollectionEditRequestsScreenState
    extends State<CollectionEditRequestsScreen> {
  bool _loading = true;
  bool _refreshing = false;
  String _error = '';
  String _successMsg = '';

  List<dynamic> _requests = [];
  String _filterStatus = 'PENDING'; // PENDING | APPROVED | APPLIED | REJECTED | ALL
  String _searchTerm = '';
  int _currentPage = 1;
  int _pageSize = 10;
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _fetchRequests();
    _unsubSocket = SocketService.instance.subscribe(
      ['collection_edits', 'collections'],
      (_) {
        if (mounted) _fetchRequests(silent: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  Future<void> _fetchRequests({bool silent = false}) async {
    if (silent) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    try {
      final res = await DioClient.instance.get('/admin/collection-edits');
      if (res.data is Map && res.data['success'] == true) {
        _requests = (res.data['data'] as List<dynamic>?) ?? [];
        _error = '';
      }
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Failed to load collection edit requests.');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> get _filteredRequests {
    final q = _searchTerm.trim().toLowerCase();
    return _requests.whereType<Map<String, dynamic>>().where((r) {
      if (_filterStatus != 'ALL' && r['status']?.toString() != _filterStatus) {
        return false;
      }
      if (q.isEmpty) return true;
      final fields = [
        r['agent_name'],
        r['member_name'],
        r['receipt_number'],
        r['group_name'],
        r['reason'],
      ];
      return fields.any((f) => (f?.toString() ?? '').toLowerCase().contains(q));
    }).toList();
  }

  int _countStatus(String status) {
    if (status == 'ALL') return _requests.length;
    return _requests
        .whereType<Map<String, dynamic>>()
        .where((r) => r['status']?.toString() == status)
        .length;
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _openActionModal(Map<String, dynamic> req, String type) async {
    final notesCtrl = TextEditingController();
    bool submitting = false;
    final isApprove = type == 'APPROVE';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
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
                      Icon(
                        isApprove ? LucideIcons.circleCheck : LucideIcons.circleX,
                        color: isApprove ? AppColors.emerald600 : AppColors.rose600,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isApprove
                              ? 'Approve Collection Modification'
                              : 'Reject Edit Request',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: ctx.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, size: 18, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isApprove
                        ? 'Approving immediately updates receipt #${req['receipt_number']} for ${req['member_name']} to ${AppDateUtils.formatCurrency(req['requested_amount'])} across ledgers and reports.'
                        : 'Rejecting keeps receipt #${req['receipt_number']} locked at ${AppDateUtils.formatCurrency(req['current_amount'])}.',
                    style: TextStyle(fontSize: 12, color: ctx.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ctx.wellBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ctx.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Current', style: TextStyle(fontSize: 10, color: ctx.textMuted)),
                              Text(
                                AppDateUtils.formatCurrency(req['current_amount']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.rose600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(LucideIcons.arrowRight, size: 18, color: ctx.textMuted),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Requested', style: TextStyle(fontSize: 10, color: ctx.textMuted)),
                              Text(
                                AppDateUtils.formatCurrency(req['requested_amount']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.emerald600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Admin Notes (Optional)',
                      hintText: isApprove
                          ? 'Verified receipt discrepancy...'
                          : 'Reason for rejecting this edit request...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: submitting ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: submitting
                              ? null
                              : () async {
                                  setModalState(() => submitting = true);
                                  try {
                                    final endpoint = isApprove
                                        ? '/admin/collection-edits/${req['id']}/approve'
                                        : '/admin/collection-edits/${req['id']}/reject';
                                    final res = await DioClient.instance.put(
                                      endpoint,
                                      data: {'admin_notes': notesCtrl.text.trim()},
                                    );
                                    if (res.data is Map && res.data['success'] == true) {
                                      final msg = isApprove
                                          ? '✅ Request approved! Payment for ${req['member_name']} has been updated to ${AppDateUtils.formatCurrency(req['requested_amount'])} automatically in ledgers and reports.'
                                          : 'Request rejected. Notification sent to ${req['agent_name']}.';
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      if (mounted) {
                                        setState(() => _successMsg = msg);
                                        ToastBanner.show(
                                          context,
                                          title: isApprove ? 'Request Approved' : 'Request Rejected',
                                          message: msg,
                                          type: isApprove ? ToastType.success : ToastType.info,
                                        );
                                        _fetchRequests(silent: true);
                                      }
                                    }
                                  } catch (err) {
                                    setModalState(() => submitting = false);
                                    if (mounted) {
                                      setState(() {
                                        _error = FriendlyError.getMessage(
                                          err,
                                          'Failed to ${isApprove ? 'approve' : 'reject'} request.',
                                        );
                                      });
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isApprove ? AppColors.emerald600 : AppColors.rose600,
                            foregroundColor: Colors.white,
                          ),
                          icon: submitting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white),
                                )
                              : Icon(
                                  isApprove ? LucideIcons.check : LucideIcons.x,
                                  size: 16,
                                ),
                          label: Text(isApprove ? 'Confirm Approval' : 'Confirm Rejection'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRequests;
    final total = filtered.length;
    final start = ((_currentPage - 1) * _pageSize).clamp(0, total);
    final end = (start + _pageSize).clamp(0, total);
    final paginated = filtered.sublist(start, end);

    return RefreshIndicator(
      onRefresh: () => _fetchRequests(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Top Header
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
                      colors: [AppColors.blue600, AppColors.indigo600],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(LucideIcons.filePenLine, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Collection Edit & Advance Requests',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Authorize receipt amount adjustments and multi-day advance payments',
                        style: TextStyle(fontSize: 12, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _refreshing ? null : () => _fetchRequests(silent: true),
                  icon: _refreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 4 Clickable KPI Cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.75,
            children: [
              _statTile('PENDING REVIEW', _countStatus('PENDING'), AppColors.amber600, 'PENDING'),
              _statTile('APPROVED', _countStatus('APPROVED'), AppColors.blue600, 'APPROVED'),
              _statTile('APPLIED', _countStatus('APPLIED'), AppColors.emerald600, 'APPLIED'),
              _statTile('ALL REQUESTS', _countStatus('ALL'), AppColors.indigo500, 'ALL'),
            ],
          ),

          const SizedBox(height: 12),
          // Status Pills + Search
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['PENDING', 'APPROVED', 'APPLIED', 'REJECTED', 'ALL'].map((st) {
                final active = _filterStatus == st;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      st,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: AppColors.blue600,
                    backgroundColor: context.wellBg,
                    onSelected: (_) => setState(() {
                      _filterStatus = st;
                      _currentPage = 1;
                    }),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              _searchTerm = v;
              _currentPage = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Search agent, member, receipt #, scheme, or reason...',
              prefixIcon: Icon(LucideIcons.search, size: 18, color: context.textMuted),
              isDense: true,
            ),
          ),

          if (_error.isNotEmpty) ...[
            const SizedBox(height: 10),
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
          if (_successMsg.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.emerald600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.emerald600.withOpacity(0.35)),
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
          else if (paginated.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(LucideIcons.circleCheck, size: 32, color: context.textMuted),
                  const SizedBox(height: 8),
                  Text(
                    'No ${_filterStatus != 'ALL' ? _filterStatus.toLowerCase() : ''} edit requests found',
                    style: TextStyle(fontWeight: FontWeight.w700, color: context.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _filterStatus == 'PENDING'
                        ? 'All agent collection requests have been processed.'
                        : 'Try switching status filters or clearing search.',
                    style: TextStyle(fontSize: 12, color: context.textMuted),
                  ),
                ],
              ),
            )
          else ...[
            ...paginated.map(_buildRequestCard),
            if (filtered.length > 10)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: PaginationBar(
                  currentPage: _currentPage,
                  totalItems: filtered.length,
                  pageSize: _pageSize,
                  onPageChange: (p) => setState(() => _currentPage = p),
                  onPageSizeChange: (s) => setState(() {
                    _pageSize = s;
                    _currentPage = 1;
                  }),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statTile(String title, int count, Color color, String statusKey) {
    final active = _filterStatus == statusKey;
    return InkWell(
      onTap: () => setState(() {
        _filterStatus = statusKey;
        _currentPage = 1;
      }),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: active ? color.withOpacity(0.12) : context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? color : context.cardBorder,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: context.textMuted,
              ),
            ),
            Text(
              '$count',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req) {
    final status = req['status']?.toString() ?? 'PENDING';
    final isAdvance = req['request_type']?.toString() == 'ADVANCE_COLLECTION';
    final currentAmt = _toNum(req['current_amount']);
    final reqAmt = _toNum(req['requested_amount']);
    final normalAmt = isAdvance
        ? _toNum(req['normal_amount'] ?? req['installment_amount'] ?? currentAmt)
        : currentAmt;

    final Color stColor = status == 'PENDING'
        ? AppColors.amber600
        : status == 'APPROVED'
            ? AppColors.blue600
            : status == 'APPLIED'
                ? AppColors.emerald600
                : AppColors.rose600;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: status == 'PENDING' ? AppColors.amber500.withOpacity(0.45) : context.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: stColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: stColor),
                ),
              ),
              if (isAdvance)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.teal600.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '⚡ ADVANCE COLLECTION',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.teal600,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: context.wellBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Receipt #${req['receipt_number'] ?? '-'}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: context.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Requested ${AppDateUtils.formatDateTime(req['created_at'])}',
            style: TextStyle(fontSize: 11, color: context.textMuted),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(req['agent_name']?.toString() ?? 'Agent',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary)),
                    Text('@${req['agent_username'] ?? ''} · ${req['agent_phone'] ?? ''}',
                        style: TextStyle(fontSize: 11, color: context.textMuted)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${req['member_name'] ?? ''}${req['ticket_number'] != null ? ' (#${req['ticket_number']})' : ''}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                      textAlign: TextAlign.right,
                    ),
                    Text('${req['group_name'] ?? ''} (${req['group_code'] ?? ''})',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                        textAlign: TextAlign.right),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Comparison Box
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.wellBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAdvance ? "Today's Normal Due" : 'Recorded Wrong Amount',
                        style: TextStyle(fontSize: 10, color: context.textMuted),
                      ),
                      Text(
                        AppDateUtils.formatCurrency(normalAmt),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.rose600,
                        ),
                      ),
                      Text(
                        'Mode: ${req['current_payment_method'] ?? 'CASH'}',
                        style: TextStyle(fontSize: 10, color: context.textMuted),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.arrowRight, size: 16, color: context.textMuted),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        isAdvance ? 'Proposed Total (With Advance)' : 'Requested Correct Amount',
                        style: TextStyle(fontSize: 10, color: context.textMuted),
                        textAlign: TextAlign.right,
                      ),
                      Text(
                        AppDateUtils.formatCurrency(reqAmt),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.emerald600,
                        ),
                      ),
                      if (isAdvance && _toNum(req['advance_amount']) > 0)
                        Text(
                          '+${AppDateUtils.formatCurrency(req['advance_amount'])} Adv',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.teal600,
                          ),
                        )
                      else
                        Text(
                          'Mode: ${req['requested_payment_method'] ?? 'CASH'}',
                          style: TextStyle(fontSize: 10, color: context.textMuted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if ((req['reason']?.toString().isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            Text(
              '"${req['reason']}"',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: context.textSecondary,
              ),
            ),
          ],
          if ((req['admin_notes']?.toString().isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            Text(
              'Admin Note: ${req['admin_notes']}${req['reviewed_by_name'] != null ? ' · by ${req['reviewed_by_name']} at ${AppDateUtils.formatDateTime(req['reviewed_at'])}' : ''}',
              style: TextStyle(fontSize: 11, color: context.textMuted),
            ),
          ],
          if (status == 'PENDING') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openActionModal(req, 'REJECT'),
                    icon: const Icon(LucideIcons.circleX, size: 15),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.rose600,
                      side: const BorderSide(color: AppColors.rose500),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _openActionModal(req, 'APPROVE'),
                    icon: const Icon(LucideIcons.circleCheck, size: 15),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald600,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
