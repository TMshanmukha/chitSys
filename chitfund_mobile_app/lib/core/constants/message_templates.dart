import '../storage/secure_storage_service.dart';
import '../utils/date_utils.dart';

/// Supported languages for customer-facing messages.
/// Defaults to `'en'` (matching website); `'te'` Telugu templates are also ready.
enum AppMessageLanguage { en, te }

/// Single centralized source of truth for all customer & operational message templates.
/// Removes internal system jargon ("Subscriber", "Ticket #", DB codes, website branding noise)
/// and formats natural, polite messages in the configured language.
class MessageTemplates {
  MessageTemplates._();

  static AppMessageLanguage _language = AppMessageLanguage.en;
  static String _chitBusinessName = 'our Chit Office';
  static String _lendingBusinessName = 'our Loan Office';

  static AppMessageLanguage get currentLanguage => _language;

  static Future<void> loadConfig() async {
    final lang = await SecureStorageService.getMessageLanguage();
    _language = lang == 'te' ? AppMessageLanguage.te : AppMessageLanguage.en;
    final cfg = await SecureStorageService.getCompanyConfig();
    final customName = cfg?['companyName']?.toString().trim() ?? '';
    if (customName.isNotEmpty) {
      _chitBusinessName = customName;
      _lendingBusinessName = customName;
    }
  }

  static void setLanguage(AppMessageLanguage lang) {
    _language = lang;
  }

  static void setBusinessNames({String? chitName, String? lendingName}) {
    if (chitName != null && chitName.trim().isNotEmpty) {
      _chitBusinessName = chitName.trim();
    }
    if (lendingName != null && lendingName.trim().isNotEmpty) {
      _lendingBusinessName = lendingName.trim();
    }
  }

  static String _cleanMode(dynamic mode) {
    final m = (mode ?? 'CASH').toString().trim().toUpperCase();
    switch (m) {
      case 'CASH':
        return 'Cash';
      case 'UPI':
        return 'UPI';
      case 'BANK_TRANSFER':
      case 'NEFT_RTGS':
        return 'Bank Transfer';
      default:
        return m.isEmpty ? 'Cash' : m;
    }
  }

  /// Customer-facing chit payment receipt.
  static String chitReceipt(
    Map<String, dynamic> receipt, {
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final customer = (receipt['memberName'] ?? receipt['member_name'] ?? 'Valued Customer').toString().trim();
    final planName = (receipt['groupName'] ?? receipt['group_name'] ?? 'Chit Plan').toString().trim();
    final amount = AppDateUtils.formatIndianNumber(receipt['amount'] ?? 0);
    final mode = _cleanMode(receipt['paymentMethod'] ?? receipt['payment_method']);
    final staff = (receipt['agentName'] ?? receipt['agent_name'] ?? 'Our Team').toString().trim();
    final refNo = (receipt['receiptNumber'] ?? receipt['receipt_number'] ?? '-').toString().trim();
    final rawDate = receipt['date'] ?? receipt['collection_date'];
    final dateStr = rawDate != null ? AppDateUtils.formatDate(rawDate) : 'Today';

    if (l == AppMessageLanguage.te) {
      return '''*చెల్లింపు రసీదు — $_chitBusinessName*
ప్రియమైన $customer గారికి,

మీ చిట్ చెల్లింపు అందింది:
• చెల్లించిన మొత్తం: ₹$amount
• చిట్ పథకం: $planName
• తేదీ: $dateStr
• చెల్లింపు విధానం: $mode
• సేకరించిన వారు: $staff
• రసీదు నం: $refNo

మీ సకాల చెల్లింపుకు ధన్యవాదాలు!''';
    }

    return '''*Payment Receipt — $_chitBusinessName*
Dear $customer,

We have received your chit payment. Here are your details:
• Amount Paid: ₹$amount
• Chit Plan: $planName
• Payment Date: $dateStr
• Paid By: $mode
• Collected By: $staff
• Receipt Reference: $refNo

Thank you for your timely payment!''';
  }

  /// Customer-facing chit installment progress / schedule reminder.
  static String chitProgressReminder({
    required String customerName,
    required String schemeName,
    required dynamic installmentAmount,
    required dynamic totalPaid,
    required dynamic amountRemaining,
    required dynamic periodsPaid,
    required int totalPeriods,
    required dynamic periodsPending,
    String periodUnit = 'Installments',
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final cleanCustomer = customerName.trim().isEmpty ? 'Valued Customer' : customerName.trim();
    final cleanScheme = schemeName.trim().isEmpty ? 'your chit plan' : schemeName.trim();
    final inst = AppDateUtils.formatIndianNumber(installmentAmount ?? 0);
    final paid = AppDateUtils.formatIndianNumber(totalPaid ?? 0);
    final rem = AppDateUtils.formatIndianNumber(amountRemaining ?? 0);

    if (l == AppMessageLanguage.te) {
      return '''*చెల్లింపు గుర్తుచేయడం — $_chitBusinessName*
ప్రియమైన $cleanCustomer గారికి,

మీ చిట్ పథకం ($cleanScheme) వివరాలు:
• వాయిదా మొత్తం: ₹$inst
• ఇప్పటి వరకు చెల్లించినది: ₹$paid ($periodsPaid / $totalPeriods)
• మిగిలిన మొత్తం: ₹$rem ($periodsPending మిగిలి ఉన్నాయి)

దయచేసి మీ వీలును బట్టి తదుపరి వాయిదాను చెల్లించండి.
ధన్యవాదాలు!''';
    }

    return '''*Payment Reminder — $_chitBusinessName*
Dear $cleanCustomer,

This is a friendly reminder regarding your chit plan ($cleanScheme):
• Installment Amount: ₹$inst
• Total Paid So Far: ₹$paid ($periodsPaid of $totalPeriods $periodUnit)
• Balance Remaining: ₹$rem ($periodsPending $periodUnit left)

Kindly pay your upcoming installment at your convenience.
Thank you for choosing $_chitBusinessName!''';
  }

  /// Customer-facing chit account passbook summary.
  static String chitPassbookSummary({
    required String customerName,
    String? specificSchemeName,
    required int activePlansCount,
    required dynamic totalPaid,
    required dynamic dividendsEarned,
    required dynamic prizeWon,
    required dynamic balanceSummary,
    required int totalPaymentsCount,
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final cleanCustomer = customerName.trim().isEmpty ? 'Valued Customer' : customerName.trim();
    final planLine = (specificSchemeName != null && specificSchemeName.trim().isNotEmpty)
        ? '• Chit Plan: ${specificSchemeName.trim()}\n'
        : '• Active Chit Plans: $activePlansCount\n';
    final paid = AppDateUtils.formatIndianNumber(totalPaid ?? 0);
    final div = AppDateUtils.formatIndianNumber(dividendsEarned ?? 0);
    final prize = AppDateUtils.formatIndianNumber(prizeWon ?? 0);
    final bal = AppDateUtils.formatIndianNumber(balanceSummary ?? 0);

    if (l == AppMessageLanguage.te) {
      return '''*ఖాతా సారాంశం — $_chitBusinessName*
ప్రియమైన $cleanCustomer గారికి,

మీ చిట్ ఖాతా వివరాలు:
• మొత్తం చెల్లించినది: ₹$paid
• డివిడెండ్ లాభం: ₹$div
• పొందిన ప్రైజ్ మొత్తం: ₹$prize
• ప్రస్తుత బ్యాలెన్స్ సారాంశం: ₹$bal
• నమోదైన చెల్లింపులు: $totalPaymentsCount

ఏవైనా సందేహాలకు మమ్మల్ని సంప్రదించండి.
ధన్యవాదాలు, $_chitBusinessName''';
    }

    return '''*Account Summary — $_chitBusinessName*
Dear $cleanCustomer,

Here is a summary of your chit account:
$planLine• Total Paid: ₹$paid
• Dividend Benefit: ₹$div
• Prize Amount Received: ₹$prize
• Current Balance Summary: ₹$bal
• Total Payments Recorded: $totalPaymentsCount

If you have any questions, please feel free to contact us.
Warm regards, $_chitBusinessName''';
  }

  /// Customer-facing due payment reminder (collections & member info).
  static String chitPaymentDueReminder({
    String? customerName,
    String? schemeName,
    dynamic amount,
    dynamic dueDate,
    String? cycleLabel,
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final name = (customerName ?? '').trim().isEmpty ? 'Valued Customer' : customerName!.trim();
    final plan = (schemeName ?? '').trim().isEmpty ? 'your chit plan' : schemeName!.trim();
    final amtStr = AppDateUtils.formatIndianNumber(amount ?? 0);
    final dateStr = dueDate != null ? AppDateUtils.formatDate(dueDate) : 'Today';
    final freqText = (cycleLabel ?? '').trim().isEmpty ? 'installment' : cycleLabel!.trim().toLowerCase();

    if (l == AppMessageLanguage.te) {
      return '''*చెల్లింపు గుర్తుచేయడం — $_chitBusinessName*
ప్రియమైన $name గారికి,

మీ $plan చిట్ $freqText ₹$amtStr ($dateStr) చెల్లించవలసి ఉంది.
దయచేసి నగదు లేదా UPI ద్వారా చెల్లించండి.
ధన్యవాదాలు!''';
    }

    return '''*Payment Reminder — $_chitBusinessName*
Dear $name,

A gentle reminder that your $freqText for $plan is due:
• Due Amount: ₹$amtStr
• Due Date: $dateStr

You can pay by Cash or UPI to our collection staff or at our office.
Thank you!''';
  }

  /// Customer-facing FinLend new loan approval confirmation.
  static String loanApprovalConfirmation({
    required String customerName,
    required dynamic principalAmount,
    required dynamic installmentAmount,
    required String repaymentMode,
    required String startDateStr,
    String? referenceNo,
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final name = customerName.trim().isEmpty ? 'Valued Customer' : customerName.trim();
    final principal = AppDateUtils.formatIndianNumber(principalAmount ?? 0);
    final inst = AppDateUtils.formatIndianNumber(installmentAmount ?? 0);
    final modeText = repaymentMode.toUpperCase().contains('INTEREST') || repaymentMode.toUpperCase() == 'MONTHLY'
        ? 'Monthly'
        : 'Daily';

    if (l == AppMessageLanguage.te) {
      return '''*లోన్ నిర్ధారణ — $_lendingBusinessName*
ప్రియమైన $name గారికి,

మీ ₹$principal లోన్ $startDateStr నాడు మంజూరైంది.
• వాయిదా మొత్తం: ₹$inst ($modeText)
${(referenceNo ?? '').isNotEmpty ? '• రిఫరెన్స్ నం: $referenceNo\n' : ''}
ధన్యవాదాలు — $_lendingBusinessName!''';
    }

    return '''*Loan Confirmation — $_lendingBusinessName*
Dear $name,

Your loan of ₹$principal has been approved and given to you on $startDateStr.
• Installment Amount: ₹$inst ($modeText)
${(referenceNo ?? '').isNotEmpty ? '• Loan Reference: $referenceNo\n' : ''}
Thank you for choosing $_lendingBusinessName!''';
  }

  /// Unified FinLend customer payment receipt across QuickCollect, Collect & Agent Portal.
  static String loanPaymentReceipt({
    required String customerName,
    required dynamic amountPaid,
    required dynamic remainingBalance,
    dynamic paymentMode,
    dynamic paymentDate,
    String? receiptNo,
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final name = customerName.trim().isEmpty ? 'Valued Customer' : customerName.trim();
    final amt = AppDateUtils.formatIndianNumber(amountPaid ?? 0);
    final rem = AppDateUtils.formatIndianNumber(remainingBalance ?? 0);
    final mode = _cleanMode(paymentMode);
    final dateStr = paymentDate != null ? AppDateUtils.formatDate(paymentDate) : AppDateUtils.formatDate(AppDateUtils.getServerDateIST());

    if (l == AppMessageLanguage.te) {
      return '''*చెల్లింపు రసీదు — $_lendingBusinessName*
ప్రియమైన $name గారికి,

మీ లోన్ చెల్లింపు అందింది:
• చెల్లించిన మొత్తం: ₹$amt
• తేదీ: $dateStr
• చెల్లింపు విధానం: $mode
• మిగిలిన బాకీ: ₹$rem
${(receiptNo ?? '').isNotEmpty ? '• రసీదు నం: $receiptNo\n' : ''}
మీ సకాల చెల్లింపుకు ధన్యవాదాలు!''';
    }

    return '''*Payment Receipt — $_lendingBusinessName*
Dear $name,

Thank you for your loan payment! Here are your details:
• Amount Paid: ₹$amt
• Paid On: $dateStr
• Payment Mode: $mode
• Remaining Loan Balance: ₹$rem
${(receiptNo ?? '').isNotEmpty ? '• Receipt Reference: $receiptNo\n' : ''}
Thank you for paying on time!''';
  }

  /// Customer-facing FinLend account passbook summary.
  static String loanAccountSummary({
    required String customerName,
    required dynamic totalTaken,
    required dynamic totalPaid,
    required dynamic balanceRemaining,
    required int activeLoansCount,
    AppMessageLanguage? lang,
  }) {
    final l = lang ?? _language;
    final name = customerName.trim().isEmpty ? 'Valued Customer' : customerName.trim();
    final taken = AppDateUtils.formatIndianNumber(totalTaken ?? 0);
    final paid = AppDateUtils.formatIndianNumber(totalPaid ?? 0);
    final rem = AppDateUtils.formatIndianNumber(balanceRemaining ?? 0);

    if (l == AppMessageLanguage.te) {
      return '''*లోన్ ఖాతా సారాంశం — $_lendingBusinessName*
ప్రియమైన $name గారికి,

మీ లోన్ వివరాలు:
• తీసుకున్న మొత్తం: ₹$taken
• ఇప్పటివరకు చెల్లించినది: ₹$paid
• మిగిలిన బ్యాలెన్స్: ₹$rem
• యాక్టివ్ లోన్లు: $activeLoansCount

సందేహాలకు మమ్మల్ని సంప్రదించండి.
$_lendingBusinessName''';
    }

    return '''*Loan Account Summary — $_lendingBusinessName*
Dear $name,

Here is your current loan summary:
• Total Loan Taken: ₹$taken
• Total Paid So Far: ₹$paid
• Balance Remaining: ₹$rem
• Active Loans: $activeLoansCount

For any help with repayments, please reach out to us anytime.
Warm regards, $_lendingBusinessName''';
  }

  /// Staff/internal daily summary share (Reports screen).
  static String staffDailyCollectionSummary({
    required String dateStr,
    required dynamic totalCollected,
    required dynamic cashCollected,
    required dynamic digitalCollected,
    required dynamic collectionRate,
    required int overdueCount,
    required dynamic overdueAmount,
    required dynamic foremanCommission,
  }) {
    return '''*$_chitBusinessName — Daily Collection Summary*
Date: $dateStr
----------------------------------
Total Collected: ${AppDateUtils.formatCurrency(totalCollected)}
Cash Collected: ${AppDateUtils.formatCurrency(cashCollected)}
UPI / Bank Collected: ${AppDateUtils.formatCurrency(digitalCollected)}
Collection Rate: ${collectionRate ?? 100}%
Pending Overdue: $overdueCount Members (${AppDateUtils.formatCurrency(overdueAmount)})
Foreman Commission: ${AppDateUtils.formatCurrency(foremanCommission)}''';
  }

  /// Staff/internal shift handover share (FinLend Agent).
  static String staffShiftHandoverSummary({
    required String agentName,
    required String dateStr,
    required dynamic totalCollected,
    required dynamic cashAmount,
    required dynamic upiAmount,
    required int receiptsCount,
  }) {
    return '''*$_lendingBusinessName — Shift Handover*
Staff: $agentName
Date: $dateStr
Total Collections: ${AppDateUtils.formatCurrency(totalCollected)}
Cash in Hand: ${AppDateUtils.formatCurrency(cashAmount)}
UPI Collected: ${AppDateUtils.formatCurrency(upiAmount)}
Receipts Count: $receiptsCount
Status: Handed over to Cashier / Admin.''';
  }
}
