import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/photo_picker_field.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// FinLend Pro Customer Directory & Registration (`/interest/customers` — mirrors FinLendCustomersPage.jsx).
class FinLendCustomersScreen extends StatefulWidget {
  final ValueChanged<String> onNavigate;

  const FinLendCustomersScreen({super.key, required this.onNavigate});

  @override
  State<FinLendCustomersScreen> createState() => _FinLendCustomersScreenState();
}

class _FinLendCustomersScreenState extends State<FinLendCustomersScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _customers = [];
  String _statusFilter = 'ALL'; // ALL | ACTIVE | INACTIVE
  String _searchQuery = '';
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:customers', 'finlend:loans', 'customers', 'loans'],
      (_) {
        if (mounted) _loadCustomers(isManual: true);
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _loadCustomers({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }

    try {
      final res = await DioClient.instance.get('/interest/customers');
      if (res.data is Map && res.data['success'] == true) {
        final raw = res.data['data'];
        final list = raw is Map ? (raw['customers'] as List<dynamic>? ?? []) : (raw as List<dynamic>? ?? []);
        _customers = list.whereType<Map<String, dynamic>>().toList();
      }
    } catch (err) {
      if (mounted) {
        ToastBanner.show(
          context,
          title: 'Error',
          message: FriendlyError.getMessage(err, 'Failed to load customers.'),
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

  Future<void> _openCustomerModal({Map<String, dynamic>? editing}) async {
    final isEdit = editing != null;
    final nameCtrl = TextEditingController(text: editing?['full_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: editing?['phone']?.toString() ?? '');
    final cityCtrl = TextEditingController(text: editing?['city']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: editing?['address']?.toString() ?? '');
    final aadhaarCtrl = TextEditingController(text: editing?['aadhaar_number']?.toString() ?? '');
    final panCtrl = TextEditingController(text: editing?['pan_number']?.toString() ?? '');
    String status = editing?['status']?.toString() ?? 'ACTIVE';
    String? photoUrl = editing?['photo_url']?.toString();
    String? gender = editing?['gender']?.toString();
    bool showKyc = (aadhaarCtrl.text.isNotEmpty || panCtrl.text.isNotEmpty);
    bool saving = false;
    bool photoUploading = false;
    String formErr = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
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
                      const Icon(LucideIcons.userPlus, size: 18, color: AppColors.indigo500),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isEdit ? 'Edit Borrower Profile' : 'Add New Customer',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: ctx.textPrimary),
                        ),
                      ),
                      IconButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        icon: Icon(LucideIcons.x, color: ctx.textMuted),
                      ),
                    ],
                  ),
                  if (formErr.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.rose600.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(formErr,
                          style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full Name *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: '10-Digit Mobile Number *'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: cityCtrl,
                          decoration: const InputDecoration(labelText: 'City / Town'),
                        ),
                      ),
                      if (isEdit) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: status == 'INACTIVE' ? 'INACTIVE' : 'ACTIVE',
                            decoration: const InputDecoration(labelText: 'Status'),
                            items: const [
                              DropdownMenuItem(value: 'ACTIVE', child: Text('ACTIVE')),
                              DropdownMenuItem(value: 'INACTIVE', child: Text('INACTIVE')),
                            ],
                            onChanged: (v) => setModalState(() => status = v ?? 'ACTIVE'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'Full Street Address'),
                  ),
                  const SizedBox(height: 10),
                  // Cloudinary Photo Upload & Gender Selector
                  PhotoPickerField(
                    label: 'Customer Photo',
                    photoUrl: photoUrl,
                    name: nameCtrl.text.trim(),
                    gender: gender,
                    onPhotoChanged: (url) => setModalState(() {
                      photoUrl = url;
                      formErr = '';
                    }),
                    onGenderChanged: (g) => setModalState(() => gender = g),
                    onUploadingChanged: (busy) => setModalState(() => photoUploading = busy),
                    onError: (msg) => setModalState(() => formErr = msg),
                  ),
                  TextButton.icon(
                    onPressed: () => setModalState(() => showKyc = !showKyc),
                    icon: Icon(
                        showKyc ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                        size: 15),
                    label: const Text('KYC Identity (Aadhaar / PAN)'),
                  ),
                  if (showKyc) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: aadhaarCtrl,
                            keyboardType: TextInputType.number,
                            maxLength: 12,
                            decoration: const InputDecoration(labelText: 'Aadhaar (12-digit)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: panCtrl,
                            maxLength: 10,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(labelText: 'PAN (10-char)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: (saving || photoUploading)
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty) {
                              setModalState(
                                  () => formErr = 'Please enter the customer full name.');
                              return;
                            }
                            if (phoneCtrl.text.trim().length < 10) {
                              setModalState(() => formErr =
                                  'Please enter a valid 10-digit mobile number.');
                              return;
                            }
                            setModalState(() {
                              saving = true;
                              formErr = '';
                            });
                            final payload = {
                              'full_name': nameCtrl.text.trim(),
                              'phone': phoneCtrl.text.trim(),
                              'city': cityCtrl.text.trim(),
                              'address': addrCtrl.text.trim(),
                              'aadhaar_number': aadhaarCtrl.text.trim(),
                              'pan_number': panCtrl.text.trim().toUpperCase(),
                              'photo_url': photoUrl ?? '',
                              'gender': gender ?? '',
                              if (isEdit) 'status': status,
                            };
                            try {
                              final res = isEdit
                                  ? await DioClient.instance.put(
                                      '/interest/customers/${editing['id']}',
                                      data: payload,
                                    )
                                  : await DioClient.instance.post(
                                      '/interest/customers',
                                      data: payload,
                                    );
                              if (res.data is Map && res.data['success'] == true) {
                                final newId = res.data['data']?['id'];
                                if (ctx.mounted) Navigator.pop(ctx);
                                await _loadCustomers(isManual: true);
                                if (!isEdit && newId != null && mounted) {
                                  widget.onNavigate('/interest/customers/$newId');
                                }
                              }
                            } catch (err) {
                              setModalState(() {
                                saving = false;
                                formErr = FriendlyError.getMessage(
                                    err, 'Failed to register customer.');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.indigo600,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(LucideIcons.check, size: 16),
                    label: Text(saving
                        ? 'Saving...'
                        : isEdit
                            ? 'Save Borrower Changes'
                            : 'Register Borrower'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    cityCtrl.dispose();
    addrCtrl.dispose();
    aadhaarCtrl.dispose();
    panCtrl.dispose();
  }

  Widget _avatarFor(Map<String, dynamic> c) {
    return CustomerAvatar(
      photoUrl: c['photo_url']?.toString(),
      name: c['full_name']?.toString(),
      gender: c['gender']?.toString(),
      size: 42,
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _customers.where((c) {
      if (_statusFilter != 'ALL' && c['status']?.toString() != _statusFilter) return false;
      if (q.isEmpty) return true;
      return '${c['full_name']} ${c['phone']} ${c['customer_code']} ${c['city']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _loadCustomers(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Customers (${_customers.length})',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: context.textPrimary),
                    ),
                    Text(
                      'Tap any borrower for full passbook & daily grid',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _refreshing ? null : () => _loadCustomers(isManual: true),
                icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
              ElevatedButton.icon(
                onPressed: () => _openCustomerModal(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.indigo600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('Add Customer', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: ['ALL', 'ACTIVE', 'INACTIVE'].map((s) {
              return ChoiceChip(
                label: Text(s, style: const TextStyle(fontSize: 11)),
                selected: _statusFilter == s,
                onSelected: (_) => setState(() => _statusFilter = s),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search name, phone, or city...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.cardBorder),
              ),
              child: const Center(child: Text('No matching borrowers found.')),
            )
          else
            ...filtered.map((c) {
              final bal = _toNum(c['total_outstanding'] ?? c['balance_to_close']);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.cardBorder),
                ),
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => widget.onNavigate('/interest/customers/${c['id']}'),
                      child: Row(
                        children: [
                          _avatarFor(c),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${c['full_name'] ?? ''}',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: context.textPrimary)),
                                Text(
                                  '${c['phone'] ?? ''}${(c['city']?.toString().trim().isNotEmpty ?? false) ? ' · ${c['city']}' : ''}',
                                  style: TextStyle(fontSize: 11, color: context.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                bal > 0 ? AppDateUtils.formatCurrency(bal) : 'All Settled',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: bal > 0 ? AppColors.indigo500 : AppColors.emerald600,
                                ),
                              ),
                              Text('Balance to Close',
                                  style: TextStyle(fontSize: 10, color: context.textMuted)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => _openCustomerModal(editing: c),
                          icon: const Icon(LucideIcons.squarePen, size: 14),
                          label: const Text('Edit', style: TextStyle(fontSize: 11)),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton.icon(
                          onPressed: () =>
                              widget.onNavigate('/interest/customers/${c['id']}'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.indigo600,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(LucideIcons.chevronRight, size: 14),
                          label: const Text('Passbook', style: TextStyle(fontSize: 11)),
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
}
