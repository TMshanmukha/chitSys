import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/constants/message_templates.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../core/utils/whatsapp_utils.dart';
import '../../../../shared/widgets/customer_avatar.dart';
import '../../../../shared/widgets/photo_picker_field.dart';
import '../../shared/new_loan_modal.dart';
import '../../shared/quick_collect_sheet.dart';

/// FinLend Pro Borrower Passbook, 5-Column Daily Progress Grid & Ledger (`/interest/customers/:id`).
class FinLendPassbookScreen extends StatefulWidget {
  final int customerId;
  final VoidCallback onBack;

  const FinLendPassbookScreen({
    super.key,
    required this.customerId,
    required this.onBack,
  });

  @override
  State<FinLendPassbookScreen> createState() => _FinLendPassbookScreenState();
}

class _FinLendPassbookScreenState extends State<FinLendPassbookScreen> {
  bool _loading = true;
  String _error = '';
  Map<String, dynamic>? _data;
  String _activeTab = 'CHARTS'; // CHARTS | STATEMENT | LOANS
  final Map<dynamic, bool> _showAllDaysMap = {};
  final Set<dynamic> _expandedLoanIds = {};
  VoidCallback? _unsubSocket;

  @override
  void initState() {
    super.initState();
    _loadPassbook();
    _unsubSocket = SocketService.instance.subscribe(
      ['finlend:collections', 'finlend:loans', 'finlend:customers', 'collections', 'loans'],
      (_) {
        if (mounted) _loadPassbook();
      },
    );
  }

  @override
  void dispose() {
    _unsubSocket?.call();
    super.dispose();
  }

  double _toNum(dynamic val) => double.tryParse(val?.toString() ?? '0') ?? 0;

  Future<void> _loadPassbook() async {
    try {
      final res = await DioClient.instance.get('/interest/customers/${widget.customerId}');
      if (res.data is Map && res.data['success'] == true) {
        _data = Map<String, dynamic>.from((res.data['data'] as Map?) ?? {});
        _error = '';
      } else {
        _error = 'Unable to load customer passbook.';
      }
    } catch (err) {
      _error = FriendlyError.getMessage(err, 'Failed to fetch customer profile.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditCustomer() async {
    final cust = (_data?['customer'] as Map<String, dynamic>?) ?? {};
    final nameCtrl = TextEditingController(text: cust['full_name']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: cust['phone']?.toString() ?? '');
    final cityCtrl = TextEditingController(text: cust['city']?.toString() ?? '');
    final addrCtrl = TextEditingController(text: cust['address']?.toString() ?? '');
    String? photoUrl = cust['photo_url']?.toString();
    String? gender = cust['gender']?.toString();
    bool photoUploading = false;
    bool saving = false;
    String err = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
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
                  Text('Edit Customer Profile',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16, color: ctx.textPrimary)),
                  if (err.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(err,
                          style: const TextStyle(color: AppColors.rose600, fontSize: 12)),
                    ),
                  const SizedBox(height: 10),
                  PhotoPickerField(
                    label: 'Customer Photo',
                    photoUrl: photoUrl,
                    name: nameCtrl.text.trim(),
                    gender: gender,
                    onPhotoChanged: (url) => setModalState(() {
                      photoUrl = url;
                      err = '';
                    }),
                    onGenderChanged: (g) => setModalState(() => gender = g),
                    onUploadingChanged: (busy) => setModalState(() => photoUploading = busy),
                    onError: (msg) => setModalState(() => err = msg),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Customer Full Name *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: '10-Digit Mobile *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: (saving || photoUploading)
                        ? null
                        : () async {
                            if (nameCtrl.text.trim().isEmpty) {
                              setModalState(() => err = 'Customer full name is required');
                              return;
                            }
                            if (phoneCtrl.text.trim().length < 10) {
                              setModalState(() =>
                                  err = 'Valid 10-digit mobile number is required');
                              return;
                            }
                            setModalState(() => saving = true);
                            try {
                              final res = await DioClient.instance.put(
                                '/interest/customers/${widget.customerId}',
                                data: {
                                  ...cust,
                                  'full_name': nameCtrl.text.trim(),
                                  'phone': phoneCtrl.text.trim(),
                                  'city': cityCtrl.text.trim(),
                                  'address': addrCtrl.text.trim(),
                                  'photo_url': photoUrl ?? '',
                                  'gender': gender ?? '',
                                },
                              );
                              if (res.data is Map && res.data['success'] == true) {
                                if (ctx.mounted) Navigator.pop(ctx);
                                _loadPassbook();
                              }
                            } catch (e) {
                              setModalState(() {
                                saving = false;
                                err = FriendlyError.getMessage(
                                    e, 'Failed to update customer details');
                              });
                            }
                          },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.indigo600,
                        foregroundColor: Colors.white),
                    child: Text(saving ? 'Saving...' : 'Save Changes'),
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
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error.isNotEmpty || _data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.circleAlert, size: 40, color: AppColors.rose600),
              const SizedBox(height: 10),
              Text(_error.isEmpty ? 'Unable to load customer passbook.' : _error, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(onPressed: widget.onBack, child: const Text('Go Back')),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() => _loading = true);
                      _loadPassbook();
                    },
                    icon: const Icon(LucideIcons.refreshCw, size: 15),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final cust = (_data!['customer'] as Map<String, dynamic>?) ?? {};
    final loans = ((_data!['loans'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final ledger = ((_data!['ledger'] as List<dynamic>?) ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    double totalTaken = 0;
    double totalPrincipalPaid = 0;
    double totalInterestPaid = 0;
    double balanceToClose = 0;
    for (final l in loans) {
      totalTaken += _toNum(l['principal_amount']);
      totalPrincipalPaid += _toNum(l['total_principal_paid']);
      totalInterestPaid += _toNum(l['total_interest_paid']);
      balanceToClose +=
          _toNum(l['principal_outstanding']) + _toNum(l['interest_outstanding']);
    }
    double totalPaid = totalPrincipalPaid + totalInterestPaid;
    if (_toNum(cust['total_collected']) > totalPaid) {
      totalPaid = _toNum(cust['total_collected']);
    }
    final totalPayable = totalPaid + balanceToClose;
    final progressPercent =
        totalPayable > 0 ? ((totalPaid / totalPayable) * 100).round().clamp(0, 100) : 0;
    final overdueTotal = _toNum(cust['total_pending_overdue']);
    final activeLoansCount =
        loans.where((l) => l['loan_status']?.toString() == 'ACTIVE').length;
    final firstActiveLoan = loans.cast<Map<String, dynamic>?>().firstWhere(
          (l) => l?['loan_status'] == 'ACTIVE',
          orElse: () => loans.isNotEmpty ? loans.first : null,
        );

    return RefreshIndicator(
      onRefresh: _loadPassbook,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
        children: [
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(LucideIcons.arrowLeft, size: 15),
                label: const Text('Customers', style: TextStyle(fontSize: 12)),
              ),
              const Spacer(),
              IconButton.filledTonal(
                onPressed: () =>
                    WhatsAppUtils.dialPhone(context, cust['phone']?.toString() ?? ''),
                icon: const Icon(LucideIcons.phone, size: 16),
              ),
              const SizedBox(width: 6),
              ElevatedButton.icon(
                onPressed: () {
                  final text = MessageTemplates.loanAccountSummary(
                    customerName: cust['full_name']?.toString() ?? 'Valued Customer',
                    totalTaken: totalTaken,
                    totalPaid: totalPaid,
                    balanceRemaining: balanceToClose,
                    activeLoansCount: activeLoansCount,
                  );
                  WhatsAppUtils.sendMessage(
                      context, cust['phone']?.toString() ?? '', text);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.emerald600,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(LucideIcons.messageCircle, size: 15),
                label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Borrower Profile Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _avatar(cust),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${cust['full_name'] ?? ''}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: context.textPrimary)),
                          Text(
                            '${cust['phone'] ?? ''}${(cust['city']?.toString().trim().isNotEmpty ?? false) ? ' · ${cust['city']}' : ''}',
                            style: TextStyle(fontSize: 12, color: context.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    TextButton(onPressed: _openEditCustomer, child: const Text('Edit')),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: firstActiveLoan == null
                            ? null
                            : () => QuickCollectSheet.show(
                                  context,
                                  preselectedLoan: {
                                    ...firstActiveLoan,
                                    'customer_id': cust['id'],
                                    'customer_name': cust['full_name'],
                                    'customer_phone': cust['phone'],
                                  },
                                  onSuccess: (_) => _loadPassbook(),
                                ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.emerald600,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(LucideIcons.coins, size: 15),
                        label: const Text('Collect Money', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => NewLoanModal.show(
                          context,
                          initialCustomerId: widget.customerId,
                          initialCustomer: cust,
                          onCreated: (_) => _loadPassbook(),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.indigo600,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(LucideIcons.plus, size: 15),
                        label: const Text('New Loan', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 3 Big KPIs
          Row(
            children: [
              _kpiTile('Taken', AppDateUtils.formatCurrency(totalTaken), AppColors.indigo500),
              const SizedBox(width: 8),
              _kpiTile('Paid', AppDateUtils.formatCurrency(totalPaid), AppColors.emerald600),
              const SizedBox(width: 8),
              _kpiTile('Balance Left', AppDateUtils.formatCurrency(balanceToClose),
                  AppColors.purple500),
            ],
          ),

          if (overdueTotal > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rose600.withOpacity(0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.rose500.withOpacity(0.35)),
              ),
              child: Text(
                '⚠️ Overdue Pending: ${AppDateUtils.formatCurrency(overdueTotal)}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 12, color: AppColors.rose600),
              ),
            ),
          ],

          const SizedBox(height: 12),
          // Overall Progress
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Overall Repayment Progress',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: context.textPrimary)),
                    Text('$progressPercent%',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: AppColors.indigo500)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progressPercent / 100.0,
                    minHeight: 8,
                    color: AppColors.indigo600,
                    backgroundColor: context.wellBg,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.6,
                  children: [
                    _miniPill('Principal Repaid', AppDateUtils.formatCurrency(totalPrincipalPaid)),
                    _miniPill('Interest Repaid', AppDateUtils.formatCurrency(totalInterestPaid)),
                    _miniPill('Balance Left', AppDateUtils.formatCurrency(balanceToClose)),
                    _miniPill('Active Loans', '$activeLoansCount Active'),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 3 Tabs
          Row(
            children: [
              _tabBtn('CHARTS', 'Days & Charts'),
              const SizedBox(width: 6),
              _tabBtn('STATEMENT', 'Passbook (${ledger.length})'),
              const SizedBox(width: 6),
              _tabBtn('LOANS', 'Loans (${loans.length})'),
            ],
          ),
          const SizedBox(height: 12),

          if (_activeTab == 'CHARTS')
            ...loans.map((loan) => _buildDailyGridCard(loan))
          else if (_activeTab == 'STATEMENT')
            ...ledger.map((tx) {
              final amt = _toNum(tx['amount'] ?? tx['amount_collected']);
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
                          Text(
                            '${tx['receipt_number'] ?? tx['type'] ?? 'Transaction'}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: context.textPrimary),
                          ),
                          Text(
                            '${AppDateUtils.formatDate(tx['date'] ?? tx['collection_date'])} · ${tx['payment_method'] ?? ''}',
                            style: TextStyle(fontSize: 11, color: context.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      AppDateUtils.formatCurrency(amt),
                      style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: AppColors.emerald600),
                    ),
                  ],
                ),
              );
            })
          else
            ...loans.map((loan) {
              final lId = loan['id'];
              final exp = _expandedLoanIds.contains(lId);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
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
                        if (exp) {
                          _expandedLoanIds.remove(lId);
                        } else {
                          _expandedLoanIds.add(lId);
                        }
                      }),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${loan['loan_account_number'] ?? ''}',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: context.textPrimary)),
                                Text(
                                  'Principal ${AppDateUtils.formatCurrency(loan['principal_amount'])} · ${loan['loan_status']}',
                                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                              exp ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                              size: 16,
                              color: context.textMuted),
                        ],
                      ),
                    ),
                    if (exp) ...[
                      const Divider(height: 16),
                      Text(
                        'Rate: ${loan['interest_rate']}% · Frequency: ${loan['repayment_frequency']} · Disbursement: ${AppDateUtils.formatDate(loan['disbursement_date'])}',
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Outstanding: ${AppDateUtils.formatCurrency(_toNum(loan['principal_outstanding']) + _toNum(loan['interest_outstanding']))}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.indigo500),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDailyGridCard(Map<String, dynamic> loan) {
    final completed = int.tryParse('${loan['completed_installments'] ?? 0}') ?? 0;
    final total =
        (int.tryParse('${loan['total_installments'] ?? loan['tenure_periods'] ?? 1}') ?? 1)
            .clamp(1, 3650);
    final showAll = _showAllDaysMap[loan['id']] == true;
    final countToRender = showAll ? total : (total > 25 ? 25 : total);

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${loan['loan_account_number'] ?? ''}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: context.textPrimary)),
                    Text(
                      '$completed / $total Installments Completed',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                AppDateUtils.formatCurrency(loan['installment_amount']),
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.indigo500),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.4,
            ),
            itemCount: countToRender,
            itemBuilder: (_, idx) {
              final dayNum = idx + 1;
              final done = dayNum <= completed;
              return Container(
                decoration: BoxDecoration(
                  color: done
                      ? AppColors.emerald600.withOpacity(0.16)
                      : context.wellBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: done
                        ? AppColors.emerald600.withOpacity(0.5)
                        : context.cardBorder,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  done ? '✓ $dayNum' : '$dayNum',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: done ? AppColors.emerald600 : context.textMuted,
                  ),
                ),
              );
            },
          ),
          if (total > 25) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () =>
                  setState(() => _showAllDaysMap[loan['id']] = !showAll),
              child: Text(showAll ? 'Show Less' : 'Show All $total Days'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _avatar(Map<String, dynamic> c) {
    return CustomerAvatar(
      photoUrl: c['photo_url']?.toString(),
      name: c['full_name']?.toString(),
      gender: c['gender']?.toString(),
      size: 52,
    );
  }

  Widget _kpiTile(String label, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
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
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniPill(String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.wellBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          Text(val,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 11, color: context.textPrimary),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _tabBtn(String key, String label) {
    final active = _activeTab == key;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = key),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppColors.indigo600 : context.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? AppColors.indigo600 : context.cardBorder),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : context.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
