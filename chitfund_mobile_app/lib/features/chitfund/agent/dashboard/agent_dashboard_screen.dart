import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/confirm_modal.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';
import '../../../auth/presentation/auth_provider.dart';

/// ChitFund Pro Field Agent Dashboard (`/agent/tasks`, `/agent/routes`, `/agent/pending-dues`, `/agent/history`, `/agent/profile`).
/// Contains all 5 tabs and all 9 operational modals matching AgentDashboard.jsx.
class AgentDashboardScreen extends ConsumerStatefulWidget {
  final String defaultTab;
  final ValueChanged<String> onNavigate;

  const AgentDashboardScreen({
    super.key,
    this.defaultTab = 'tasks',
    required this.onNavigate,
  });

  @override
  ConsumerState<AgentDashboardScreen> createState() =>
      _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends ConsumerState<AgentDashboardScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<dynamic> _groups = [];
  List<dynamic> _members = [];
  Map<String, dynamic> _summary = {};
  Map<String, dynamic>? _holidayInfo;
  List<dynamic> _recentCollections = [];

  // Day submission summary preview state
  List<dynamic> _unsubmittedDays = [];
  Map<String, dynamic>? _currentDaySubmission;
  Map<String, dynamic>? _dayPreviewData;
  final String _daySubmitDate = AppDateUtils.getServerYMD();

  // Task Planner filters
  String _taskFilter = 'ALL'; // ALL | PENDING | COMPLETED | ADMIN_PAID | REMARKS
  String _scheduleViewMode = 'ALL'; // ALL | TODAY_SCHEDULED
  String _taskFrequencyFilter = 'ALL'; // ALL | DAILY | MONTHLY
  final String _taskChitFilter = 'ALL';
  String _taskSearch = '';
  final Set<dynamic> _collapsedTaskGroups = {};
  int _tasksGroupPage = 1;
  int _tasksGroupPageSize = 5;

  // Routes filters
  String _routeCategoryFilter = 'ALL'; // ALL | DAILY_CHIT | MONTHLY_CHIT
  final Set<dynamic> _collapsedRoutes = {};
  int _routesPage = 1;
  int _routesPageSize = 4;

  // Pending Dues filters
  String _pendingChitSearch = '';
  String _pendingFrequencyFilter = 'ALL';
  String _pendingSort = 'HIGHEST_DUE';
  int _pendingChitsPage = 1;
  int _pendingChitsPageSize = 6;

  // History pagination
  int _historyPage = 1;
  int _historyPageSize = 10;

  // Profile filter
  String _profileChitFilter = 'ALL'; // ALL | DAILY | AUCTION | DOUBLE
  dynamic _expandedProfileChitId;

  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _unsubSocket = SocketService.instance.subscribe(
      ['collections', 'groups', 'members', 'day_closing', 'collection_edits'],
      (_) {
        if (mounted) _loadAll(quiet: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _loadAll({bool quiet = false}) async {
    if (quiet) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final results = await Future.wait([
        DioClient.instance.get('/agent/my-routes'),
        DioClient.instance.get('/agent/collections'),
      ]);

      final routesRes = results[0].data;
      if (routesRes is Map && routesRes['success'] == true) {
        final d = routesRes['data'] as Map<String, dynamic>? ?? {};
        _groups = (d['groups'] as List<dynamic>?) ?? [];
        _members = (d['members'] as List<dynamic>?) ?? [];
        _summary = (d['summary'] as Map<String, dynamic>?) ?? {};
        _holidayInfo = d['holidayInfo'] as Map<String, dynamic>?;
      }

      final collRes = results[1].data;
      if (collRes is Map && collRes['success'] == true) {
        _recentCollections = (collRes['data'] as List<dynamic>?) ?? [];
      }

      await Future.wait([
        _fetchUnsubmittedDays(),
        _fetchDaySubmissionStatus(_daySubmitDate),
      ]);
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Sync Error',
          message: FriendlyError.getMessage(err, 'Failed to load assigned routes.'),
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

  Future<void> _fetchUnsubmittedDays() async {
    try {
      final res = await DioClient.instance.get('/agent/day-unsubmitted');
      if (res.data is Map && res.data['success'] == true) {
        _unsubmittedDays = (res.data['unsubmitted'] as List<dynamic>?) ?? [];
      }
    } catch (_) {
      _unsubmittedDays = [];
    }
  }

  Future<void> _fetchDaySubmissionStatus(String date) async {
    try {
      final results = await Future.wait([
        DioClient.instance.get('/agent/day-submissions?date=$date'),
        DioClient.instance.get('/agent/day-preview?date=$date'),
      ]);
      if (results[1].data is Map && results[1].data['success'] == true) {
        _dayPreviewData = results[1].data['data'] as Map<String, dynamic>?;
      }
      if (results[0].data is Map &&
          results[0].data['success'] == true &&
          results[0].data['data'] is List &&
          (results[0].data['data'] as List).isNotEmpty) {
        _currentDaySubmission =
            (results[0].data['data'] as List).first as Map<String, dynamic>;
      } else {
        _currentDaySubmission = null;
      }
    } catch (_) {}
  }

  bool _isAdminPaid(Map<String, dynamic> m) {
    return m['is_paid_to_admin'] == true ||
        m['task_deducted'] == true ||
        m['collected_by_admin'] == true ||
        m['completed_by_role'] == 'ADMIN' ||
        m['completed_by_role'] == 'SUPER_ADMIN' ||
        m['paid_to'] == 'ADMIN';
  }

  String _memberDisplayName(Map<String, dynamic> m) {
    return (m['full_name'] ??
            m['customer_name'] ??
            m['name'] ??
            m['member_name'] ??
            m['memberName'] ??
            'Subscriber #${m['ticket_number'] ?? ''}')
        .toString();
  }

  // ==================== MODALS ====================

  Future<void> _openCollectModal({
    Map<String, dynamic>? presetGroup,
    Map<String, dynamic>? presetMember,
  }) async {
    dynamic selectedGroupId = presetGroup?['id'] ?? (_groups.isNotEmpty ? _groups.first['id'] : null);
    dynamic selectedMemberId = presetMember?['member_id'];
    final initialGrp = _groups.cast<Map<String, dynamic>?>().firstWhere(
          (g) => '${g?['id']}' == '$selectedGroupId',
          orElse: () => null,
        );
    final amtCtrl = TextEditingController(
      text: presetMember != null && _toNum(presetMember['remaining_balance']) > 0
          ? '${presetMember['remaining_balance']}'
          : (initialGrp != null ? '${initialGrp['installment_amount'] ?? ''}' : ''),
    );
    final dateCtrl = TextEditingController(text: AppDateUtils.getServerYMD());
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String method = 'CASH';
    String errorText = '';
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final grp = _groups.cast<Map<String, dynamic>?>().firstWhere(
                (g) => '${g?['id']}' == '$selectedGroupId',
                orElse: () => null,
              );
          final grpMembers = _members
              .whereType<Map<String, dynamic>>()
              .where((m) => '${m['group_id']}' == '$selectedGroupId')
              .toList();
          final mem = grpMembers.cast<Map<String, dynamic>?>().firstWhere(
                (m) => '${m?['member_id']}' == '$selectedMemberId',
                orElse: () => null,
              );
          final installmentAmt = _toNum(grp?['installment_amount']);
          final enteredAmt = double.tryParse(amtCtrl.text.trim()) ?? 0;
          final alreadyPaid = mem != null && mem['is_paid'] == true;
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

          return Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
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
                      const Icon(LucideIcons.wallet, size: 18, color: AppColors.emerald600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Record Chit Collection',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary),
                        ),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  if (errorText.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.rose600.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(errorText,
                          style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedGroupId != null ? '$selectedGroupId' : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Chit Scheme *'),
                    items: _groups
                        .whereType<Map<String, dynamic>>()
                        .map((g) => DropdownMenuItem(
                              value: '${g['id']}',
                              child: Text(
                                '${g['group_name']} (₹${g['installment_amount']})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      setModalState(() {
                        selectedGroupId = v;
                        selectedMemberId = null;
                        final newGrp = _groups.cast<Map<String, dynamic>?>().firstWhere(
                              (g) => '${g?['id']}' == '$v',
                              orElse: () => null,
                            );
                        if (newGrp != null) {
                          amtCtrl.text = '${newGrp['installment_amount'] ?? ''}';
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedMemberId != null &&
                            grpMembers.any((m) => '${m['member_id']}' == '$selectedMemberId')
                        ? '$selectedMemberId'
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Subscriber *'),
                    items: grpMembers
                        .map((m) => DropdownMenuItem(
                              value: '${m['member_id']}',
                              child: Text(
                                '#${m['ticket_number']} · ${_memberDisplayName(m)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      setModalState(() {
                        selectedMemberId = v;
                        final pickedMem = grpMembers.cast<Map<String, dynamic>?>().firstWhere(
                              (m) => '${m?['member_id']}' == '$v',
                              orElse: () => null,
                            );
                        if (pickedMem != null && _toNum(pickedMem['remaining_balance']) > 0) {
                          amtCtrl.text = '${pickedMem['remaining_balance']}';
                        } else if (installmentAmt > 0) {
                          amtCtrl.text = '$installmentAmt';
                        }
                      });
                    },
                  ),
                  if (alreadyPaid) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.amber600.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Notice: Current installment is already marked paid. Recording further payment will be logged as Advance / Off-cycle.',
                        style: TextStyle(fontSize: 11, color: AppColors.amber600, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                          onChanged: (_) => setModalState(() {}),
                          decoration: const InputDecoration(labelText: 'Amount (₹) *'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: method,
                          decoration: const InputDecoration(labelText: 'Payment Mode'),
                          items: const [
                            DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                            DropdownMenuItem(value: 'UPI', child: Text('UPI / QR')),
                            DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                            DropdownMenuItem(value: 'CHEQUE', child: Text('Cheque')),
                          ],
                          onChanged: (v) => setModalState(() => method = v ?? 'CASH'),
                        ),
                      ),
                    ],
                  ),
                  if (installmentAmt > 0 && enteredAmt > installmentAmt)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '⚡ Advance Notice: ${AppDateUtils.formatCurrency(enteredAmt - installmentAmt)} extra advance included.',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.teal600),
                      ),
                    ),
                  if (method != 'CASH') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: refCtrl,
                      decoration: const InputDecoration(labelText: 'UPI / UTR / Cheque Reference'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Collection Note (Optional)'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (selectedGroupId == null || selectedMemberId == null || enteredAmt <= 0) {
                              setModalState(() => errorText = 'Select scheme, subscriber and positive amount.');
                              return;
                            }
                            final memName = mem != null ? _memberDisplayName(mem) : 'Member';
                            final ok = await ConfirmModal.show(
                              ctx,
                              title: 'Confirm Collection Receipt',
                              message:
                                  'Record ${AppDateUtils.formatCurrency(enteredAmt)} ($method) from $memName for ${grp?['group_name'] ?? 'Chit'}?',
                              confirmLabel: 'Confirm & Issue Receipt',
                              variant: ConfirmVariant.success,
                            );
                            if (ok != true) return;
                            setModalState(() {
                              submitting = true;
                              errorText = '';
                            });
                            try {
                              final res = await DioClient.instance.post('/agent/collections', data: {
                                'group_id': int.tryParse('$selectedGroupId'),
                                'member_id': int.tryParse('$selectedMemberId'),
                                'amount': enteredAmt,
                                'payment_method': method,
                                'payment_reference': refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                                'collection_date': dateCtrl.text.trim().isEmpty
                                    ? AppDateUtils.getServerYMD()
                                    : dateCtrl.text.trim(),
                                'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                                'allow_off_cycle': true,
                                'allow_advance': true,
                              });
                              if (res.data is Map && res.data['success'] == true) {
                                final receipt = Map<String, dynamic>.from(
                                    (res.data['receipt'] as Map?) ?? {});
                                final user = ref.read(authProvider).user;
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _loadAll(quiet: true);
                                if (mounted) {
                                  _openReceiptModal({
                                    ...receipt,
                                    'groupId': selectedGroupId,
                                    'memberId': selectedMemberId,
                                    'groupName': grp?['group_name'] ?? 'Chit Group',
                                    'groupCode': grp?['group_code'] ?? '',
                                    'memberName': memName,
                                    'memberPhone': mem?['phone'] ?? '',
                                    'agentName': user?.fullName ?? 'Field Agent',
                                  });
                                }
                              }
                            } catch (err) {
                              setModalState(() {
                                submitting = false;
                                errorText = FriendlyError.getMessage(
                                    err, 'Failed to record collection. Please check details and try again.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: submitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(LucideIcons.circleCheck, size: 17),
                    label: const Text('Submit Collection'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    dateCtrl.dispose();
    refCtrl.dispose();
    notesCtrl.dispose();
  }

  void _openReceiptModal(Map<String, dynamic> receipt) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: ctx.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.75, end: 1.0),
                  duration: const Duration(milliseconds: 350),
                  curve: const Cubic(0.34, 1.56, 0.64, 1.0),
                  builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.emerald600.withOpacity(0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.circleCheck,
                        size: 34, color: AppColors.emerald600),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Official Collection Receipt',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary),
              ),
              Text(
                '${receipt['receiptNumber'] ?? receipt['receipt_number'] ?? 'REC-ISSUED'}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.blue500),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ctx.wellBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: ctx.cardBorder),
                ),
                child: Column(
                  children: [
                    Text(
                      AppDateUtils.formatCurrency(receipt['amount']),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w900, color: AppColors.emerald600),
                    ),
                    const Divider(height: 18),
                    _kv('Subscriber', '${receipt['memberName'] ?? 'Member'}'),
                    _kv('Chit Scheme', '${receipt['groupName'] ?? 'Chit'}'),
                    _kv('Payment Mode', '${receipt['paymentMethod'] ?? receipt['payment_method'] ?? 'CASH'}'),
                    _kv('Date', AppDateUtils.formatDate(receipt['collectionDate'] ?? DateTime.now())),
                    _kv('Collector', '${receipt['agentName'] ?? 'Field Agent'}'),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () {
                  final text = WhatsAppUtils.getReceiptText(receipt);
                  WhatsAppUtils.sendMessage(
                      ctx, receipt['memberPhone']?.toString() ?? '', text);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.messageCircle, size: 16),
                label: const Text('Send WhatsApp Receipt'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        DeviceActions.printKeyValueDocument(
                          context: ctx,
                          title: 'Payment Receipt',
                          subtitle:
                              'Receipt #${receipt['receiptNumber'] ?? receipt['receipt_number'] ?? '-'}',
                          summaryRows: [
                            MapEntry('Amount', AppDateUtils.formatCurrency(receipt['amount'])),
                            MapEntry('Customer', '${receipt['memberName'] ?? '-'}'),
                            MapEntry('Chit Plan', '${receipt['groupName'] ?? '-'}'),
                            MapEntry('Mode', '${receipt['paymentMethod'] ?? receipt['payment_method'] ?? 'CASH'}'),
                            MapEntry('Collected By', '${receipt['agentName'] ?? 'Staff'}'),
                          ],
                        );
                      },
                      icon: const Icon(LucideIcons.printer, size: 14),
                      label: const Text('Print'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: TextStyle(fontSize: 11, color: context.textMuted)),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openNoteModal(Map<String, dynamic> group, Map<String, dynamic> member) async {
    final existing = (member['today_notes']?.toString() ?? '') == 'Awaiting payment'
        ? ''
        : (member['today_notes']?.toString() ?? '');
    final noteCtrl = TextEditingController(text: existing);
    String err = '';
    bool busy = false;

    const presets = [
      'Shop was closed',
      'Member not at home',
      'Promised to pay tomorrow',
      'Asked to come back at 6 PM',
      'Out of station',
      'Bank transfer initiated',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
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
                      const Icon(LucideIcons.messageSquare, size: 18, color: AppColors.rose600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Add Remark · ${_memberDisplayName(member)}',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15, color: ctx.textPrimary),
                        ),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  if (err.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(err, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                    ),
                  Text('Quick Reason Presets',
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700, color: ctx.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets
                        .map((p) => ChoiceChip(
                              label: Text(p, style: const TextStyle(fontSize: 11)),
                              selected: noteCtrl.text == p,
                              onSelected: (_) => setModalState(() => noteCtrl.text = p),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Agent Remark / Specific Note *',
                      hintText:
                          'e.g. Shop shutter closed, called member and promised cash payment tomorrow at 4 PM',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: busy ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  setModalState(() => busy = true);
                                  try {
                                    await DioClient.instance.post(
                                      '/agent/tracking/log-activity',
                                      data: {
                                        'groupId': group['id'],
                                        'memberId': member['member_id'],
                                        'stopId': member['ticket_number'],
                                        'status': 'NOT_PAID',
                                        'notes': noteCtrl.text.trim().isEmpty
                                            ? 'Awaiting payment'
                                            : noteCtrl.text.trim(),
                                      },
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await _loadAll(quiet: true);
                                  } catch (e) {
                                    setModalState(() {
                                      busy = false;
                                      err = FriendlyError.getMessage(
                                          e, 'Failed to update member remark. Please check connection and try again.');
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.rose600,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Save Unpaid Remark'),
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
    noteCtrl.dispose();
  }

  void _openMemberInfoModal(Map<String, dynamic> group, Map<String, dynamic> member) {
    final isPaid = member['is_paid'] == true || member['today_status'] == 'PAID';
    final isPartial = !isPaid && _toNum(member['total_cycle_collected']) > 0;
    final statusColor =
        isPaid ? AppColors.emerald600 : (isPartial ? AppColors.amber600 : AppColors.rose600);
    final rem = member['remaining_balance'] != null
        ? _toNum(member['remaining_balance'])
        : (isPaid
            ? 0.0
            : (_toNum(group['installment_amount']) - _toNum(member['total_cycle_collected']))
                .clamp(0, double.infinity));

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: statusColor, borderRadius: BorderRadius.circular(11)),
              alignment: Alignment.center,
              child: Text('#${member['ticket_number'] ?? ''}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Member Information Form',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ctx.textPrimary)),
                  Text('${group['group_name']} (${group['group_code'] ?? ''})',
                      style: TextStyle(fontSize: 11, color: ctx.textMuted)),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _kv('Full Legal Name', _memberDisplayName(member)),
            _kv('Phone', '${member['phone'] ?? 'Not specified'}'),
            _kv('Installment', AppDateUtils.formatCurrency(group['installment_amount'])),
            _kv('Remaining Due', AppDateUtils.formatCurrency(rem)),
            if ((member['today_notes']?.toString().isNotEmpty ?? false))
              _kv('Today Note', '${member['today_notes']}'),
          ],
        ),
        actions: [
          if ((member['phone']?.toString().isNotEmpty ?? false))
            TextButton.icon(
              onPressed: () => WhatsAppUtils.dialPhone(ctx, member['phone'].toString()),
              icon: const Icon(LucideIcons.phone, size: 15),
              label: const Text('Call'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (!isPaid && !_isAdminPaid(member))
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openCollectModal(presetGroup: group, presetMember: member);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald600,
                foregroundColor: Colors.white,
              ),
              child: const Text('Collect'),
            ),
        ],
      ),
    );
  }

  Future<void> _openRequestEditModal(Map<String, dynamic> group, Map<String, dynamic> member,
      {Map<String, dynamic>? receipt}) async {
    final collId = receipt?['id'] ?? member['my_collection_id'] ?? member['collection_id'] ?? 0;
    final curAmt = receipt?['amount'] ??
        member['collected_amount'] ??
        member['total_cycle_collected'] ??
        group['installment_amount'] ??
        0;
    final reqAmtCtrl = TextEditingController(text: '$curAmt');
    final reasonCtrl = TextEditingController();
    String reqMethod = (receipt?['payment_method'] ?? member['payment_method'] ?? 'CASH')
        .toString()
        .toUpperCase();
    String err = '';
    bool busy = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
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
                  Text('Request Amount Correction',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary)),
                  Text('${_memberDisplayName(member)} · ${group['group_name']}',
                      style: TextStyle(fontSize: 12, color: ctx.textSecondary)),
                  if (err.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(err, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: reqAmtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(labelText: 'Requested Correct Amount (₹) *'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: ['CASH', 'UPI', 'BANK_TRANSFER', 'CHEQUE'].contains(reqMethod)
                        ? reqMethod
                        : 'CASH',
                    decoration: const InputDecoration(labelText: 'Requested Mode'),
                    items: const [
                      DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                      DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                      DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                      DropdownMenuItem(value: 'CHEQUE', child: Text('Cheque')),
                    ],
                    onChanged: (v) => setModalState(() => reqMethod = v ?? 'CASH'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Reason for Correction *'),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final val = double.tryParse(reqAmtCtrl.text.trim());
                            if (val == null || val <= 0) {
                              setModalState(() => err = 'Please enter a valid positive amount.');
                              return;
                            }
                            if (reasonCtrl.text.trim().isEmpty) {
                              setModalState(() => err =
                                  'Please provide a reason explaining the collection or correction request.');
                              return;
                            }
                            setModalState(() {
                              busy = true;
                              err = '';
                            });
                            try {
                              final res = await DioClient.instance.post(
                                '/agent/collections/$collId/request-edit',
                                data: {
                                  'collection_id': collId == 0 ? null : collId,
                                  'group_id': group['id'],
                                  'member_id': member['member_id'] ?? member['id'],
                                  'requested_amount': val,
                                  'requested_payment_method': reqMethod,
                                  'reason': reasonCtrl.text.trim(),
                                },
                              );
                              if (res.data is Map && res.data['success'] == true) {
                                final msg = res.data['message']?.toString() ??
                                    'Request submitted to Admin! Admin will review and approve in their panel.';
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  ToastBanner.show(context,
                                      title: 'Edit Request Sent',
                                      message: msg,
                                      type: ToastType.success);
                                  _loadAll(quiet: true);
                                }
                              }
                            } catch (e) {
                              setModalState(() {
                                busy = false;
                                err = FriendlyError.getMessage(e, 'Failed to submit request.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blue600,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Submit Request to Admin'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    reqAmtCtrl.dispose();
    reasonCtrl.dispose();
  }

  Future<void> _openApplyEditModal(Map<String, dynamic> group, Map<String, dynamic> member) async {
    final editReq = (member['edit_request'] as Map<String, dynamic>?) ?? {};
    final collId = member['my_collection_id'] ?? member['collection_id'];
    if (collId == null) return;
    final amtCtrl = TextEditingController(
      text: '${editReq['requested_amount'] ?? member['collected_amount'] ?? ''}',
    );
    final notesCtrl = TextEditingController();
    String method =
        (editReq['requested_payment_method'] ?? member['payment_method'] ?? 'CASH')
            .toString()
            .toUpperCase();
    String err = '';
    bool busy = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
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
                  Text('Apply Approved Edit',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary)),
                  if ((editReq['admin_notes']?.toString().isNotEmpty ?? false))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Admin Approval Note: ${editReq['admin_notes']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.emerald600)),
                    ),
                  if (err.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(err, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    decoration: const InputDecoration(labelText: 'Corrected Amount (₹) *'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: ['CASH', 'UPI', 'BANK_TRANSFER', 'CHEQUE'].contains(method)
                        ? method
                        : 'CASH',
                    decoration: const InputDecoration(labelText: 'Payment Mode'),
                    items: const [
                      DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                      DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                      DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank Transfer')),
                      DropdownMenuItem(value: 'CHEQUE', child: Text('Cheque')),
                    ],
                    onChanged: (v) => setModalState(() => method = v ?? 'CASH'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Update Note'),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final val = double.tryParse(amtCtrl.text.trim());
                            if (val == null || val <= 0) {
                              setModalState(() => err = 'Please enter a valid positive amount.');
                              return;
                            }
                            setModalState(() {
                              busy = true;
                              err = '';
                            });
                            try {
                              final res = await DioClient.instance.put(
                                '/agent/collections/$collId/apply-edit',
                                data: {
                                  'amount': val,
                                  'payment_method': method,
                                  'notes': notesCtrl.text.trim(),
                                },
                              );
                              if (res.data is Map && res.data['success'] == true) {
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  ToastBanner.show(
                                    context,
                                    title: 'Collection Updated',
                                    message: 'Approved adjustment applied cleanly.',
                                    type: ToastType.success,
                                  );
                                  _loadAll(quiet: true);
                                }
                              }
                            } catch (e) {
                              setModalState(() {
                                busy = false;
                                err = FriendlyError.getMessage(e, 'Failed to update collection.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald600,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Apply Correction'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _openPendingGroupMembersModal(
    Map<String, dynamic> group,
    List<Map<String, dynamic>> overdueMembers,
  ) async {
    String memSearch = '';
    String stFilter = 'ALL';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = overdueMembers.where((m) {
            if (stFilter == 'NOT_PAID' && _toNum(m['collected_amount']) > 0) return false;
            if (stFilter == 'PARTIAL' && _toNum(m['collected_amount']) <= 0) return false;
            if (memSearch.trim().isEmpty) return true;
            final q = memSearch.toLowerCase();
            return '${_memberDisplayName(m)} ${m['phone']} ${m['ticket_number']}'
                .toLowerCase()
                .contains(q);
          }).toList();

          return Container(
            height: MediaQuery.of(ctx).size.height * 0.78,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: ctx.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: ctx.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${group['group_name']} · Overdue Subscribers',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: ctx.textPrimary)),
                          Text('${overdueMembers.length} members with pending balance',
                              style: TextStyle(fontSize: 11, color: ctx.textMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(LucideIcons.x, color: ctx.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (v) => setModalState(() => memSearch = v),
                  decoration: const InputDecoration(
                    hintText: 'Search name, phone, ticket #...',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    ('ALL', 'All'),
                    ('NOT_PAID', 'Not Paid'),
                    ('PARTIAL', 'Partial'),
                  ].map((o) => ChoiceChip(
                        label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                        selected: stFilter == o.$1,
                        onSelected: (_) => setModalState(() => stFilter = o.$1),
                      )).toList(),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final m = filtered[idx];
                      final rem = m['remaining_balance'] != null
                          ? _toNum(m['remaining_balance'])
                          : _toNum(group['installment_amount']);
                      return ListTile(
                        dense: true,
                        title: Text('#${m['ticket_number']} · ${_memberDisplayName(m)}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, color: ctx.textPrimary)),
                        subtitle: Text('${m['phone'] ?? 'No Phone'}',
                            style: TextStyle(fontSize: 11, color: ctx.textMuted)),
                        trailing: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openPendingMemberDetailModal(group, m);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.rose600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(AppDateUtils.formatCurrency(rem),
                              style: const TextStyle(fontSize: 11)),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPendingMemberDetailModal(
    Map<String, dynamic> group,
    Map<String, dynamic> member,
  ) async {
    Map<String, dynamic>? breakdown;
    bool loading = true;
    bool fetchStarted = false;
    final defaultAmt = _toNum(member['remaining_balance']) > 0
        ? '${member['remaining_balance']}'
        : '${group['installment_amount'] ?? ''}';
    final amtCtrl = TextEditingController(text: defaultAmt);
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String method = 'CASH';
    bool busy = false;
    String err = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!fetchStarted && loading && breakdown == null) {
            fetchStarted = true;
            DioClient.instance
                .get('/agent/members/${member['member_id']}/pending-dues?group_id=${group['id']}')
                .then((res) {
              if (!ctx.mounted) return;
              if (res.data is Map && res.data['success'] == true) {
                final d = Map<String, dynamic>.from(res.data['data'] as Map? ?? {});
                setModalState(() {
                  breakdown = d;
                  loading = false;
                  if (_toNum(d['total_pending']) > 0) {
                    amtCtrl.text = '${d['total_pending']}';
                  }
                });
              }
            }).catchError((_) {
              if (!ctx.mounted) return;
              setModalState(() {
                breakdown = {
                  'pending_dates': [
                    {
                      'date': AppDateUtils.getServerYMD(),
                      'due_amount': _toNum(group['installment_amount']),
                      'paid_amount': _toNum(member['collected_amount']),
                      'pending_amount': _toNum(member['remaining_balance']) > 0
                          ? _toNum(member['remaining_balance'])
                          : _toNum(group['installment_amount']),
                      'label': group['frequency'] == 'DAILY'
                          ? 'Current Day Due'
                          : 'Current Cycle Due',
                    }
                  ],
                  'total_pending': _toNum(member['remaining_balance']) > 0
                      ? _toNum(member['remaining_balance'])
                      : _toNum(group['installment_amount']),
                };
                loading = false;
              });
            });
          }

          final pendingDates = (breakdown?['pending_dates'] as List<dynamic>?) ?? [];
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

          return PopScope(
            canPop: !busy,
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.84,
              padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + bottomInset),
            decoration: BoxDecoration(
              color: ctx.cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: ctx.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${_memberDisplayName(member)} · Pending Breakdown',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: ctx.textPrimary)),
                          Text('${group['group_name']} · #${member['ticket_number']}',
                              style: TextStyle(fontSize: 11, color: ctx.textMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : () => Navigator.pop(ctx),
                      icon: Icon(LucideIcons.x, color: ctx.textMuted),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                          children: [
                            ...pendingDates.map((raw) {
                              final d = raw as Map<String, dynamic>;
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text('${d['label'] ?? AppDateUtils.formatDate(d['date'])}',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                        color: ctx.textPrimary)),
                                subtitle: Text(
                                  'Paid: ${AppDateUtils.formatCurrency(d['paid_amount'])} / ${AppDateUtils.formatCurrency(d['due_amount'])}',
                                  style: TextStyle(fontSize: 11, color: ctx.textMuted),
                                ),
                                trailing: Text(
                                  AppDateUtils.formatCurrency(d['pending_amount']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800, color: AppColors.rose600),
                                ),
                              );
                            }),
                            const Divider(height: 20),
                            if (err.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(err,
                                    style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                              ),
                            TextField(
                              controller: amtCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Recover Amount (₹) *'),
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: method,
                              decoration: const InputDecoration(labelText: 'Mode'),
                              items: const [
                                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                                DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('Bank')),
                              ],
                              onChanged: (v) => setModalState(() => method = v ?? 'CASH'),
                            ),
                            if (method != 'CASH') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: refCtrl,
                                decoration: const InputDecoration(labelText: 'UTR Reference'),
                              ),
                            ],
                            const SizedBox(height: 10),
                            TextField(
                              controller: notesCtrl,
                              decoration: const InputDecoration(labelText: 'Recovery Note'),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      final val = double.tryParse(amtCtrl.text.trim()) ?? 0;
                                      if (val <= 0) {
                                        setModalState(() =>
                                            err = 'Please enter a valid positive collection amount.');
                                        return;
                                      }
                                      setModalState(() {
                                        busy = true;
                                        err = '';
                                      });
                                      try {
                                        final res = await DioClient.instance.post(
                                          '/agent/collections',
                                          data: {
                                            'group_id': int.tryParse('${group['id']}'),
                                            'member_id': int.tryParse('${member['member_id']}'),
                                            'amount': val,
                                            'payment_method': method,
                                            'payment_reference': refCtrl.text.trim().isEmpty
                                                ? null
                                                : refCtrl.text.trim(),
                                            'collection_date': AppDateUtils.getServerYMD(),
                                            'notes': notesCtrl.text.trim().isNotEmpty
                                                ? '[PENDING_RECOVERY] ${notesCtrl.text.trim()}'
                                                : '[PENDING_RECOVERY] Overdue settlement',
                                            'allow_off_cycle': true,
                                            'allow_advance': true,
                                          },
                                        );
                                        if (res.data is Map && res.data['success'] == true) {
                                          final rcp = Map<String, dynamic>.from(
                                              (res.data['receipt'] as Map?) ?? {});
                                          final user = ref.read(authProvider).user;
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          await _loadAll(quiet: true);
                                          if (mounted) {
                                            _openReceiptModal({
                                              ...rcp,
                                              'groupName': group['group_name'],
                                              'groupCode': group['group_code'],
                                              'memberName': _memberDisplayName(member),
                                              'memberPhone': member['phone'] ?? '',
                                              'agentName': user?.fullName ?? 'Field Agent',
                                            });
                                          }
                                        }
                                      } catch (e) {
                                        setModalState(() {
                                          busy = false;
                                          err = FriendlyError.getMessage(
                                              e, 'Failed to record collection. Please check details and try again.');
                                        });
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.emerald600,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(LucideIcons.circleCheck, size: 16),
                              label: const Text('Record Overdue Settlement'),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    refCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _openDaySubmitModal() async {
    final notesCtrl = TextEditingController(
      text: _currentDaySubmission?['agent_notes']?.toString() ?? '',
    );
    bool busy = false;
    String err = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          final liveCash = _toNum(_summary['todayCash']);
          final liveUpi = _toNum(_summary['todayUpi'] ?? _summary['todayOnline']);
          final liveTotal = _toNum(_summary['todayTotal']);
          final shiftSubmitted = !(_dayPreviewData?['hasAdditionalWork'] == true) &&
              (_currentDaySubmission?['status'] == 'PENDING_APPROVAL' ||
                  _currentDaySubmission?['status'] == 'APPROVED');

          return Container(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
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
                      const Icon(LucideIcons.send, size: 18, color: AppColors.amber600),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('End-of-Day Handover',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary)),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  Text(
                    "Submit today's collected cash & UPI breakdown to Admin for physical cash counting and formal day closing.",
                    style: TextStyle(fontSize: 12, color: ctx.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ctx.wellBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ctx.cardBorder),
                    ),
                    child: Column(
                      children: [
                        _kv('Shift Date', AppDateUtils.formatDate(_daySubmitDate)),
                        _kv('Cash Handover', AppDateUtils.formatCurrency(liveCash)),
                        _kv('UPI / Digital', AppDateUtils.formatCurrency(liveUpi)),
                        _kv('Total Gross', AppDateUtils.formatCurrency(liveTotal)),
                      ],
                    ),
                  ),
                  if (_unsubmittedDays.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.amber600.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_unsubmittedDays.length} previous unsubmitted day shift(s) pending.',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber600),
                            ),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () async {
                                    setModalState(() => busy = true);
                                    try {
                                      int count = 0;
                                      for (final u in _unsubmittedDays) {
                                        final d = u['work_date']?.toString() ?? '';
                                        await DioClient.instance.post('/agent/day-submit', data: {
                                          'work_date': d,
                                          'agent_notes':
                                              'Submitted in batch for ${AppDateUtils.formatDate(d)}. Separate verified accounting ledger.',
                                        });
                                        count++;
                                      }
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      if (mounted) {
                                        ToastBanner.show(
                                          context,
                                          title: 'Past Shifts Submitted',
                                          message:
                                              'Successfully submitted $count previous day shifts for Admin verification.',
                                          type: ToastType.success,
                                        );
                                        _loadAll(quiet: true);
                                      }
                                    } catch (e) {
                                      setModalState(() {
                                        busy = false;
                                        err = FriendlyError.getMessage(
                                            e, 'Failed submitting past shifts.');
                                      });
                                    }
                                  },
                            child: const Text('Submit All'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (err.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(err, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Cash Handover Notes',
                      hintText: 'Denomination notes or shift remarks...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            widget.onNavigate('/agent/day-closing');
                          },
                          child: const Text('Full Day Closing'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: busy || shiftSubmitted
                              ? null
                              : () async {
                                  final ok = await ConfirmModal.show(
                                    ctx,
                                    title: 'Confirm End-of-Day Submission',
                                    message:
                                        'Submit ${AppDateUtils.formatCurrency(liveCash)} Cash & ${AppDateUtils.formatCurrency(liveUpi)} UPI for Admin verification?',
                                    confirmLabel: 'Submit Day Work',
                                    variant: ConfirmVariant.warning,
                                  );
                                  if (ok != true) return;
                                  setModalState(() {
                                    busy = true;
                                    err = '';
                                  });
                                  try {
                                    final res = await DioClient.instance.post(
                                      '/agent/day-submit',
                                      data: {
                                        'work_date': _daySubmitDate,
                                        'agent_notes': notesCtrl.text.trim(),
                                      },
                                    );
                                    if (res.data is Map && res.data['success'] == true) {
                                      final msg = res.data['message']?.toString() ??
                                          'Day work submitted successfully for Admin counting and closing.';
                                      if (ctx.mounted) Navigator.pop(ctx);
                                      if (mounted) {
                                        ToastBanner.show(context,
                                            title: 'Day Submitted',
                                            message: msg,
                                            type: ToastType.success);
                                        _loadAll(quiet: true);
                                      }
                                    }
                                  } catch (e) {
                                    setModalState(() {
                                      busy = false;
                                      err = FriendlyError.getMessage(
                                          e, 'Failed to submit day work. Please try again.');
                                    });
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.amber600,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.send, size: 15),
                          label: Text(shiftSubmitted ? 'Submitted' : 'Submit Work'),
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

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final tab = widget.defaultTab;

    final todayCash = _toNum(_summary['todayCash']);
    final todayUpi = _toNum(_summary['todayUpi'] ?? _summary['todayOnline']);
    final todayTotal = _toNum(_summary['todayTotal']);
    final todayAdvance = _toNum(_summary['todayAdvanceTotal']);
    final todayNormal = _summary['todayNormalTotal'] != null
        ? _toNum(_summary['todayNormalTotal'])
        : (todayTotal - todayAdvance).clamp(0, double.infinity);

    return RefreshIndicator(
      onRefresh: () => _loadAll(quiet: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          // Agent Identity Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1D4ED8), Color(0xFF4338CA)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      child: const Icon(LucideIcons.userCheck, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'Collection Agent',
                            style: const TextStyle(
                                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          Text(
                            '${_groups.length} Assigned Routes · ${_summary['totalCollectionsCount'] ?? 0} receipts issued',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.85), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshing ? null : () => _loadAll(quiet: true),
                      icon: _refreshing
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(LucideIcons.refreshCw, color: Colors.white, size: 17),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _openCollectModal(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.emerald600,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(LucideIcons.circlePlus, size: 15),
                      label: const Text('Record Collection', style: TextStyle(fontSize: 11)),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => widget.onNavigate('/agent/day-closing'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.amber600,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(LucideIcons.banknote, size: 15),
                      label: const Text('Day Closing', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Holiday Banner
          if (_holidayInfo?['isHoliday'] == true) ...[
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
                  const Icon(LucideIcons.treePalm, color: AppColors.amber600, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '🌴 ${_holidayInfo!['title'] ?? 'Official Company Holiday'} — Daily collections pause cleanly with duration preserved.',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.amber600),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          // Today Strip
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _stripCard('Cash Handover', AppDateUtils.formatCurrency(todayCash), AppColors.emerald600),
                _stripCard('UPI / Online', AppDateUtils.formatCurrency(todayUpi), AppColors.purple500),
                _stripCard("Today's Normal", AppDateUtils.formatCurrency(todayNormal), AppColors.blue600),
                _stripCard('Receipts', '${_summary['totalCollectionsCount'] ?? 0}', AppColors.indigo500),
                _stripCard(
                  'Shift Status',
                  _holidayInfo?['isHoliday'] == true ? 'Holiday Off' : 'Active Duty',
                  AppColors.teal600,
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 5 Tab Switcher Strip
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ('tasks', "Today's Tasks", '/agent/tasks'),
                ('routes', 'Chit Routes', '/agent/routes'),
                ('pending-dues', 'Pending Dues', '/agent/pending-dues'),
                ('history', 'History', '/agent/history'),
                ('profile', 'Profile', '/agent/profile'),
              ].map((t) {
                final active = tab == t.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      t.$2,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: active,
                    selectedColor: AppColors.blue600,
                    backgroundColor: context.wellBg,
                    onSelected: (_) => widget.onNavigate(t.$3),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (tab == 'routes')
            _buildRoutesTab()
          else if (tab == 'pending-dues')
            _buildPendingDuesTab()
          else if (tab == 'history')
            _buildHistoryTab()
          else if (tab == 'profile')
            _buildProfileTab()
          else
            _buildTasksTab(),
        ],
      ),
    );
  }

  Widget _buildTasksTab() {
    final groupedTasks = <Map<String, dynamic>>[];
    for (final rawGrp in _groups.whereType<Map<String, dynamic>>()) {
      final isDaily = rawGrp['frequency'] == 'DAILY';
      if (_scheduleViewMode == 'TODAY_SCHEDULED' &&
          !isDaily &&
          rawGrp['is_due_today'] != true &&
          rawGrp['is_deadline_today'] != true) {
        continue;
      }
      if (_taskFrequencyFilter != 'ALL' && rawGrp['frequency'] != _taskFrequencyFilter) {
        continue;
      }
      if (_taskChitFilter != 'ALL' && '${rawGrp['id']}' != _taskChitFilter) {
        continue;
      }

      final q = _taskSearch.trim().toLowerCase();
      final mems = _members.whereType<Map<String, dynamic>>().where((m) {
        if ('${m['group_id']}' != '${rawGrp['id']}') return false;
        final isPaid = m['is_paid'] == true;
        final adminPaid = _isAdminPaid(m);
        final hasRemark = (m['today_notes']?.toString().isNotEmpty ?? false) &&
            m['today_notes'] != 'Awaiting payment';

        if (_taskFilter == 'PENDING' && (isPaid || adminPaid)) return false;
        if (_taskFilter == 'COMPLETED' && !isPaid) return false;
        if (_taskFilter == 'ADMIN_PAID' && !adminPaid) return false;
        if (_taskFilter == 'REMARKS' && !hasRemark) return false;

        if (q.isEmpty) return true;
        return '${_memberDisplayName(m)} ${m['phone']} ${m['ticket_number']} ${rawGrp['group_name']}'
            .toLowerCase()
            .contains(q);
      }).toList();

      if (mems.isNotEmpty) {
        groupedTasks.add({'group': rawGrp, 'members': mems});
      }
    }

    final total = groupedTasks.length;
    final s = ((_tasksGroupPage - 1) * _tasksGroupPageSize).clamp(0, total);
    final e = (s + _tasksGroupPageSize).clamp(0, total);
    final pageGroups = groupedTasks.sublist(s, e);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ('ALL', 'All Stops'),
              ('PENDING', 'Pending'),
              ('COMPLETED', 'Collected'),
              ('ADMIN_PAID', 'Paid to Admin'),
              ('REMARKS', 'With Remarks'),
            ].map((o) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                    selected: _taskFilter == o.$1,
                    onSelected: (_) => setState(() {
                      _taskFilter = o.$1;
                      _tasksGroupPage = 1;
                    }),
                  ),
                )).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _taskFrequencyFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Frequency', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Freq')),
                  DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                  DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                ],
                onChanged: (v) => setState(() {
                  _taskFrequencyFilter = v ?? 'ALL';
                  _tasksGroupPage = 1;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _scheduleViewMode,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Schedule', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Open')),
                  DropdownMenuItem(value: 'TODAY_SCHEDULED', child: Text('Strict Due Today')),
                ],
                onChanged: (v) => setState(() {
                  _scheduleViewMode = v ?? 'ALL';
                  _tasksGroupPage = 1;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() {
            _taskSearch = v;
            _tasksGroupPage = 1;
          }),
          decoration: InputDecoration(
            hintText: 'Search member, phone, ticket #, or chit...',
            prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        if (pageGroups.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.cardBorder),
            ),
            child: Center(
              child: Text('No stops match your current task filter.',
                  style: TextStyle(fontSize: 12, color: context.textMuted)),
            ),
          )
        else ...[
          ...pageGroups.map((entry) {
            final grp = entry['group'] as Map<String, dynamic>;
            final mems = entry['members'] as List<Map<String, dynamic>>;
            final collapsed = _collapsedTaskGroups.contains(grp['id']);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: Column(
                children: [
                  InkWell(
                    onTap: () => setState(() {
                      if (collapsed) {
                        _collapsedTaskGroups.remove(grp['id']);
                      } else {
                        _collapsedTaskGroups.add(grp['id']);
                      }
                    }),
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
                                  '${grp['group_name']} (${grp['group_code'] ?? ''})',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: context.textPrimary),
                                ),
                                Text(
                                  '${grp['frequency']} · ₹${grp['installment_amount']} · ${mems.length} stops',
                                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            collapsed ? LucideIcons.chevronDown : LucideIcons.chevronUp,
                            size: 18,
                            color: context.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!collapsed)
                    ...mems.map((m) => _buildTaskMemberTile(grp, m)),
                ],
              ),
            );
          }),
          if (total > _tasksGroupPageSize)
            PaginationBar(
              currentPage: _tasksGroupPage,
              totalItems: total,
              pageSize: _tasksGroupPageSize,
              onPageChange: (p) => setState(() => _tasksGroupPage = p),
              onPageSizeChange: (sz) => setState(() {
                _tasksGroupPageSize = sz;
                _tasksGroupPage = 1;
              }),
            ),
        ],
        const SizedBox(height: 12),
        // Handover Reminder Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.amber600.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.amber500.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.packageCheck, color: AppColors.amber600),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ensure physical cash on hand (${AppDateUtils.formatCurrency(_summary['todayCash'])}) is handed over via Day Closing.',
                  style: TextStyle(fontSize: 11, color: context.textPrimary),
                ),
              ),
              TextButton(
                onPressed: _openDaySubmitModal,
                child: const Text('Submit Shift'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTaskMemberTile(Map<String, dynamic> grp, Map<String, dynamic> m) {
    final isPaid = m['is_paid'] == true;
    final adminPaid = _isAdminPaid(m);
    final editStatus = m['edit_request']?['status']?.toString();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openMemberInfoModal(grp, m),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: isPaid || adminPaid
                      ? AppColors.emerald600.withOpacity(0.16)
                      : AppColors.rose600.withOpacity(0.14),
                  child: Text(
                    '#${m['ticket_number'] ?? ''}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: isPaid || adminPaid ? AppColors.emerald600 : AppColors.rose600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _memberDisplayName(m),
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary),
                      ),
                      Text(
                        '${m['phone'] ?? 'No phone'}${_toNum(m['collected_amount']) > 0 ? ' · Paid ${AppDateUtils.formatCurrency(m['collected_amount'])}' : ''}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (adminPaid)
                  _pillBadge('Admin Paid', AppColors.purple500)
                else if (isPaid)
                  _pillBadge('Collected', AppColors.emerald600)
                else
                  _pillBadge('Pending', AppColors.rose600),
              ],
            ),
          ),
          if ((m['today_notes']?.toString().isNotEmpty ?? false) &&
              m['today_notes'] != 'Awaiting payment') ...[
            const SizedBox(height: 5),
            Text('Note: ${m['today_notes']}',
                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.amber600)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!isPaid && !adminPaid)
                ElevatedButton.icon(
                  onPressed: () => _openCollectModal(presetGroup: grp, presetMember: m),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald600,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(LucideIcons.wallet, size: 13),
                  label: const Text('Collect', style: TextStyle(fontSize: 11)),
                ),
              if (!isPaid && !adminPaid)
                OutlinedButton.icon(
                  onPressed: () => _openNoteModal(grp, m),
                  icon: const Icon(LucideIcons.messageSquare, size: 13),
                  label: const Text('Add Note', style: TextStyle(fontSize: 11)),
                ),
              if (isPaid && !adminPaid) ...[
                OutlinedButton.icon(
                  onPressed: () => _openReceiptModal({
                    'receiptNumber': m['receipt_number'] ?? 'REC-ISSUED',
                    'amount': m['collected_amount'] ?? grp['installment_amount'],
                    'groupName': grp['group_name'],
                    'groupCode': grp['group_code'],
                    'memberName': _memberDisplayName(m),
                    'memberPhone': m['phone'] ?? '',
                    'paymentMethod': m['payment_method'] ?? 'CASH',
                    'agentName': ref.read(authProvider).user?.fullName ?? 'Field Agent',
                  }),
                  icon: const Icon(LucideIcons.receipt, size: 13),
                  label: const Text('Receipt', style: TextStyle(fontSize: 11)),
                ),
                if (editStatus == 'APPROVED')
                  ElevatedButton.icon(
                    onPressed: () => _openApplyEditModal(grp, m),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.amber600, foregroundColor: Colors.white),
                    icon: const Icon(LucideIcons.squarePen, size: 13),
                    label: const Text('Apply Edit', style: TextStyle(fontSize: 11)),
                  )
                else if (editStatus == 'PENDING')
                  _pillBadge('Edit Pending', AppColors.amber600)
                else
                  OutlinedButton.icon(
                    onPressed: () => _openRequestEditModal(grp, m),
                    icon: const Icon(LucideIcons.filePenLine, size: 13),
                    label: const Text('Request Edit', style: TextStyle(fontSize: 11)),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRoutesTab() {
    final filtered = _groups.whereType<Map<String, dynamic>>().where((g) {
      final isDaily = g['frequency'] == 'DAILY';
      if (_routeCategoryFilter == 'DAILY_CHIT') return isDaily;
      if (_routeCategoryFilter == 'MONTHLY_CHIT') return !isDaily;
      return true;
    }).toList();

    final total = filtered.length;
    final s = ((_routesPage - 1) * _routesPageSize).clamp(0, total);
    final e = (s + _routesPageSize).clamp(0, total);
    final pageItems = filtered.sublist(s, e);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ('ALL', 'All Chits'),
            ('DAILY_CHIT', 'Daily Chits'),
            ('MONTHLY_CHIT', 'Monthly Chits'),
          ].map((o) => ChoiceChip(
                label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                selected: _routeCategoryFilter == o.$1,
                onSelected: (_) => setState(() {
                  _routeCategoryFilter = o.$1;
                  _routesPage = 1;
                }),
              )).toList(),
        ),
        const SizedBox(height: 10),
        ...pageItems.map((grp) {
          final mems = _members
              .whereType<Map<String, dynamic>>()
              .where((m) => '${m['group_id']}' == '${grp['id']}')
              .toList();
          final paidCount = mems.where((m) => m['is_paid'] == true).length;
          final expanded = !_collapsedRoutes.contains(grp['id']);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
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
                  onTap: () => setState(() {
                    if (expanded) {
                      _collapsedRoutes.add(grp['id']);
                    } else {
                      _collapsedRoutes.remove(grp['id']);
                    }
                  }),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${grp['group_name']} (${grp['group_code'] ?? ''})',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: context.textPrimary),
                            ),
                            Text(
                              '${grp['location_name'] ?? grp['route_name'] ?? 'Assigned Route'} · ${mems.length} Members ($paidCount Paid)',
                              style: TextStyle(fontSize: 11, color: context.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppDateUtils.formatCurrency(grp['installment_amount']),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.blue600),
                      ),
                    ],
                  ),
                ),
                if (expanded && mems.isNotEmpty) ...[
                  const Divider(height: 18),
                  ...mems.map((m) => _buildTaskMemberTile(grp, m)),
                ],
              ],
            ),
          );
        }),
        if (total > _routesPageSize)
          PaginationBar(
            currentPage: _routesPage,
            totalItems: total,
            pageSize: _routesPageSize,
            onPageChange: (p) => setState(() => _routesPage = p),
            onPageSizeChange: (sz) => setState(() {
              _routesPageSize = sz;
              _routesPage = 1;
            }),
          ),
      ],
    );
  }

  Widget _buildPendingDuesTab() {
    final pendingList = <Map<String, dynamic>>[];
    for (final rawGrp in _groups.whereType<Map<String, dynamic>>()) {
      final overdue = _members.whereType<Map<String, dynamic>>().where((m) {
        if ('${m['group_id']}' != '${rawGrp['id']}') return false;
        return _toNum(m['remaining_balance']) > 0 || m['is_paid'] != true;
      }).toList();
      final totalPend = overdue.fold<double>(
        0,
        (s, m) => s + (_toNum(m['remaining_balance']) > 0
            ? _toNum(m['remaining_balance'])
            : _toNum(rawGrp['installment_amount'])),
      );
      if (overdue.isNotEmpty && totalPend > 0) {
        pendingList.add({
          'group': rawGrp,
          'overdue': overdue,
          'totalPending': totalPend,
        });
      }
    }

    final q = _pendingChitSearch.trim().toLowerCase();
    final filtered = pendingList.where((item) {
      final grp = item['group'] as Map<String, dynamic>;
      if (_pendingFrequencyFilter != 'ALL' && grp['frequency'] != _pendingFrequencyFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return '${grp['group_name']} ${grp['group_code']} ${grp['location_name']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    if (_pendingSort == 'HIGHEST_DUE') {
      filtered.sort(
          (a, b) => (b['totalPending'] as double).compareTo(a['totalPending'] as double));
    } else if (_pendingSort == 'MOST_MEMBERS') {
      filtered.sort((a, b) =>
          (b['overdue'] as List).length.compareTo((a['overdue'] as List).length));
    } else {
      filtered.sort((a, b) => '${a['group']['group_name']}'.compareTo('${b['group']['group_name']}'));
    }

    final totalDueAll =
        pendingList.fold<double>(0, (s, i) => s + (i['totalPending'] as double));
    final totalOverdueMembers =
        pendingList.fold<int>(0, (s, i) => s + (i['overdue'] as List).length);

    final total = filtered.length;
    final s = ((_pendingChitsPage - 1) * _pendingChitsPageSize).clamp(0, total);
    final e = (s + _pendingChitsPageSize).clamp(0, total);
    final pageItems = filtered.sublist(s, e);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
                child: _stripCard(
                    'Total Overdue', AppDateUtils.formatCurrency(totalDueAll), AppColors.rose600)),
            Expanded(
                child: _stripCard(
                    'Pending Chits', '${pendingList.length}', AppColors.amber600)),
            Expanded(
                child: _stripCard(
                    'Overdue Stops', '$totalOverdueMembers', AppColors.blue600)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _pendingFrequencyFilter,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Frequency', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Freq')),
                  DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                  DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                ],
                onChanged: (v) => setState(() {
                  _pendingFrequencyFilter = v ?? 'ALL';
                  _pendingChitsPage = 1;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _pendingSort,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Sort', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'HIGHEST_DUE', child: Text('Highest Due')),
                  DropdownMenuItem(value: 'MOST_MEMBERS', child: Text('Most Unpaid')),
                  DropdownMenuItem(value: 'NAME_ASC', child: Text('Name A-Z')),
                ],
                onChanged: (v) => setState(() => _pendingSort = v ?? 'HIGHEST_DUE'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          textInputAction: TextInputAction.search,
          onChanged: (v) => setState(() {
            _pendingChitSearch = v;
            _pendingChitsPage = 1;
          }),
          decoration: InputDecoration(
            hintText: 'Search pending chit scheme...',
            prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        if (pageItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.cardBorder),
            ),
            child: const Center(child: Text('No overdue dues found.')),
          )
        else ...[
          ...pageItems.map((item) {
            final grp = item['group'] as Map<String, dynamic>;
            final overdue = item['overdue'] as List<Map<String, dynamic>>;
            final amt = item['totalPending'] as double;
            return InkWell(
              onTap: () => _openPendingGroupMembersModal(grp, overdue),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${grp['group_name']} (${grp['group_code'] ?? ''})',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: context.textPrimary),
                          ),
                          Text(
                            '${grp['frequency']} · ${overdue.length} unpaid subscribers',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppDateUtils.formatCurrency(amt),
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 15, color: AppColors.rose600),
                        ),
                        const Text('Tap to collect >',
                            style: TextStyle(fontSize: 10, color: AppColors.blue500)),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          if (total > _pendingChitsPageSize)
            PaginationBar(
              currentPage: _pendingChitsPage,
              totalItems: total,
              pageSize: _pendingChitsPageSize,
              onPageChange: (p) => setState(() => _pendingChitsPage = p),
              onPageSizeChange: (sz) => setState(() {
                _pendingChitsPageSize = sz;
                _pendingChitsPage = 1;
              }),
            ),
        ],
      ],
    );
  }

  Widget _buildHistoryTab() {
    final list = _recentCollections.whereType<Map<String, dynamic>>().toList();
    final total = list.length;
    final s = ((_historyPage - 1) * _historyPageSize).clamp(0, total);
    final e = (s + _historyPageSize).clamp(0, total);
    final pageItems = list.sublist(s, e);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pageItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.cardBorder),
            ),
            child: const Center(child: Text('No collection receipts recorded yet.')),
          )
        else ...[
          ...pageItems.map((c) => InkWell(
                onTap: () => _openReceiptModal({
                  ...c,
                  'receiptNumber': c['receipt_number'],
                  'memberName': c['member_name'],
                  'groupName': c['group_name'],
                  'paymentMethod': c['payment_method'],
                  'collectionDate': c['collection_date'],
                }),
                borderRadius: BorderRadius.circular(16),
                child: Container(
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
                            Text(
                              '${c['receipt_number'] ?? '-'} · ${c['member_name'] ?? ''}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: context.textPrimary),
                            ),
                            Text(
                              '${c['group_name'] ?? ''} · ${AppDateUtils.formatDate(c['collection_date'])} · ${c['payment_method'] ?? 'CASH'}',
                              style: TextStyle(fontSize: 11, color: context.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        AppDateUtils.formatCurrency(c['amount']),
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14, color: AppColors.emerald600),
                      ),
                    ],
                  ),
                ),
              )),
          PaginationBar(
            currentPage: _historyPage,
            totalItems: total,
            pageSize: _historyPageSize,
            onPageChange: (p) => setState(() => _historyPage = p),
            onPageSizeChange: (sz) => setState(() {
              _historyPageSize = sz;
              _historyPage = 1;
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildProfileTab() {
    final user = ref.read(authProvider).user;
    final filtered = _groups.whereType<Map<String, dynamic>>().where((g) {
      final isDaily = g['frequency'] == 'DAILY';
      if (_profileChitFilter == 'DAILY') return isDaily;
      if (_profileChitFilter == 'DOUBLE') return isDaily && g['chit_type'] == 'DOUBLE_CHIT';
      if (_profileChitFilter == 'AUCTION') return !isDaily;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Identity Dossier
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
              Text('Agent Profile',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15, color: context.textPrimary)),
              const Divider(height: 16),
              _kv('Full Name', user?.fullName ?? 'Agent'),
              _kv('Username', '@${user?.username ?? ''}'),
              _kv('Phone', user?.phone ?? 'Not specified'),
              _kv('Help Desk', AppConfig.helpDeskPhone),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => WhatsAppUtils.dialPhone(context, AppConfig.helpDeskPhone),
                      icon: const Icon(LucideIcons.phoneCall, size: 14),
                      label: const Text('Help Desk', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => DeviceActions.printKeyValueDocument(
                        context: context,
                        title: 'ChitFund Pro — Agent Day Sheet',
                        subtitle: '${user?.fullName ?? 'Agent'} · ${AppDateUtils.formatDate(DateTime.now())}',
                        summaryRows: [
                          MapEntry('Cash Handover', AppDateUtils.formatCurrency(_summary['todayCash'])),
                          MapEntry('UPI / Online', AppDateUtils.formatCurrency(_summary['todayUpi'] ?? _summary['todayOnline'])),
                          MapEntry('Gross Total', AppDateUtils.formatCurrency(_summary['todayTotal'])),
                          MapEntry('Receipts', '${_summary['totalCollectionsCount'] ?? 0}'),
                        ],
                      ),
                      icon: const Icon(LucideIcons.printer, size: 14),
                      label: const Text('Print Day Sheet', style: TextStyle(fontSize: 11)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Separated Per-Chit Scheme Directory
        Wrap(
          spacing: 6,
          children: [
            ('ALL', 'All Chits'),
            ('DAILY', 'Daily'),
            ('DOUBLE', 'Double'),
            ('AUCTION', 'Monthly'),
          ].map((o) => ChoiceChip(
                label: Text(o.$2, style: const TextStyle(fontSize: 11)),
                selected: _profileChitFilter == o.$1,
                onSelected: (_) => setState(() => _profileChitFilter = o.$1),
              )).toList(),
        ),
        const SizedBox(height: 8),
        ...filtered.map((g) {
          final isExp = _expandedProfileChitId == g['id'];
          final mems = _members
              .whereType<Map<String, dynamic>>()
              .where((m) => '${m['group_id']}' == '${g['id']}')
              .toList();
          final collected = mems.fold<double>(0, (s, m) => s + _toNum(m['collected_amount']));
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.cardBorder),
            ),
            child: InkWell(
              onTap: () => setState(() => _expandedProfileChitId = isExp ? null : g['id']),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${g['group_name']} (${g['group_code'] ?? ''})',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary),
                        ),
                      ),
                      Text(
                        AppDateUtils.formatCurrency(collected),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: AppColors.emerald600),
                      ),
                    ],
                  ),
                  if (isExp) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Subscribers: ${mems.length} · Installment: ${AppDateUtils.formatCurrency(g['installment_amount'])} · ${g['frequency']}',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 12),
        // End-of-Day Protocol Card
        ElevatedButton.icon(
          onPressed: _openDaySubmitModal,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.amber600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(LucideIcons.send, size: 16),
          label: const Text('Submit End-of-Day Handover'),
        ),
      ],
    );
  }

  Widget _stripCard(String label, String val, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          const SizedBox(height: 2),
          Text(
            val,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _pillBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
    );
  }
}
