import 'dart:async';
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

/// Quick Collect Sheet for FinLend Pro (`QuickCollectSheet.jsx`).
/// Includes Step 1 (search/due chips/payment modes) + wired Step 2 Receipt confirmation!
class QuickCollectSheet extends StatefulWidget {
  final Map<String, dynamic>? preselectedLoan;
  final Map<String, dynamic>? initialBorrower;
  final ValueChanged<Map<String, dynamic>>? onSuccess;

  const QuickCollectSheet({
    super.key,
    this.preselectedLoan,
    this.initialBorrower,
    this.onSuccess,
  });

  static Future<void> show(
    BuildContext context, {
    Map<String, dynamic>? preselectedLoan,
    Map<String, dynamic>? initialBorrower,
    ValueChanged<Map<String, dynamic>>? onSuccess,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuickCollectSheet(
        preselectedLoan: preselectedLoan,
        initialBorrower: initialBorrower,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  State<QuickCollectSheet> createState() => _QuickCollectSheetState();
}

class _QuickCollectSheetState extends State<QuickCollectSheet> {
  final _searchCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  Timer? _debounce;

  bool _loadingLoans = false;
  bool _submitting = false;
  List<Map<String, dynamic>> _loans = [];
  Map<String, dynamic>? _selectedLoan;
  String _paymentMode = 'CASH'; // CASH | UPI | BANK
  String _error = '';
  Map<String, dynamic>? _receipt;

  @override
  void initState() {
    super.initState();
    final raw = widget.preselectedLoan ?? widget.initialBorrower;
    if (raw != null && (raw['id'] != null || raw['loan_id'] != null)) {
      final normalized = {
        ...raw,
        'id': raw['loan_id'] ?? raw['id'],
        'loan_id': raw['loan_id'] ?? raw['id'],
        'customer_id': raw['customer_id'] ?? raw['id'],
        'customer_name': raw['customer_name'] ?? raw['name'] ?? '',
        'customer_phone': raw['customer_phone'] ?? raw['phone'] ?? '',
        'loan_account_number': raw['loan_account_number'] ?? '',
        'current_due_amount': raw['current_due_amount'] ??
            raw['due_today'] ??
            raw['installment_amount'] ??
            0,
        'installment_amount': raw['installment_amount'] ?? raw['due_today'] ?? 0,
        'principal_outstanding':
            raw['principal_outstanding'] ?? raw['balance_left'] ?? 0,
      };
      _selectedLoan = normalized;
      final due = _toNum(normalized['current_due_amount']);
      if (due > 0) {
        _amtCtrl.text = due.toStringAsFixed(due % 1 == 0 ? 0 : 2);
      }
    } else {
      _searchLoans('');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _amtCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  void _onSearchChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _searchLoans(val));
  }

  Future<void> _searchLoans(String q) async {
    setState(() {
      _loadingLoans = true;
      _error = '';
    });
    try {
      final res = await DioClient.instance.get(
        '/interest/loans',
        queryParameters: {'status': 'ACTIVE', 'search': q},
      );
      if (res.data is Map && res.data['success'] == true && mounted) {
        _loans = ((res.data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = FriendlyError.getMessage(e, 'Unable to load borrower accounts.'));
      }
    } finally {
      if (mounted) setState(() => _loadingLoans = false);
    }
  }

  void _selectLoan(Map<String, dynamic> loan) {
    final due = _toNum(loan['current_due_amount'] ?? loan['installment_amount']);
    setState(() {
      _selectedLoan = loan;
      _amtCtrl.text = due > 0 ? due.toStringAsFixed(due % 1 == 0 ? 0 : 2) : '';
      _error = '';
    });
  }

  Future<void> _executeCollect() async {
    final numAmt = double.tryParse(_amtCtrl.text.trim());
    if (_selectedLoan == null || numAmt == null || numAmt <= 0) {
      setState(() => _error = 'Please enter a valid positive payment amount.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = '';
    });

    try {
      final res = await DioClient.instance.post(
        '/interest/collections',
        data: {
          'loan_id': _selectedLoan!['loan_id'] ?? _selectedLoan!['id'],
          'amount': numAmt,
          'payment_method': _paymentMode,
          'transaction_reference': _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
          'collection_date': AppDateUtils.getServerYMD(),
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        final rawReceipt = res.data['receipt'] as Map<String, dynamic>?;
        final receiptObj = rawReceipt ??
            {
              'receipt_number': 'REC-${DateTime.now().millisecondsSinceEpoch}',
              'customer_name': _selectedLoan!['customer_name'],
              'customer_phone': _selectedLoan!['customer_phone'],
              'amount_paid': numAmt,
              'amount_collected': numAmt,
              'payment_method': _paymentMode,
              'new_principal_outstanding':
                  (_toNum(_selectedLoan!['principal_outstanding']) - numAmt)
                      .clamp(0.0, double.infinity),
            };
        widget.onSuccess?.call(receiptObj);
        if (mounted) {
          setState(() => _receipt = receiptObj);
        }
      } else {
        setState(() => _error = res.data?['message']?.toString() ?? 'Collection failed');
      }
    } catch (err) {
      setState(() => _error = FriendlyError.getMessage(err, 'Collection failed'));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _sendWhatsAppReceipt() async {
    if (_receipt == null) return;
    final phone = (_receipt!['customer_phone'] ?? _selectedLoan?['customer_phone'])?.toString() ?? '';
    final custName = (_receipt!['customer_name'] ?? _selectedLoan?['customer_name'])?.toString() ?? 'Customer';
    final amt = _receipt!['amount_paid'] ?? _amtCtrl.text;
    final text = MessageTemplates.loanPaymentReceipt(
      customerName: custName,
      amountPaid: amt,
      remainingBalance: _receipt!['new_principal_outstanding'] ?? 0,
      paymentMode: _paymentMode,
      receiptNo: _receipt!['receipt_number']?.toString(),
    );
    await WhatsAppUtils.sendMessage(context, phone, text);
  }

  Future<void> _printReceipt() async {
    if (_receipt == null) return;
    await DeviceActions.printKeyValueDocument(
      context: context,
      title: 'Payment Receipt',
      subtitle: 'Receipt #${_receipt!['receipt_number'] ?? '-'}',
      summaryRows: [
        MapEntry('Customer', '${_receipt!['customer_name'] ?? _selectedLoan?['customer_name'] ?? ''}'),
        MapEntry('Amount Received', AppDateUtils.formatCurrency(_receipt!['amount_paid'] ?? _amtCtrl.text)),
        MapEntry('Payment Mode', _paymentMode),
        MapEntry('Remaining Balance', AppDateUtils.formatCurrency(_receipt!['new_principal_outstanding'])),
        MapEntry('Date', AppDateUtils.formatDateTime(DateTime.now())),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final loan = _selectedLoan;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'COLLECT MONEY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emerald600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      _receipt != null ? 'Payment Confirmed' : 'Quick Collect',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimary,
                      ),
                    ),
                  ],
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
            child: SingleChildScrollView(
              child: _receipt != null
                  ? _buildReceiptStep()
                  : _buildCollectStep(loan),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptStep() {
    final custName =
        _receipt!['customer_name'] ?? _selectedLoan?['customer_name'] ?? 'Customer';
    final amt = _receipt!['amount_paid'] ?? _amtCtrl.text;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.75, end: 1.0),
              duration: const Duration(milliseconds: 350),
              curve: const Cubic(0.34, 1.56, 0.64, 1.0),
              builder: (_, s, c) => Transform.scale(scale: s, child: c),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.emerald600.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.circleCheck,
                    color: AppColors.emerald600, size: 36),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Received from $custName',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.textSecondary),
          ),
          Text(
            AppDateUtils.formatCurrency(amt),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 30, fontWeight: FontWeight.w900, color: context.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Receipt #${_receipt!['receipt_number'] ?? '-'} · $_paymentMode · Left: ${AppDateUtils.formatCurrency(_receipt!['new_principal_outstanding'])}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: context.textMuted),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _sendWhatsAppReceipt,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
            icon: const Icon(LucideIcons.messageCircle, size: 17),
            label: const Text('Send WhatsApp Receipt'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _printReceipt,
                  icon: const Icon(LucideIcons.printer, size: 15),
                  label: const Text('Print Receipt'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.textPrimary,
                    foregroundColor: context.cardBg,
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

  Widget _buildCollectStep(Map<String, dynamic>? loan) {
    final dueAmt = _toNum(loan?['current_due_amount'] ?? loan?['installment_amount']);
    final instAmt = _toNum(loan?['installment_amount']);
    final entered = double.tryParse(_amtCtrl.text.trim()) ?? 0;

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
        if (loan == null) ...[
          TextField(
            textInputAction: TextInputAction.search,
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              labelText: 'Select Borrower',
              hintText: 'Search borrower by name or phone...',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: context.textMuted),
            ),
          ),
          const SizedBox(height: 10),
          if (_loadingLoans)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_loans.isEmpty)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'No active loans found matching search.',
                style: TextStyle(fontSize: 12, color: context.textMuted),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _loans.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, idx) {
                  final l = _loans[idx];
                  return ListTile(
                    dense: true,
                    onTap: () => _selectLoan(l),
                    title: Text('${l['customer_name']}',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: context.textPrimary)),
                    subtitle: Text('${l['customer_phone']} · #${l['loan_account_number']}',
                        style: TextStyle(fontSize: 11, color: context.textMuted)),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Due: ${AppDateUtils.formatCurrency(l['current_due_amount'] ?? l['installment_amount'])}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              color: AppColors.emerald600),
                        ),
                        Text(
                          'Left: ${AppDateUtils.formatCurrency(l['principal_outstanding'])}',
                          style: TextStyle(fontSize: 10, color: context.textMuted),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ] else ...[
          // Selected Borrower Strip
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.emerald600.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.emerald500.withOpacity(0.3)),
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
                          const Text(
                            'SELECTED BORROWER',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.emerald600),
                          ),
                          Text(
                            '${loan['customer_name']}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: context.textPrimary),
                          ),
                          Text(
                            'Due Today: ${AppDateUtils.formatCurrency(dueAmt)} · Left: ${AppDateUtils.formatCurrency(loan['principal_outstanding'])}',
                            style: TextStyle(fontSize: 11, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (widget.preselectedLoan == null)
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedLoan = null);
                          _searchLoans(_searchCtrl.text);
                        },
                        child: const Text('Change'),
                      ),
                  ],
                ),
                if (_toNum(loan['overdue_amount']) > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '⚠️ Overdue: ${AppDateUtils.formatCurrency(loan['overdue_amount'])} (cleared first)',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.rose600),
                  ),
                ],
                if (loan['paid_until_date'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Paid up to ${loan['paid_until_date']}',
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.teal600),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amtCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            decoration: const InputDecoration(
              labelText: 'Enter Amount Received (₹)',
              prefixText: '₹ ',
            ),
          ),
          if (instAmt > 0 && entered > dueAmt) ...[
            const SizedBox(height: 4),
            Text(
              '✨ Pays ~${(entered / instAmt).floor()} installments in advance',
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.emerald600),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: Text('Due: ${AppDateUtils.formatCurrency(dueAmt)}',
                    style: const TextStyle(fontSize: 11)),
                onPressed: () => setState(() => _amtCtrl.text = '$dueAmt'),
              ),
              if (instAmt > 0)
                ActionChip(
                  label: Text('5 Days: ${AppDateUtils.formatCurrency(instAmt * 5)}',
                      style: const TextStyle(fontSize: 11)),
                  onPressed: () => setState(() => _amtCtrl.text = '${instAmt * 5}'),
                ),
              ActionChip(
                label: const Text('Full Balance', style: TextStyle(fontSize: 11)),
                onPressed: () =>
                    setState(() => _amtCtrl.text = '${loan['principal_outstanding'] ?? 0}'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Payment Mode',
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: context.textSecondary)),
          const SizedBox(height: 6),
          Row(
            children: [
              _modeCard('CASH', 'Cash', LucideIcons.banknote),
              const SizedBox(width: 8),
              _modeCard('UPI', 'UPI / QR', LucideIcons.smartphone),
              const SizedBox(width: 8),
              _modeCard('BANK', 'Bank Transfer', LucideIcons.landmark),
            ],
          ),
          if (_paymentMode != 'CASH') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _refCtrl,
              decoration: const InputDecoration(labelText: 'UTR / Transaction Reference (Optional)'),
            ),
          ],
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _submitting ? null : _executeCollect,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emerald600,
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
            label: Text(_submitting ? 'Processing...' : 'Confirm & Record Collection'),
          ),
        ],
      ],
    );
  }

  Widget _modeCard(String mode, String label, IconData icon) {
    final active = _paymentMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _paymentMode = mode),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: active
                ? AppColors.emerald600.withOpacity(0.14)
                : context.wellBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? AppColors.emerald600 : context.cardBorder,
              width: active ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 18, color: active ? AppColors.emerald600 : context.textSecondary),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: active ? AppColors.emerald600 : context.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
