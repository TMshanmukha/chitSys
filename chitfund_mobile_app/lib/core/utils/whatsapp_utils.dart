import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/message_templates.dart';

typedef UrlLauncherFn = Future<bool> Function(Uri uri, {LaunchMode mode});

/// Reliable phone, WhatsApp (wa.me), SMS, and Email interaction utilities.
/// Strips spaces, +, -, and leading 0s, prepending India +91 for 10-digit numbers.
/// On WhatsApp failure, offers direct SMS fallback without crashing.
class WhatsAppUtils {
  WhatsAppUtils._();

  @visibleForTesting
  static UrlLauncherFn? launchUrlOverride;

  static Future<bool> _launch(Uri uri, {LaunchMode mode = LaunchMode.externalApplication}) async {
    if (launchUrlOverride != null) {
      return launchUrlOverride!(uri, mode: mode);
    }
    return launchUrl(uri, mode: mode);
  }

  /// Cleans spaces, symbols, and leading zeros, and defaults country code 91 for 10-digit numbers.
  static String? formatPhoneWithCountry(String? phone) {
    var cleanPhone = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    cleanPhone = cleanPhone.replaceFirst(RegExp(r'^0+'), '');
    if (cleanPhone.isEmpty) return null;
    if (cleanPhone.length == 10) return '91$cleanPhone';
    return cleanPhone;
  }

  /// Extracts local dialable digits (10-digit Indian format or normalized international digits).
  static String? cleanDialNumber(String? phone) {
    final trimmed = (phone ?? '').trim();
    if (trimmed.isEmpty) return null;
    final hasPlus = trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    return hasPlus ? '+$digits' : digits;
  }

  /// Builds the exact external `https://wa.me/...` URI for launching WhatsApp.
  static Uri? buildWhatsAppUri(
    String? phone,
    String text, {
    bool allowEmptyPhone = false,
  }) {
    final formatted = formatPhoneWithCountry(phone);
    if (formatted == null && !allowEmptyPhone) return null;
    final encoded = Uri.encodeComponent(text);
    final url = formatted != null
        ? 'https://wa.me/$formatted?text=$encoded'
        : 'https://wa.me/?text=$encoded';
    return Uri.parse(url);
  }

  static Future<void> sendMessage(
    BuildContext context,
    String? phone,
    String text, {
    bool allowEmptyPhone = false,
  }) async {
    final uri = buildWhatsAppUri(phone, text, allowEmptyPhone: allowEmptyPhone);
    if (uri == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid phone number saved for this customer.')),
        );
      }
      return;
    }

    var launched = false;
    try {
      launched = await _launch(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }

    if (!launched && context.mounted) {
      final hasPhone = formatPhoneWithCountry(phone) != null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          content: const Text('WhatsApp is not available or could not be opened.'),
          action: hasPhone
              ? SnackBarAction(
                  label: 'Send SMS',
                  onPressed: () => sendSms(context, phone, text),
                )
              : null,
        ),
      );
    }
  }

  static Future<void> sendSms(
    BuildContext context,
    String? phone,
    String text,
  ) async {
    final clean = cleanDialNumber(phone);
    if (clean == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid phone number available for SMS.')),
        );
      }
      return;
    }

    final uri = Uri(
      scheme: 'sms',
      path: clean,
      queryParameters: {'body': text},
    );
    try {
      final ok = await _launch(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open messaging app on this device.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open messaging app on this device.')),
        );
      }
    }
  }

  static Future<void> dialPhone(BuildContext context, String? phone) async {
    final clean = cleanDialNumber(phone);
    if (clean == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No phone number available to call.')),
        );
      }
      return;
    }
    final uri = Uri(scheme: 'tel', path: clean);
    try {
      final ok = await _launch(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open phone dialer.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open phone dialer.')),
        );
      }
    }
  }

  static Future<void> sendEmail(
    BuildContext context,
    String? email, {
    String? subject,
    String? body,
  }) async {
    final clean = (email ?? '').trim();
    if (clean.isEmpty || !clean.contains('@')) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid email address available.')),
        );
      }
      return;
    }
    final uri = Uri(
      scheme: 'mailto',
      path: clean,
      queryParameters: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (body != null && body.isNotEmpty) 'body': body,
      },
    );
    try {
      final ok = await _launch(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open email app.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open email app.')),
        );
      }
    }
  }

  static String getReceiptText(Map<String, dynamic> receipt) =>
      MessageTemplates.chitReceipt(receipt);

  static String getChartReminderText(
    Map<String, dynamic> member,
    Map<String, dynamic>? group,
    int totalPeriods, {
    String periodLabel = 'Periods',
  }) {
    return MessageTemplates.chitProgressReminder(
      customerName: member['full_name']?.toString() ?? 'Valued Customer',
      schemeName: group?['group_name']?.toString() ?? 'Chit Plan',
      installmentAmount: group?['installment_amount'] ?? 0,
      totalPaid: member['totalPaid'] ?? 0,
      amountRemaining: member['amountRemaining'] ?? 0,
      periodsPaid: member['daysPaid'] ?? 0,
      totalPeriods: totalPeriods,
      periodsPending: member['daysLeft'] ?? 0,
      periodUnit: periodLabel == 'Periods' ? 'Installments' : periodLabel,
    );
  }

  static String getPassbookText(
    Map<String, dynamic> member,
    Map<String, dynamic> passbookData, {
    Map<String, dynamic>? specificGroup,
  }) {
    final summary = (passbookData['summary'] as Map?) ?? {};
    final groupsCount = (passbookData['enrolledGroups'] as List?)?.length ?? (specificGroup != null ? 1 : 0);
    final receiptsCount = (passbookData['collections'] as List?)?.length ?? 0;

    return MessageTemplates.chitPassbookSummary(
      customerName: member['full_name']?.toString() ?? 'Valued Customer',
      specificSchemeName: specificGroup?['group_name']?.toString(),
      activePlansCount: groupsCount,
      totalPaid: summary['totalPaid'] ?? 0,
      dividendsEarned: summary['totalDividendsEarned'] ?? 0,
      prizeWon: summary['totalPrizeMoneyWon'] ?? 0,
      balanceSummary: summary['netPosition'] ?? 0,
      totalPaymentsCount: receiptsCount,
    );
  }

  static String getPaymentReminderText({
    String? memberName,
    String? groupName,
    String? groupCode,
    dynamic ticketNumber,
    dynamic amount,
    dynamic date,
    String? cycleLabel,
  }) {
    return MessageTemplates.chitPaymentDueReminder(
      customerName: memberName,
      schemeName: groupName,
      amount: amount,
      dueDate: date,
      cycleLabel: cycleLabel,
    );
  }
}
