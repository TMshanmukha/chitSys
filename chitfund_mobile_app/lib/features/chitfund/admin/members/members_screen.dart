import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/pagination_bar.dart';
import '../../../../shared/widgets/photo_picker_field.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// 1:1 parity with MembersPage in frontend/src/pages/ModulePages.jsx
class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;
  String _search = '';
  int _page = 1;
  int _pageSize = 10;
  late final VoidCallback _unsub;

  @override
  void initState() {
    super.initState();
    _loadData();
    _unsub = SocketService.instance.subscribe(['members', 'groups', 'collections'], (_) => _loadData(silent: true));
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
        DioClient.instance.get<dynamic>('/admin/members', queryParameters: {if (_search.isNotEmpty) 'search': _search}),
        DioClient.instance.get<dynamic>('/admin/groups'),
      ]);
      if (mounted) {
        setState(() {
          _members = ((res[0].data is Map ? res[0].data['data'] : null) as List?)
                  ?.whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList() ??
              [];
          _groups = ((res[1].data is Map ? res[1].data['data'] : null) as List?)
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

  Future<void> _openRegisterOrEdit([Map<String, dynamic>? member]) async {
    final nameC = TextEditingController(text: member?['full_name']?.toString() ?? '');
    final phoneC = TextEditingController(text: member?['phone']?.toString() ?? '');
    final altC = TextEditingController(text: member?['alternate_phone']?.toString() ?? '');
    final addrC = TextEditingController(text: member?['address']?.toString() ?? '');
    String kycType = (member?['kyc_type'] ?? member?['kyc_doc_type'])?.toString() ?? 'Aadhaar';
    final kycNumC = TextEditingController(text: (member?['kyc_number'] ?? member?['kyc_doc_number'])?.toString() ?? '');
    int isActive = (member?['is_active'] == 0 || member?['is_active'] == false) ? 0 : 1;
    String? photoUrl = member?['photo_url']?.toString();
    String? gender = member?['gender']?.toString();
    bool photoUploading = false;
    bool submitting = false;
    String? formErr;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !submitting,
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          member == null ? 'Register Member' : 'Edit Member',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.textPrimary),
                        ),
                      ),
                      IconButton(
                        onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                        icon: Icon(LucideIcons.x, size: 18, color: context.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (formErr != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.rose500.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                      ),
                      child: Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 10),
                  ],
                  PhotoPickerField(
                    label: 'Member Photo',
                    photoUrl: photoUrl,
                    name: nameC.text.trim(),
                    gender: gender,
                    onPhotoChanged: (url) => setS(() {
                      photoUrl = url;
                      formErr = null;
                    }),
                    onGenderChanged: (g) => setS(() => gender = g),
                    onUploadingChanged: (busy) => setS(() => photoUploading = busy),
                    onError: (msg) => setS(() => formErr = msg),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Full Name *')),
                  const SizedBox(height: 10),
                  TextField(controller: phoneC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Primary Phone Number *')),
                  const SizedBox(height: 10),
                  TextField(controller: altC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Alternate Phone')),
                  const SizedBox(height: 10),
                  TextField(controller: addrC, decoration: const InputDecoration(labelText: 'Physical / Shop Address')),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: ['Aadhaar', 'PAN', 'Voter ID'].contains(kycType) ? kycType : 'Aadhaar',
                          decoration: const InputDecoration(labelText: 'KYC Document Type'),
                          items: const [
                            DropdownMenuItem(value: 'Aadhaar', child: Text('Aadhaar')),
                            DropdownMenuItem(value: 'PAN', child: Text('PAN')),
                            DropdownMenuItem(value: 'Voter ID', child: Text('Voter ID')),
                          ],
                          onChanged: (v) => setS(() => kycType = v ?? 'Aadhaar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: kycNumC, decoration: const InputDecoration(labelText: 'Document Number'))),
                    ],
                  ),
                  if (member != null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      value: isActive,
                      decoration: const InputDecoration(labelText: 'Account Status'),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('Active')),
                        DropdownMenuItem(value: 0, child: Text('Inactive')),
                      ],
                      onChanged: (v) => setS(() => isActive = v ?? 1),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: (submitting || photoUploading)
                              ? null
                              : () async {
                                  if (nameC.text.trim().isEmpty) {
                                    setS(() => formErr = 'Full Name is required.');
                                    return;
                                  }
                                  if (phoneC.text.trim().length < 10) {
                                    setS(() => formErr = 'Please enter a valid 10-digit phone number.');
                                    return;
                                  }
                                  setS(() {
                                    submitting = true;
                                    formErr = null;
                                  });
                                  final body = {
                                    'full_name': nameC.text.trim(),
                                    'phone': phoneC.text.trim(),
                                    'alternate_phone': altC.text.trim(),
                                    'address': addrC.text.trim(),
                                    'kyc_type': kycType,
                                    'kyc_number': kycNumC.text.trim(),
                                    'photo_url': photoUrl ?? '',
                                    'gender': gender ?? '',
                                    if (member != null) 'is_active': isActive,
                                  };
                                  try {
                                    if (member == null) {
                                      await DioClient.instance.post<dynamic>('/admin/members', data: body);
                                    } else {
                                      await DioClient.instance.put<dynamic>('/admin/members/${member['id']}', data: body);
                                    }
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (mounted) {
                                      ToastBanner.show(context, title: 'Saved', message: member == null ? 'Member registered.' : 'Member updated.');
                                      _loadData();
                                    }
                                  } catch (e) {
                                    final msg = FriendlyError.getMessage(e);
                                    setS(() {
                                      submitting = false;
                                      formErr = msg;
                                    });
                                    if (mounted) ToastBanner.show(context, title: 'Error', message: msg, type: ToastType.error);
                                  }
                                },
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white),
                          child: Text(
                            submitting ? 'Saving...' : (member == null ? 'Register Member' : 'Save Changes'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameC.dispose();
    phoneC.dispose();
    altC.dispose();
    addrC.dispose();
    kycNumC.dispose();
  }

  Future<void> _openEnrollModal(Map<String, dynamic> member) async {
    int? selectedGroupId = _groups.isNotEmpty ? int.tryParse('${_groups.first['id']}') : null;
    bool submitting = false;
    String? formErr;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => PopScope(
          canPop: !submitting,
          child: AlertDialog(
            backgroundColor: context.cardBg,
            title: Text('Enroll ${member['full_name']} in Scheme', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (formErr != null) ...[
                  Text(formErr!, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  value: selectedGroupId,
                  decoration: const InputDecoration(labelText: 'Select Chit Scheme *'),
                  items: _groups
                      .map((g) => DropdownMenuItem(
                            value: int.tryParse('${g['id']}'),
                            child: Text('${g['group_name']} (${g['group_code']})', overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() {
                    selectedGroupId = v;
                    formErr = null;
                  }),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: submitting ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: submitting
                    ? null
                    : () async {
                        if (selectedGroupId == null) {
                          setS(() => formErr = 'Please select a chit scheme.');
                          return;
                        }
                        setS(() {
                          submitting = true;
                          formErr = null;
                        });
                        try {
                          await DioClient.instance.post<dynamic>(
                            '/admin/members/enroll',
                            data: {'member_id': member['id'], 'group_id': selectedGroupId},
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ToastBanner.show(context, title: 'Enrolled', message: 'Member enrolled in scheme successfully.');
                            _loadData();
                          }
                        } catch (e) {
                          final msg = FriendlyError.getMessage(e);
                          setS(() {
                            submitting = false;
                            formErr = msg;
                          });
                          if (mounted) ToastBanner.show(context, title: 'Error', message: msg, type: ToastType.error);
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.blue600, foregroundColor: Colors.white),
                child: Text(submitting ? 'Enrolling...' : 'Enroll'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullPassbook(Map<String, dynamic> member) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MemberPassbookSheet(member: member),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _members.where((m) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return (m['full_name']?.toString().toLowerCase().contains(q) ?? false) ||
          (m['phone']?.toString().contains(q) ?? false) ||
          (m['member_code']?.toString().toLowerCase().contains(q) ?? false);
    }).toList();
    final paged = filtered.skip((_page - 1) * _pageSize).take(_pageSize).toList();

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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Members & Passbook', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        Text('${_members.length} registered subscribers', style: TextStyle(fontSize: 11.5, color: context.textSecondary)),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _openRegisterOrEdit(),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.emerald600, foregroundColor: Colors.white, elevation: 0),
                      icon: const Icon(LucideIcons.userPlus, size: 15),
                      label: const Text('Register', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  textInputAction: TextInputAction.search,
                  onChanged: (v) => setState(() {
                    _search = v;
                    _page = 1;
                  }),
                  decoration: InputDecoration(
                    hintText: 'Search name or phone...',
                    prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
          else
            ...paged.map((m) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: context.cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.cardBorder)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CustomerAvatar(
                            photoUrl: m['photo_url']?.toString(),
                            name: m['full_name']?.toString(),
                            gender: m['gender']?.toString(),
                            size: 38,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m['full_name']?.toString() ?? 'Member', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.textPrimary)),
                                Text('📞 ${m['phone'] ?? ''}', style: TextStyle(fontSize: 11, color: context.textSecondary)),
                              ],
                            ),
                          ),
                          Text(
                            AppDateUtils.formatCurrency(m['total_paid'] ?? 0),
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: AppColors.emerald500),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'KYC: ${m['kyc_type'] ?? m['kyc_doc_type'] ?? 'N/A'} ${m['kyc_number'] ?? m['kyc_doc_number'] ?? ''} · Enrolled: ${m['total_groups'] ?? m['enrolled_groups_count'] ?? m['groups_count'] ?? 0} schemes',
                        style: TextStyle(fontSize: 11, color: context.textMuted),
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _openRegisterOrEdit(m),
                            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                            icon: const Icon(LucideIcons.squarePen, size: 13),
                            label: const Text('Edit', style: TextStyle(fontSize: 11)),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton.icon(
                            onPressed: () => _openEnrollModal(m),
                            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                            icon: const Icon(LucideIcons.layers, size: 13, color: AppColors.indigo500),
                            label: const Text('Enroll', style: TextStyle(fontSize: 11, color: AppColors.indigo500)),
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton.icon(
                            onPressed: () => _openFullPassbook(m),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.blue600,
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                              elevation: 0,
                            ),
                            icon: const Icon(LucideIcons.fileText, size: 13),
                            label: const Text('Passbook', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ],
                  ),
                )),
          if (filtered.isNotEmpty)
            PaginationBar(
              currentPage: _page,
              totalItems: filtered.length,
              pageSize: _pageSize,
              onPageChange: (p) => setState(() => _page = p),
              onPageSizeChange: (sz) => setState(() {
                _pageSize = sz;
                _page = 1;
              }),
            ),
        ],
      ),
    );
  }
}

class _MemberPassbookSheet extends StatefulWidget {
  final Map<String, dynamic> member;
  const _MemberPassbookSheet({required this.member});

  @override
  State<_MemberPassbookSheet> createState() => _MemberPassbookSheetState();
}

class _MemberPassbookSheetState extends State<_MemberPassbookSheet> {
  bool _loading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.get<dynamic>('/admin/members/${widget.member['id']}/passbook');
      if (mounted && res.data is Map && res.data['data'] is Map) {
        setState(() {
          _data = Map<String, dynamic>.from(res.data['data']);
          _loading = false;
        });
      } else {
        if (mounted) setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = (_data['summary'] as Map?) ?? {};
    final groups = (_data['enrolledGroups'] as List?) ?? [];
    final colls = (_data['collections'] as List?) ?? [];
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(color: context.cardBg, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${widget.member['full_name']} · Full Passbook',
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        Text('${widget.member['phone'] ?? ''}',
                            style: TextStyle(fontSize: 11, color: context.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      final txt = WhatsAppUtils.getPassbookText(widget.member, _data);
                      WhatsAppUtils.sendMessage(context, widget.member['phone']?.toString(), txt);
                    },
                    icon: const Icon(LucideIcons.messageCircle, color: AppColors.emerald500),
                    tooltip: 'WhatsApp Passbook',
                  ),
                  IconButton(
                    onPressed: () {
                      DeviceActions.printKeyValueDocument(
                        context: context,
                        title: 'Member Passbook - ${widget.member['full_name']}',
                        subtitle: '${widget.member['phone'] ?? ''}',
                        summaryRows: [
                          MapEntry('Total Paid', AppDateUtils.formatCurrency(s['totalPaid'] ?? 0)),
                          MapEntry('Dividend Benefit', AppDateUtils.formatCurrency(s['totalDividendsEarned'] ?? 0)),
                          MapEntry('Prize Won', AppDateUtils.formatCurrency(s['totalPrizeMoneyWon'] ?? 0)),
                          MapEntry('Balance Summary', AppDateUtils.formatCurrency(s['netPosition'] ?? 0)),
                        ],
                      );
                    },
                    icon: Icon(LucideIcons.printer, color: context.textBody),
                    tooltip: 'Print Passbook',
                  ),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: Icon(LucideIcons.x, color: context.textMuted)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 2.0,
                          children: [
                            _StatBox('Total Paid', AppDateUtils.formatCurrency(s['totalPaid'] ?? 0), AppColors.emerald500),
                            _StatBox('Dividends', AppDateUtils.formatCurrency(s['totalDividendsEarned'] ?? 0), AppColors.blue500),
                            _StatBox('Prize Money Won', AppDateUtils.formatCurrency(s['totalPrizeMoneyWon'] ?? 0), AppColors.amber500),
                            _StatBox('Net Position', AppDateUtils.formatCurrency(s['netPosition'] ?? 0), AppColors.indigo500),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text('Enrolled Chits (${groups.length})', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        const SizedBox(height: 6),
                        ...groups.map((g) => ListTile(
                              dense: true,
                              title: Text('${(g as Map)['group_name']} (${g['group_code'] ?? ''})', style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w700)),
                              subtitle: Text('Ticket #${g['ticket_number'] ?? '-'} · ${g['status'] ?? 'ACTIVE'}', style: TextStyle(color: context.textSecondary)),
                            )),
                        const SizedBox(height: 12),
                        Text('Collection Ledger (${colls.length})', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: context.textPrimary)),
                        const SizedBox(height: 6),
                        ...colls.map((c) {
                          final r = c as Map;
                          return ListTile(
                            dense: true,
                            title: Text('${r['receipt_number'] ?? ''} · ${r['group_name'] ?? ''}', style: TextStyle(color: context.textPrimary)),
                            subtitle: Text('${AppDateUtils.formatDate(r['collection_date'])} · ${r['payment_method'] ?? 'CASH'}', style: TextStyle(color: context.textSecondary)),
                            trailing: Text(AppDateUtils.formatCurrency(r['amount'] ?? 0),
                                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.emerald500)),
                          );
                        }),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String val;
  final Color color;
  const _StatBox(this.label, this.val, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: context.wellBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: context.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted, fontWeight: FontWeight.w700)),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }
}
