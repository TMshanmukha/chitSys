import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/device_actions.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/photo_picker_field.dart';

/// New Loan Disbursement Modal for FinLend Pro (`NewLoanModal.jsx`).
/// Includes Inline Quick Add Customer (with Camera/Gallery KYC photo <=5MB),
/// DAILY / INTEREST_ONLY modes, Agent assignment, live calculation summary,
/// and wired Step 2 Loan Approved WhatsApp & Print Voucher screen.
class NewLoanModal extends StatefulWidget {
  final int? initialCustomerId;
  final Map<String, dynamic>? initialCustomer;
  final ValueChanged<Map<String, dynamic>>? onCreated;

  const NewLoanModal({
    super.key,
    this.initialCustomerId,
    this.initialCustomer,
    this.onCreated,
  });

  static Future<void> show(
    BuildContext context, {
    int? initialCustomerId,
    Map<String, dynamic>? initialCustomer,
    ValueChanged<Map<String, dynamic>>? onCreated,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NewLoanModal(
        initialCustomerId: initialCustomerId,
        initialCustomer: initialCustomer,
        onCreated: onCreated,
      ),
    );
  }

  @override
  State<NewLoanModal> createState() => _NewLoanModalState();
}

class _NewLoanModalState extends State<NewLoanModal> {
  bool _loadingInitial = true;
  bool _submitting = false;
  bool _savingCust = false;
  bool _showAddCustomer = false;
  bool _showMoreOptions = false;
  String _error = '';

  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _schemes = [];
  List<Map<String, dynamic>> _agents = [];

  String _selectedCustomerId = '';
  String _assignedAgentId = '';
  String _payEvery = 'DAILY'; // DAILY | INTEREST_ONLY
  final _amountCtrl = TextEditingController(text: '50000');
  final _rateCtrl = TextEditingController(text: '2');
  final _tenureCtrl = TextEditingController(text: '100');
  final _feeCtrl = TextEditingController(text: '0');
  final _purposeCtrl = TextEditingController();
  String _startDate = AppDateUtils.ymd(DateTime.now());
  String _endDate = AppDateUtils.ymd(DateTime.now().add(const Duration(days: 100)));

  // Inline Quick Add Customer
  final _newNameCtrl = TextEditingController();
  final _newPhoneCtrl = TextEditingController();
  final _newAddressCtrl = TextEditingController();
  String? _newPhotoUrl;
  String? _newGender;
  bool _uploadingPhoto = false;

  // Created Loan Success view
  Map<String, dynamic>? _createdLoan;

  @override
  void initState() {
    super.initState();
    final initId = widget.initialCustomerId ?? widget.initialCustomer?['id'];
    if (initId != null) _selectedCustomerId = '$initId';
    if (widget.initialCustomer != null) {
      _customers = [widget.initialCustomer!];
    }
    _fetchPrerequisites();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _rateCtrl.dispose();
    _tenureCtrl.dispose();
    _feeCtrl.dispose();
    _purposeCtrl.dispose();
    _newNameCtrl.dispose();
    _newPhoneCtrl.dispose();
    _newAddressCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchPrerequisites() async {
    try {
      final results = await Future.wait([
        DioClient.instance.get('/interest/customers?limit=150'),
        DioClient.instance.get('/interest/schemes?status=ACTIVE'),
        DioClient.instance.get('/interest/users').catchError((_) => throw Exception()),
        DioClient.instance.get('/admin/agents').catchError((_) => throw Exception()),
      ].map((f) => f.then<dynamic>((v) => v).catchError((_) => null)));

      final custList = ((results[0]?.data?['data'] as List<dynamic>?) ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (widget.initialCustomer != null &&
          !custList.any((c) => '${c['id']}' == '${widget.initialCustomer!['id']}')) {
        custList.insert(0, widget.initialCustomer!);
      }

      final schList = ((results[1]?.data?['data'] as List<dynamic>?) ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();

      final rawStaff = [
        ...((results[2]?.data?['data'] as List<dynamic>?) ?? []),
        ...((results[3]?.data?['data'] as List<dynamic>?) ?? []),
      ];
      final uniqueStaff = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final raw in rawStaff.whereType<Map<String, dynamic>>()) {
        final id = '${raw['id'] ?? raw['user_id'] ?? ''}';
        if (id.isNotEmpty && seen.add(id)) {
          final role = (raw['role']?.toString() ?? '').toUpperCase();
          if ([
            'COLLECTION_AGENT',
            'AGENT',
            'ADMIN',
            'OWNER',
            'SUPER_ADMIN',
            'STAFF',
            'MANAGER',
          ].contains(role)) {
            uniqueStaff.add({
              'id': id,
              'full_name': raw['full_name'] ?? raw['name'] ?? raw['username'] ?? 'Staff',
              'role': role,
            });
          }
        }
      }

      if (mounted) {
        setState(() {
          _customers = custList;
          _schemes = schList;
          _agents = uniqueStaff;
          if (_selectedCustomerId.isNotEmpty) {
            final cust = custList.cast<Map<String, dynamic>?>().firstWhere(
                  (c) => '${c?['id']}' == _selectedCustomerId,
                  orElse: () => null,
                );
            final defAg = cust?['assigned_agent_id'] ?? cust?['agent_id'];
            if (defAg != null) _assignedAgentId = '$defAg';
          }
          if (_assignedAgentId.isEmpty && uniqueStaff.isNotEmpty) {
            _assignedAgentId = uniqueStaff.first['id'].toString();
          }
          _loadingInitial = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingInitial = false);
    }
  }

  ({double installment, double totalPayable, double profit, String summaryText})
      get _liveCalc {
    final p = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final n = (int.tryParse(_tenureCtrl.text.trim()) ?? 1).clamp(1, 3650);
    final rateVal = double.tryParse(_rateCtrl.text.trim()) ?? 0;

    if (_payEvery == 'INTEREST_ONLY') {
      final monthlyInterest = (p * (rateVal / 100)).roundToDouble();
      final durationMonths = (n / 30).round().clamp(1, 120);
      final totalInterest = monthlyInterest * durationMonths;
      final totalPayable = p + totalInterest;
      return (
        installment: monthlyInterest,
        totalPayable: totalPayable,
        profit: totalInterest,
        summaryText:
            'Customer pays ${AppDateUtils.formatCurrency(monthlyInterest)} interest monthly · Principal ${AppDateUtils.formatCurrency(p)} returnable at maturity or anytime.',
      );
    }

    final durationMonths = n / 30.0;
    final totalInterest = (p * (rateVal / 100) * durationMonths).roundToDouble();
    final totalPayable = p + totalInterest;
    final installmentAmt = (totalPayable / n).roundToDouble();
    return (
      installment: installmentAmt,
      totalPayable: totalPayable,
      profit: totalInterest,
      summaryText:
          'Customer pays ${AppDateUtils.formatCurrency(installmentAmt)} daily for $n days · Total customer returns ${AppDateUtils.formatCurrency(totalPayable)} · Your profit ${AppDateUtils.formatCurrency(totalInterest)}',
    );
  }

  Future<void> _quickAddCustomer() async {
    if (_newNameCtrl.text.trim().isEmpty || _newPhoneCtrl.text.trim().isEmpty || _uploadingPhoto) {
      if (!_uploadingPhoto) {
        setState(() => _error = 'Customer name and phone number are required.');
      }
      return;
    }
    setState(() {
      _savingCust = true;
      _error = '';
    });
    try {
      final res = await DioClient.instance.post('/interest/customers', data: {
        'full_name': _newNameCtrl.text.trim(),
        'phone': _newPhoneCtrl.text.trim(),
        'address': _newAddressCtrl.text.trim().isEmpty
            ? 'Local Area'
            : _newAddressCtrl.text.trim(),
        'photo_url': _newPhotoUrl,
        'gender': _newGender,
      });
      if (res.data is Map && res.data['success'] == true) {
        final created = Map<String, dynamic>.from(res.data['data'] as Map);
        setState(() {
          _customers.insert(0, created);
          _selectedCustomerId = '${created['id']}';
          _showAddCustomer = false;
          _newNameCtrl.clear();
          _newPhoneCtrl.clear();
          _newAddressCtrl.clear();
          _newPhotoUrl = null;
          _newGender = null;
        });
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Failed to add customer'));
    } finally {
      if (mounted) setState(() => _savingCust = false);
    }
  }

  dynamic _matchedSchemeId() {
    final method = _payEvery == 'INTEREST_ONLY' ? 'INTEREST_ONLY' : 'FLAT';
    final freq = _payEvery == 'INTEREST_ONLY' ? 'MONTHLY' : 'DAILY';
    final found = _schemes.cast<Map<String, dynamic>?>().firstWhere(
          (s) => s?['calculation_method'] == method && s?['repayment_frequency'] == freq,
          orElse: () => null,
        );
    if (found != null) return found['id'];
    return _schemes.isNotEmpty ? _schemes.first['id'] : 1;
  }

  Future<void> _disburseLoan() async {
    if (_selectedCustomerId.isEmpty) {
      setState(() => _error = 'Please select a borrower customer.');
      return;
    }
    final p = double.tryParse(_amountCtrl.text.trim());
    if (p == null || p <= 0) {
      setState(() => _error = 'Please enter a valid loan amount.');
      return;
    }
    final effAgent = _assignedAgentId.isNotEmpty
        ? _assignedAgentId
        : (_agents.isNotEmpty ? _agents.first['id'].toString() : '');
    if (effAgent.isEmpty) {
      setState(() => _error =
          '⚠️ Collection Agent Required: Please select an agent to assign this loan to.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = '';
    });

    try {
      final isVaddi = _payEvery == 'INTEREST_ONLY';
      final effRate = double.tryParse(_rateCtrl.text.trim()) ?? 2;
      final effTenure = int.tryParse(_tenureCtrl.text.trim()) ?? (isVaddi ? 30 : 100);

      final res = await DioClient.instance.post('/interest/loans', data: {
        'customer_id': _selectedCustomerId,
        'scheme_id': _matchedSchemeId(),
        'principal_amount': p,
        'interest_rate': effRate,
        'rate_period': 'MONTHLY',
        'calculation_method': isVaddi ? 'INTEREST_ONLY' : 'FLAT',
        'repayment_frequency': isVaddi ? 'MONTHLY' : 'DAILY',
        'tenure_periods': effTenure,
        'disbursement_date': _startDate,
        'first_due_date': _startDate,
        'assigned_agent_id': effAgent,
        'processing_fee': double.tryParse(_feeCtrl.text.trim()) ?? 0,
        'purpose': _purposeCtrl.text.trim().isEmpty
            ? 'General Business / Personal'
            : _purposeCtrl.text.trim(),
        'notes': 'Disbursed via FinLend Pro ($_payEvery)',
      });
      if (res.data is Map && res.data['success'] == true) {
        final created = Map<String, dynamic>.from((res.data['data'] as Map?) ?? {});
        widget.onCreated?.call(created);
        if (mounted) {
          setState(() => _createdLoan = created);
        }
      } else {
        setState(() =>
            _error = res.data?['message']?.toString() ?? 'Failed to disburse loan');
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Failed to disburse loan'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _pickDate(bool isStart) async {
    final cur = isStart ? _startDate : _endDate;
    final initial = DateTime.tryParse(cur) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = AppDateUtils.ymd(picked);
        final d2 = DateTime.tryParse(_endDate);
        if (d2 != null) {
          final days = d2.difference(picked).inDays;
          _tenureCtrl.text = '${days > 0 ? days : 1}';
        }
      } else {
        _endDate = AppDateUtils.ymd(picked);
        final d1 = DateTime.tryParse(_startDate);
        if (d1 != null) {
          final days = picked.difference(d1).inDays;
          _tenureCtrl.text = '${days > 0 ? days : 1}';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottomInset),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.coins, size: 18, color: AppColors.indigo500),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _createdLoan != null ? 'Loan Disbursed Successfully' : 'Give New Loan',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 17, color: context.textPrimary),
                ),
              ),
              IconButton(
                onPressed: _submitting ? null : () => Navigator.pop(context),
                icon: Icon(LucideIcons.x, color: context.textMuted),
              ),
            ],
          ),
          const Divider(),
          Flexible(
            child: _loadingInitial
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : SingleChildScrollView(
                    child: _createdLoan != null
                        ? _buildCreatedSuccessView()
                        : _buildFormBody(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreatedSuccessView() {
    final loan = _createdLoan!;
    final calc = _liveCalc;
    final phone = loan['customer_phone']?.toString() ?? '';
    final acctNo = loan['loan_account_number']?.toString() ?? 'LN-NEW';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: Icon(LucideIcons.circleCheck, size: 54, color: AppColors.emerald600),
          ),
          const SizedBox(height: 10),
          Text(
            'Loan Account #$acctNo',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.indigo500),
          ),
          Text(
            AppDateUtils.formatCurrency(_amountCtrl.text),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontWeight: FontWeight.w900, fontSize: 28, color: context.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'Customer: ${loan['customer_name'] ?? ''} · Installment: ${AppDateUtils.formatCurrency(calc.installment)} ($_payEvery)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              final text = MessageTemplates.loanApprovalConfirmation(
                customerName: loan['customer_name']?.toString() ?? 'Customer',
                principalAmount: _amountCtrl.text,
                installmentAmount: calc.installment,
                repaymentMode: _payEvery,
                startDateStr: AppDateUtils.formatDate(_startDate),
                referenceNo: acctNo,
              );
              WhatsAppUtils.sendMessage(context, phone, text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            icon: const Icon(LucideIcons.messageCircle, size: 17),
            label: const Text('Send WhatsApp Notification'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => DeviceActions.printKeyValueDocument(
                    context: context,
                    title: 'Loan Disbursement Receipt — $acctNo',
                    subtitle: 'Loan Confirmation Summary',
                    summaryRows: [
                      MapEntry('Customer', '${loan['customer_name'] ?? ''}'),
                      MapEntry('Amount Given', AppDateUtils.formatCurrency(_amountCtrl.text)),
                      MapEntry('Installment', '${AppDateUtils.formatCurrency(calc.installment)} ($_payEvery)'),
                      MapEntry('Total Payable', AppDateUtils.formatCurrency(calc.totalPayable)),
                      MapEntry('Start Date', AppDateUtils.formatDate(_startDate)),
                    ],
                  ),
                  icon: const Icon(LucideIcons.printer, size: 15),
                  label: const Text('Print Voucher'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.indigo600,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormBody() {
    final calc = _liveCalc;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppColors.rose600.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(_error, style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _selectedCustomerId.isNotEmpty &&
                        _customers.any((c) => '${c['id']}' == _selectedCustomerId)
                    ? _selectedCustomerId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Select Borrower *'),
                items: _customers
                    .map((c) => DropdownMenuItem(
                          value: '${c['id']}',
                          child: Text(
                            '${c['full_name']}${(c['phone']?.toString().trim().isNotEmpty ?? false) ? ' · ${c['phone']}' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ))
                    .toList(),
                onChanged: (v) {
                  setState(() {
                    _selectedCustomerId = v ?? '';
                    final cust = _customers.cast<Map<String, dynamic>?>().firstWhere(
                          (c) => '${c?['id']}' == '$v',
                          orElse: () => null,
                        );
                    final ag = cust?['assigned_agent_id'] ?? cust?['agent_id'];
                    if (ag != null) _assignedAgentId = '$ag';
                  });
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              onPressed: () => setState(() => _showAddCustomer = !_showAddCustomer),
              icon: Icon(_showAddCustomer ? LucideIcons.x : LucideIcons.userPlus, size: 18),
              tooltip: 'Quick Add Customer',
            ),
          ],
        ),

        if (_showAddCustomer) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.wellBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.indigo500.withOpacity(0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Quick Register Customer',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13, color: context.textPrimary)),
                const SizedBox(height: 8),
                TextField(
                  controller: _newNameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name *', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number *', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _newAddressCtrl,
                  decoration: const InputDecoration(labelText: 'Area / Address', isDense: true),
                ),
                const SizedBox(height: 8),
                PhotoPickerField(
                  compact: true,
                  label: 'Customer Photo',
                  photoUrl: _newPhotoUrl,
                  name: _newNameCtrl.text.trim(),
                  gender: _newGender,
                  onPhotoChanged: (url) => setState(() {
                    _newPhotoUrl = url;
                    _error = '';
                  }),
                  onGenderChanged: (g) => setState(() => _newGender = g),
                  onUploadingChanged: (busy) => setState(() => _uploadingPhoto = busy),
                  onError: (msg) => setState(() => _error = msg),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: (_savingCust || _uploadingPhoto) ? null : _quickAddCustomer,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.indigo600, foregroundColor: Colors.white),
                  child: Text(_savingCust ? 'Saving...' : 'Save Customer & Select'),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 12),
        TextField(
          controller: _amountCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'Amount Given (₹) *', prefixText: '₹ '),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Daily Installments')),
                selected: _payEvery == 'DAILY',
                selectedColor: AppColors.indigo600,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _payEvery == 'DAILY' ? Colors.white : context.textPrimary,
                ),
                onSelected: (_) => setState(() => _payEvery = 'DAILY'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: const Center(child: Text('Monthly Interest')),
                selected: _payEvery == 'INTEREST_ONLY',
                selectedColor: AppColors.purple600,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _payEvery == 'INTEREST_ONLY' ? Colors.white : context.textPrimary,
                ),
                onSelected: (_) => setState(() => _payEvery = 'INTEREST_ONLY'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _rateCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Interest (%/month) *'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _tenureCtrl,
                keyboardType: TextInputType.number,
                onChanged: (v) {
                  final days = int.tryParse(v.trim()) ?? 1;
                  final d1 = DateTime.tryParse(_startDate);
                  if (d1 != null) {
                    setState(() => _endDate = AppDateUtils.ymd(d1.add(Duration(days: days))));
                  }
                },
                decoration: const InputDecoration(labelText: 'Duration (Days) *'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => _pickDate(true),
                child: _dateChip(context, 'Start', _startDate),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => _pickDate(false),
                child: _dateChip(context, 'End', _endDate),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _assignedAgentId.isNotEmpty &&
                  _agents.any((a) => '${a['id']}' == _assignedAgentId)
              ? _assignedAgentId
              : null,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Assigned Collection Agent *'),
          items: _agents
              .map((a) => DropdownMenuItem(
                    value: '${a['id']}',
                    child: Text(
                      '${a['full_name']}${(a['role']?.toString().trim().isNotEmpty ?? false) ? ' · ${a['role']}' : ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _assignedAgentId = v ?? ''),
        ),
        const SizedBox(height: 10),
        // Live Calculation Banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.indigo600.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.indigo500.withOpacity(0.35)),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.sparkles, size: 16, color: AppColors.indigo500),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  calc.summaryText,
                  style: TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary),
                ),
              ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: () => setState(() => _showMoreOptions = !_showMoreOptions),
          icon: Icon(
            _showMoreOptions ? LucideIcons.chevronUp : LucideIcons.chevronDown,
            size: 15,
          ),
          label: const Text('More Options (Fee & Purpose)'),
        ),
        if (_showMoreOptions) ...[
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _feeCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Processing Fee (₹)'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _purposeCtrl,
                  decoration: const InputDecoration(labelText: 'Loan Purpose'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _disburseLoan,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.indigo600,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(LucideIcons.circleCheck, size: 17),
          label: Text(_submitting ? 'Disbursing Loan...' : 'Disburse Loan Now'),
        ),
      ],
    );
  }

  Widget _dateChip(BuildContext context, String label, String ymd) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.cardBorder),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.calendar, size: 14, color: context.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$label: ${AppDateUtils.formatDate(ymd)}',
              style: TextStyle(fontSize: 11, color: context.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
