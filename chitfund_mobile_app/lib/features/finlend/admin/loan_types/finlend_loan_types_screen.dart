import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/widgets/toast_overlay.dart';

/// FinLend Pro Loan Types / Schemes Setup (`/interest/more/loan-types`).
class FinLendLoanTypesScreen extends StatefulWidget {
  final VoidCallback onBack;

  const FinLendLoanTypesScreen({super.key, required this.onBack});

  @override
  State<FinLendLoanTypesScreen> createState() => _FinLendLoanTypesScreenState();
}

class _FinLendLoanTypesScreenState extends State<FinLendLoanTypesScreen> {
  bool _loading = true;
  bool _refreshing = false;
  List<Map<String, dynamic>> _schemes = [];

  @override
  void initState() {
    super.initState();
    _loadSchemes();
  }

  Future<void> _loadSchemes({bool isManual = false}) async {
    if (isManual) {
      setState(() => _refreshing = true);
    } else {
      setState(() => _loading = true);
    }
    try {
      final res = await DioClient.instance.get('/interest/schemes');
      if (res.data is Map && res.data['success'] == true) {
        _schemes = ((res.data['data'] as List<dynamic>?) ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _openCreateModal() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '2.00');
    final tenureCtrl = TextEditingController(text: '100');
    String freq = 'DAILY';
    String calcMethod = 'FLAT';
    bool saving = false;
    String formErr = '';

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
            canPop: !saving,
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
                        const Icon(LucideIcons.percent, size: 18, color: AppColors.indigo500),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('New Loan Type',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: ctx.textPrimary)),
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
                          color: AppColors.rose500.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.rose500.withOpacity(0.3)),
                        ),
                        child: Text(formErr, style: const TextStyle(color: AppColors.rose500, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Loan Name *'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Scheme Code (Optional)',
                        hintText: 'Auto-generated if left blank',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: freq,
                            decoration: const InputDecoration(labelText: 'Frequency'),
                            items: const [
                              DropdownMenuItem(value: 'DAILY', child: Text('DAILY')),
                              DropdownMenuItem(value: 'WEEKLY', child: Text('WEEKLY')),
                              DropdownMenuItem(value: 'MONTHLY', child: Text('MONTHLY')),
                            ],
                            onChanged: (v) => setModalState(() => freq = v ?? 'DAILY'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: calcMethod,
                            decoration: const InputDecoration(labelText: 'Method'),
                            items: const [
                              DropdownMenuItem(value: 'FLAT', child: Text('FLAT')),
                              DropdownMenuItem(
                                  value: 'REDUCING_BALANCE', child: Text('REDUCING')),
                              DropdownMenuItem(
                                  value: 'INTEREST_ONLY', child: Text('INTEREST ONLY')),
                            ],
                            onChanged: (v) =>
                                setModalState(() => calcMethod = v ?? 'FLAT'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: rateCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            decoration:
                                const InputDecoration(labelText: 'Interest Rate (%)'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: tenureCtrl,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Tenure Periods'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final rawName = nameCtrl.text.trim();
                              if (rawName.isEmpty) {
                                setModalState(() => formErr = 'Loan name is required.');
                                return;
                              }
                              final cleanCode = codeCtrl.text.trim().isNotEmpty
                                  ? codeCtrl.text.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9_-]'), '')
                                  : '${rawName.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '').padRight(3, 'X').substring(0, 3)}${DateTime.now().millisecondsSinceEpoch % 1000}';
                              setModalState(() {
                                saving = true;
                                formErr = '';
                              });
                              try {
                                final res = await DioClient.instance.post(
                                  '/interest/schemes',
                                  data: {
                                    'scheme_name': rawName,
                                    'scheme_code': cleanCode,
                                    'calculation_method': calcMethod,
                                    'interest_rate': double.tryParse(rateCtrl.text.trim()) ?? 0,
                                    'rate_period': 'MONTHLY',
                                    'repayment_frequency': freq,
                                    'tenure_periods':
                                        int.tryParse(tenureCtrl.text.trim()) ?? 100,
                                    'allocation_priority': 'PRINCIPAL_FIRST',
                                  },
                                );
                                if (res.data is Map && res.data['success'] == true) {
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ToastBanner.show(
                                      context,
                                      title: 'Saved',
                                      message: 'Loan type "$rawName" created.',
                                      type: ToastType.success,
                                    );
                                    _loadSchemes(isManual: true);
                                  }
                                } else {
                                  setModalState(() {
                                    saving = false;
                                    formErr = (res.data is Map ? res.data['message']?.toString() : null) ?? 'Failed to create loan scheme.';
                                  });
                                }
                              } catch (err) {
                                setModalState(() {
                                  saving = false;
                                  formErr = FriendlyError.getMessage(
                                      err, 'Failed to create loan scheme.');
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(saving ? 'Creating...' : 'Create Loan Type'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
    codeCtrl.dispose();
    rateCtrl.dispose();
    tenureCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _loadSchemes(isManual: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 15),
                label: const Text('More', style: TextStyle(fontSize: 12)),
              ),
              const Spacer(),
              IconButton(
                onPressed: _refreshing ? null : () => _loadSchemes(isManual: true),
                icon: Icon(LucideIcons.refreshCw, size: 18, color: context.textSecondary),
              ),
              ElevatedButton.icon(
                onPressed: _openCreateModal,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.indigo600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('New Type', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.15,
              ),
              itemCount: _schemes.length,
              itemBuilder: (_, idx) {
                final s = _schemes[idx];
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${s['scheme_name'] ?? ''}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: context.textPrimary),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          Text('${s['scheme_code'] ?? ''}',
                              style: TextStyle(fontSize: 10, color: context.textMuted)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.indigo600.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${s['repayment_frequency'] ?? ''} · ${s['calculation_method'] ?? ''}',
                          style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: AppColors.indigo500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s['interest_rate']}% ${(s['rate_period']?.toString() ?? 'monthly').toLowerCase()}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: AppColors.emerald600),
                          ),
                          Text(
                            '${s['default_tenure_periods'] ?? 0} installments',
                            style: TextStyle(fontSize: 10, color: context.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
