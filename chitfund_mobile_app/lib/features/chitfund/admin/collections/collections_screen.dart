import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with CollectionsPage in frontend/src/pages/ModulePages.jsx
class CollectionsScreen extends StatefulWidget {
  final int? prefillGroupId;
  final int? prefillMemberId;
  final String? prefillDate;
  final double? prefillAmount;

  const CollectionsScreen({
    super.key,
    this.prefillGroupId,
    this.prefillMemberId,
    this.prefillDate,
    this.prefillAmount,
  });

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  String _subTab = 'tasks'; // tasks | ledger
  String _taskFilter = 'ALL'; // ALL, PENDING, COLLECTED, DAILY, MONTHLY, COVERED
  String _search = '';

  List<Map<String, dynamic>> _tasksGroups = [];
  List<Map<String, dynamic>> _collections = [];
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _members = [];

  bool _loading = true;
  int _tasksPage = 1;
  int _ledgerPage = 1;
  int _pageSize = 10;
  final Set<int> _expandedGroupIds = {};
  Map<String, dynamic>? _lastReceiptBanner;

  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData().then((_) {
      if (!mounted) return;
      if (widget.prefillGroupId != null && widget.prefillMemberId != null) {
        _openRecordPaymentModal(
          groupId: widget.prefillGroupId,
          memberId: widget.prefillMemberId,
          date: widget.prefillDate,
          amount: widget.prefillAmount,
        );
      } else if (widget.prefillGroupId != null) {
        setState(() {
          _expandedGroupIds.add(widget.prefillGroupId!);
          _subTab = 'tasks';
        });
      }
    });
    _unsub = SocketService.instance.subscribe(['collections', 'groups', 'members'], (_) => _loadData(silent: true));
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
        DioClient.instance.get<dynamic>('/admin/collections/tasks'),
        DioClient.instance.get<dynamic>('/admin/collections'),
        DioClient.instance.get<dynamic>('/admin/groups'),
        DioClient.instance.get<dynamic>('/admin/members'),
      ]);
      if (mounted) {
        setState(() {
          final tData = res[0].data;
          _tasksGroups = ((tData is Map ? (tData['data']?['groups'] ?? tData['data']) : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _collections = ((res[1].data is Map ? res[1].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _groups = ((res[2].data is Map ? res[2].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _members = ((res[3].data is Map ? res[3].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRecordPaymentModal({
    int? groupId,
    int? memberId,
    String? date,
    double? amount,
  }) async {
    int? selGroup = groupId ?? (_groups.isNotEmpty ? int.tryParse('${_groups.first['id']}') : null);
    int? selMember = memberId;
    final amtCtrl = TextEditingController(text: amount != null ? amount.toStringAsFixed(0) : '');
    final dateCtrl = TextEditingController(text: date ?? AppDateUtils.getServerYMD());
    String method = 'CASH';
    final utrCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool submitting = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.modal))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final validGroups = _groups.map((g) => int.tryParse('${g['id']}')).whereType<int>().toSet();
          final validMembers = _members.map((m) => int.tryParse('${m['id']}')).whereType<int>().toSet();
          final safeGroup = (selGroup != null && validGroups.contains(selGroup)) ? selGroup : null;
          final safeMember = (selMember != null && validMembers.contains(selMember)) ? selMember : null;

          return PopScope(
            canPop: !submitting,
            child: Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.lg + 2, AppSpacing.lg, AppSpacing.lg + 2, MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Collect',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        IconButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(), icon: Icon(LucideIcons.x, color: context.textMuted)),
                      ],
                    ),
                    if (formErr != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.rose500.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
                        ),
                        child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: safeGroup,
                      decoration: const InputDecoration(labelText: 'Select Chit Scheme *'),
                      items: _groups
                          .map((g) => DropdownMenuItem(
                                value: int.tryParse('${g['id']}'),
                                child: Text('${g['group_name']} (${g['group_code']})', overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) {
                        setS(() {
                          selGroup = v;
                          formErr = null;
                          final g = _groups.where((e) => int.tryParse('${e['id']}') == v).firstOrNull;
                          if (g != null && amtCtrl.text.isEmpty) {
                            amtCtrl.text = '${g['installment_amount'] ?? ''}';
                          }
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: safeMember,
                      decoration: const InputDecoration(labelText: 'Select Member *'),
                      items: _members
                          .map((m) => DropdownMenuItem(
                                value: int.tryParse('${m['id']}'),
                                child: Text('${m['full_name']}${(m['phone']?.toString().trim().isNotEmpty ?? false) ? ' · ${m['phone']}' : ''}', overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) => setS(() {
                        selMember = v;
                        formErr = null;
                      }),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (safeMember != null) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            final m = _members.where((e) => int.tryParse('${e['id']}') == safeMember).firstOrNull;
                            final g = _groups.where((e) => int.tryParse('${e['id']}') == safeGroup).firstOrNull;
                            final txt = WhatsAppUtils.getPaymentReminderText(
                              memberName: m?['full_name']?.toString(),
                              groupName: g?['group_name']?.toString(),
                              groupCode: g?['group_code']?.toString(),
                              amount: amtCtrl.text,
                              date: dateCtrl.text,
                            );
                            WhatsAppUtils.sendMessage(context, m?['phone']?.toString(), txt);
                          },
                          icon: const Icon(LucideIcons.messageCircle, size: 14, color: AppColors.emerald500),
                          label: const Text('Send WhatsApp Reminder', style: TextStyle(fontSize: 12, color: AppColors.emerald500)),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: amtCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Amount (₹) *'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: dateCtrl,
                            readOnly: true,
                            onTap: () async {
                              final p = await showDatePicker(
                                context: context,
                                initialDate: DateTime.tryParse(dateCtrl.text) ?? AppDateUtils.getServerDateIST(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (p != null) setS(() => dateCtrl.text = AppDateUtils.ymd(p));
                            },
                            decoration: const InputDecoration(labelText: 'Date *', suffixIcon: Icon(LucideIcons.calendar, size: 15)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: method,
                      decoration: const InputDecoration(labelText: 'Payment Method *'),
                      items: const [
                        DropdownMenuItem(value: 'CASH', child: Text('CASH')),
                        DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                        DropdownMenuItem(value: 'BANK_TRANSFER', child: Text('BANK TRANSFER')),
                        DropdownMenuItem(value: 'CHEQUE', child: Text('CHEQUE')),
                      ],
                      onChanged: (v) => setS(() => method = v ?? 'CASH'),
                    ),
                    if (method != 'CASH') ...[
                      const SizedBox(height: AppSpacing.md),
                      TextField(controller: utrCtrl, decoration: const InputDecoration(labelText: 'UPI Reference / Transaction UTR')),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes / Remarks')),
                    const SizedBox(height: AppSpacing.lg),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () async {
                              final parsedAmt = double.tryParse(amtCtrl.text.trim());
                              if (safeGroup == null || safeMember == null || parsedAmt == null || parsedAmt <= 0) {
                                setS(() => formErr = 'Please select scheme, member, and enter a valid amount.');
                                return;
                              }
                              setS(() {
                                submitting = true;
                                formErr = null;
                              });
                              try {
                                final res = await DioClient.instance.post<dynamic>(
                                  '/admin/collections',
                                  data: {
                                    'group_id': safeGroup,
                                    'member_id': safeMember,
                                    'amount': parsedAmt,
                                    'collection_date': dateCtrl.text,
                                    'payment_method': method,
                                    'payment_reference': utrCtrl.text.trim(),
                                    'notes': notesCtrl.text.trim(),
                                  },
                                );
                                final rec = (res.data is Map && res.data['data'] is Map)
                                    ? Map<String, dynamic>.from(res.data['data'])
                                    : <String, dynamic>{
                                        'amount': parsedAmt,
                                        'paymentMethod': method,
                                        'date': dateCtrl.text,
                                      };
                                if (ctx.mounted) Navigator.of(ctx).pop();
                                if (mounted) {
                                  setState(() => _lastReceiptBanner = rec);
                                  ToastBanner.show(context, title: 'Payment Recorded', message: 'Receipt saved successfully.');
                                  _loadData();
                                }
                              } catch (e) {
                                setS(() {
                                  submitting = false;
                                  formErr = FriendlyError.getMessage(e, 'Failed to record collection.');
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                      child: Text(submitting ? 'Recording...' : 'Record Payment', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
    dateCtrl.dispose();
    utrCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredGroups = _tasksGroups.where((g) {
      final freq = (g['collection_frequency'] ?? g['frequency'] ?? 'DAILY').toString().toUpperCase();
      final mems = (g['members'] as List?)?.whereType<Map>().toList() ?? [];
      final hasPaid = mems.any((m) => m['is_paid_today'] == true || m['is_paid_today'] == 1);
      final hasPending = mems.any((m) => m['is_paid_today'] != true && m['is_paid_today'] != 1);
      final isCovered = (g['covering_agent_id'] ?? g['is_covered']) != null &&
          g['is_covered'] != false &&
          g['is_covered'] != 0;

      if (_taskFilter == 'DAILY' && freq != 'DAILY') return false;
      if (_taskFilter == 'MONTHLY' && freq == 'DAILY') return false;
      if (_taskFilter == 'PENDING' && !hasPending) return false;
      if (_taskFilter == 'COLLECTED' && !hasPaid) return false;
      if (_taskFilter == 'COVERED' && !isCovered) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.toLowerCase();
        return (g['group_name']?.toString().toLowerCase().contains(q) ?? false) ||
            (g['group_code']?.toString().toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();

    final filteredColls = _collections.where((c) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (c['member_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (c['receipt_number']?.toString().toLowerCase().contains(q) ?? false) ||
          (c['group_name']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();

    final pagedTasks = filteredGroups.skip((_tasksPage - 1) * _pageSize).take(_pageSize).toList();
    final pagedColls = filteredColls.skip((_ledgerPage - 1) * _pageSize).take(_pageSize).toList();

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 96),
        children: [
          if (_lastReceiptBanner != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.emerald500.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.emerald500.withOpacity(0.35)),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.circleCheck, color: AppColors.emerald500, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Last Receipt: ${AppDateUtils.formatCurrency(_lastReceiptBanner!['amount'] ?? 0)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.emerald500),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final txt = WhatsAppUtils.getReceiptText(_lastReceiptBanner!);
                      WhatsAppUtils.sendMessage(
                        context,
                        _lastReceiptBanner!['member_phone']?.toString(),
                        txt,
                        allowEmptyPhone: true,
                      );
                    },
                    icon: const Icon(LucideIcons.messageCircle, size: 14, color: AppColors.emerald500),
                    label: const Text('Share Receipt on WhatsApp', style: TextStyle(fontSize: 11, color: AppColors.emerald500)),
                  ),
                ],
              ),
            ),
          ],

          // Header + Subtabs
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: context.cardBorder)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Daily & Monthly Collections', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                    ElevatedButton.icon(
                      onPressed: () => _openRecordPaymentModal(),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white, elevation: 0),
                      icon: const Icon(LucideIcons.circlePlus, size: 15),
                      label: const Text('Collect', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Active Chit Schemes & Collections', overflow: TextOverflow.ellipsis),
                        selected: _subTab == 'tasks',
                        onSelected: (_) => setState(() => _subTab = 'tasks'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text('History & Receipts (${_collections.length})', overflow: TextOverflow.ellipsis),
                        selected: _subTab == 'ledger',
                        onSelected: (_) => setState(() => _subTab = 'ledger'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: _subTab == 'tasks' ? 'Search chit scheme...' : 'Search member, receipt #...',
                    prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                  ),
                ),
                if (_subTab == 'tasks') ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['ALL', 'PENDING', 'COLLECTED', 'DAILY', 'MONTHLY', 'COVERED'].map((f) {
                        final sel = _taskFilter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(f, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                            selected: sel,
                            selectedColor: AppColors.emerald600,
                            labelStyle: TextStyle(color: sel ? Colors.white : context.textBody),
                            onSelected: (_) => setState(() => _taskFilter = f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else if (_subTab == 'tasks') ...[
            ...pagedTasks.map((g) {
              final gid = int.tryParse('${g['id']}') ?? 0;
              final expanded = _expandedGroupIds.contains(gid);
              final mems = (g['members'] as List?)?.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() ?? [];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.cardBorder)),
                child: Column(
                  children: [
                    ListTile(
                      onTap: () => setState(() {
                        if (expanded) {
                          _expandedGroupIds.remove(gid);
                        } else {
                          _expandedGroupIds.add(gid);
                        }
                      }),
                      title: Text('${g['group_name']} (${g['group_code'] ?? ''})',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
                      subtitle: Text(
                        '${mems.length} subscribers · Installment: ${AppDateUtils.formatCurrency(g['installment_amount'] ?? 0)}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                      trailing: Icon(expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18, color: context.textMuted),
                    ),
                    if (expanded) ...[
                      const Divider(height: 1),
                      ...mems.map((m) {
                        final paidToday = m['is_paid_today'] == true || m['is_paid_today'] == 1;
                        return ListTile(
                          dense: true,
                          title: Text('#${m['ticket_number'] ?? '-'} · ${m['full_name'] ?? 'Member'}',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: context.textPrimary)),
                          subtitle: Text('📞 ${m['phone'] ?? ''}', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(LucideIcons.messageCircle, size: 16, color: AppColors.emerald500),
                                onPressed: () {
                                  final txt = WhatsAppUtils.getPaymentReminderText(
                                    memberName: m['full_name']?.toString(),
                                    groupName: g['group_name']?.toString(),
                                    groupCode: g['group_code']?.toString(),
                                    ticketNumber: m['ticket_number'],
                                    amount: g['installment_amount'],
                                  );
                                  WhatsAppUtils.sendMessage(context, m['phone']?.toString(), txt);
                                },
                              ),
                              ElevatedButton(
                                onPressed: paidToday
                                    ? null
                                    : () => _openRecordPaymentModal(
                                          groupId: gid,
                                          memberId: int.tryParse('${m['member_id'] ?? m['id']}'),
                                          amount: double.tryParse('${g['installment_amount'] ?? 0}'),
                                        ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.emerald600,
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  elevation: 0,
                                ),
                                child: Text(paidToday ? 'Paid' : '+', style: const TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              );
            }),
            if (filteredGroups.isNotEmpty)
              PaginationBar(
                currentPage: _tasksPage,
                totalItems: filteredGroups.length,
                pageSize: _pageSize,
                onPageChange: (p) => setState(() => _tasksPage = p),
                onPageSizeChange: (sz) => setState(() {
                  _pageSize = sz;
                  _tasksPage = 1;
                }),
              ),
          ] else ...[
            ...pagedColls.map((c) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: context.cardBorder)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c['member_name']?.toString() ?? 'Subscriber', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                            Text('${c['receipt_number'] ?? ''} · ${c['group_name'] ?? ''}', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                            Text('${AppDateUtils.formatDateTime(c['collection_date'] ?? c['created_at'])} · ${c['collector_name'] ?? c['agent_name'] ?? 'Admin'}',
                                style: TextStyle(fontSize: 10, color: context.textMuted)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(AppDateUtils.formatCurrency(c['amount'] ?? 0),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.emerald500)),
                          IconButton(
                            onPressed: () {
                              final txt = WhatsAppUtils.getReceiptText(c);
                              WhatsAppUtils.sendMessage(context, c['member_phone']?.toString(), txt);
                            },
                            icon: const Icon(LucideIcons.messageCircle, size: 16, color: AppColors.emerald500),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'WhatsApp Receipt',
                          ),
                        ],
                      ),
                    ],
                  ),
                )),
            if (filteredColls.isNotEmpty)
              PaginationBar(
                currentPage: _ledgerPage,
                totalItems: filteredColls.length,
                pageSize: _pageSize,
                onPageChange: (p) => setState(() => _ledgerPage = p),
                onPageSizeChange: (sz) => setState(() {
                  _pageSize = sz;
                  _ledgerPage = 1;
                }),
              ),
          ],
        ],
      ),
    );
  }
}
