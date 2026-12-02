import 'dart:convert';

/// Direct port of frontend/src/utils/notificationFormatter.js.
class NotificationFormatter {
  NotificationFormatter._();

  static String cleanText(String? text) {
    if (text == null || text.isEmpty) return '';
    var cleaned = text;

    if (cleaned.startsWith('{') && cleaned.endsWith('}')) {
      try {
        final parsed = jsonDecode(cleaned);
        if (parsed is Map) {
          if (parsed['message'] is String) {
            cleaned = parsed['message'];
          } else if (parsed['error'] is String) {
            cleaned = parsed['error'];
          }
        }
      } catch (_) {}
    }

    final replacements = <RegExp, String>{
      RegExp(r'\bSUPER_ADMIN\b'): 'Super Admin',
      RegExp(r'\bCOLLECTION_AGENT\b'): 'Field Agent',
      RegExp(r'\bDOUBLE_CHIT\b'): 'Double Chit',
      RegExp(r'\bAUCTION_CHIT\b'): 'Auction Chit',
      RegExp(r'\bDAILY_ROUTE\b'): 'Daily Chit',
      RegExp(r'\bMONTHLY_ROUTE\b'): 'Monthly Chit',
      RegExp(r'\bPENDING_RECOVERY\b'): 'Pending Recovery',
      RegExp(r'\bBANK_TRANSFER\b'): 'Bank Transfer',
      RegExp(r'\bNEFT_RTGS\b'): 'Bank Transfer',
      RegExp(r'\bCHEQUE\b'): 'Cheque',
      RegExp(r'\bCASH\b'): 'Cash',
      RegExp(r'\bUPI\b'): 'UPI',
      RegExp(r'\bAPPROVED\b'): 'Approved',
      RegExp(r'\bREJECTED\b'): 'Rejected',
      RegExp(r'\bSUBMITTED\b'): 'Submitted',
      RegExp(r'\bVERIFIED\b'): 'Verified',
      RegExp(r'\bNOT_PAID\b'): 'Not Paid',
      RegExp(r'\bADMIN_DECLARED\b'): 'Admin Declared',
      RegExp(r'\bFESTIVAL\b'): 'Festival Holiday',
      RegExp(r'\bNATIONAL\b'): 'National Holiday',
      RegExp(r'\bGroup\s*#\d+\b', caseSensitive: false): 'Chit Scheme',
      RegExp(r'\s*\(Admin Comm:\s*₹[\d,.]+\s*from Winner Prize\)', caseSensitive: false): '',
      RegExp(r'\s*\(from Bid Amount\)', caseSensitive: false): '',
      RegExp(r'\s*\(Reversing Pool\)', caseSensitive: false): '',
    };

    replacements.forEach((pattern, replacement) {
      cleaned = cleaned.replaceAll(pattern, replacement);
    });

    return cleaned.replaceAll(RegExp(r'\s*·\s*·'), ' ·').replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  static String cleanTitle(String? title) {
    if (title == null || title.isEmpty) return '';
    var cleaned = title
        .replaceAll(RegExp(r'\bSUPER_ADMIN\b'), 'Super Admin')
        .replaceAll(RegExp(r'\bCOLLECTION_AGENT\b'), 'Field Agent')
        .replaceAll(RegExp(r'\bDOUBLE_CHIT\b'), 'Double Chit')
        .replaceAll(RegExp(r'\bAUCTION_CHIT\b'), 'Auction Chit')
        .replaceAll(RegExp(r'\bChit Scheme Initialized:\s*', caseSensitive: false), 'New Chit Scheme: ');
    return cleaned.trim();
  }
}
