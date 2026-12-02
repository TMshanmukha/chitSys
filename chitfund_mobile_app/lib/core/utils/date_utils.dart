import 'package:intl/intl.dart';

/// Server-synchronized IST (Asia/Kolkata = UTC+05:30) Date & Currency Engine.
/// Replicates frontend/src/utils/dateUtils.js and interestUtils.js.
class AppDateUtils {
  AppDateUtils._();

  static int _serverTimeOffsetMs = 0;
  static bool _hasSyncedServerTime = false;
  static final List<void Function()> _listeners = [];

  static const Duration _istOffset = Duration(hours: 5, minutes: 30);

  static void setServerTime(dynamic serverTime) {
    if (serverTime == null) return;
    DateTime? parsed;
    if (serverTime is DateTime) {
      parsed = serverTime.toUtc();
    } else if (serverTime is num) {
      parsed = DateTime.fromMillisecondsSinceEpoch(serverTime.toInt(), isUtc: true);
    } else {
      final s = serverTime.toString().trim();
      parsed = DateTime.tryParse(s)?.toUtc();
      if (parsed == null) {
        // Handle HTTP Date header format (RFC 1123)
        try {
          parsed = DateFormat('EEE, dd MMM yyyy HH:mm:ss', 'en_US').parseUtc(
            s.replaceAll(' GMT', ''),
          );
        } catch (_) {}
      }
    }
    if (parsed != null) {
      _serverTimeOffsetMs = parsed.millisecondsSinceEpoch - DateTime.now().toUtc().millisecondsSinceEpoch;
      _hasSyncedServerTime = true;
      for (final fn in List.of(_listeners)) {
        try {
          fn();
        } catch (_) {}
      }
    }
  }

  static VoidCallback onServerTimeSync(void Function() listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  static bool get isServerTimeSynced => _hasSyncedServerTime;
  static int get serverTimeOffsetMs => _serverTimeOffsetMs;

  static DateTime getServerDateUtc() {
    return DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().toUtc().millisecondsSinceEpoch + _serverTimeOffsetMs,
      isUtc: true,
    );
  }

  static DateTime getServerDateIST() {
    return getServerDateUtc().add(_istOffset);
  }

  /// YYYY-MM-DD in IST
  static String getServerYMD() => ymd(getServerDateIST());

  static String ymd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static DateTime? _parseToIST(dynamic input) {
    if (input == null) return null;
    if (input is DateTime) {
      return input.isUtc ? input.add(_istOffset) : input;
    }
    final raw = input.toString().trim();
    if (raw.isEmpty || raw == 'null' || raw == 'undefined') return null;

    // Date-only YYYY-MM-DD should stay exact calendar date
    final dateOnlyMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw);
    if (dateOnlyMatch != null) {
      return DateTime(
        int.parse(dateOnlyMatch.group(1)!),
        int.parse(dateOnlyMatch.group(2)!),
        int.parse(dateOnlyMatch.group(3)!),
      );
    }

    // MySQL DATETIME without timezone ("YYYY-MM-DD HH:MM:SS") -> treat as UTC/IST safely
    final mysqlMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2}))?').firstMatch(raw);
    if (raw.endsWith('Z') || raw.contains('+') || raw.contains('GMT')) {
      final dt = DateTime.tryParse(raw);
      if (dt != null) return dt.toUtc().add(_istOffset);
    }
    if (mysqlMatch != null) {
      final dt = DateTime.utc(
        int.parse(mysqlMatch.group(1)!),
        int.parse(mysqlMatch.group(2)!),
        int.parse(mysqlMatch.group(3)!),
        int.parse(mysqlMatch.group(4)!),
        int.parse(mysqlMatch.group(5)!),
        int.parse(mysqlMatch.group(6) ?? '0'),
      );
      return dt.add(_istOffset);
    }

    final parsed = DateTime.tryParse(raw);
    return parsed?.toUtc().add(_istOffset);
  }

  /// DD-MM-YYYY (matching dateUtils.js formatDate)
  static String formatDate(dynamic dateInput) {
    final d = _parseToIST(dateInput);
    if (d == null) return '-';
    return '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
  }

  /// Short FinLend date ("d MMM yyyy", matching interestUtils.js formatDate)
  static String formatShortDate(dynamic dateInput) {
    final d = _parseToIST(dateInput);
    if (d == null) return '';
    return DateFormat('d MMM yyyy', 'en_IN').format(d);
  }

  /// Short day/month ("d MMM")
  static String formatDayMonth(dynamic dateInput) {
    final d = _parseToIST(dateInput);
    if (d == null) return '';
    return DateFormat('d MMM', 'en_IN').format(d);
  }

  /// DD-MM-YYYY, HH:mm(:ss) AM/PM (matching dateUtils.js formatDateTime)
  static String formatDateTime(dynamic dateInput, {bool includeSeconds = false}) {
    final d = _parseToIST(dateInput);
    if (d == null) return '-';
    final datePart = '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';
    final timePart = DateFormat(includeSeconds ? 'hh:mm:ss a' : 'hh:mm a', 'en_US').format(d);
    return '$datePart, $timePart';
  }

  /// HH:mm AM/PM (supports DateTime, ISO, and "HH:mm:ss" strings)
  static String formatTime(dynamic timeInput) {
    if (timeInput == null) return '-';
    if (timeInput is DateTime) {
      final d = timeInput.isUtc ? timeInput.add(_istOffset) : timeInput;
      return DateFormat('hh:mm a', 'en_US').format(d);
    }
    final raw = timeInput.toString().trim();
    if (raw.isEmpty) return '-';
    final hhmmMatch = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(raw);
    if (hhmmMatch != null) {
      final h = int.parse(hhmmMatch.group(1)!);
      final m = int.parse(hhmmMatch.group(2)!);
      final dt = DateTime(2026, 1, 1, h, m);
      return DateFormat('hh:mm a', 'en_US').format(dt);
    }
    final d = _parseToIST(raw);
    if (d == null) return '-';
    return DateFormat('hh:mm a', 'en_US').format(d);
  }

  /// Indian Rupee formatting with tabular numerals ('₹1,25,000')
  static String formatCurrency(dynamic amount, {int decimalDigits = 0}) {
    final num val = (amount is num) ? amount : (double.tryParse(amount?.toString() ?? '0') ?? 0);
    final fmt = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: decimalDigits,
    );
    return fmt.format(val);
  }

  /// Indian comma number formatting without ₹ symbol
  static String formatIndianNumber(dynamic amount) {
    final num val = (amount is num) ? amount : (double.tryParse(amount?.toString() ?? '0') ?? 0);
    return NumberFormat('#,##,##0', 'en_IN').format(val);
  }

  /// Decimal-safe 2-place money rounding matching backend `roundMoney()` (paise exact).
  static double roundMoney(dynamic val) {
    final double d = (val is num) ? val.toDouble() : (double.tryParse(val?.toString() ?? '0') ?? 0.0);
    if (!d.isFinite) return 0.0;
    return ((d + (d >= 0 ? 1e-9 : -1e-9)) * 100).round() / 100.0;
  }

  /// Month addition clamped cleanly to target month's last valid day (handles leap years/month-ends).
  static DateTime addMonthsClamped(DateTime date, int monthsToAdd) {
    final totalMonths = (date.year * 12) + (date.month - 1) + monthsToAdd;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = date.day > lastDayOfTargetMonth ? lastDayOfTargetMonth : date.day;
    return DateTime(targetYear, targetMonth, clampedDay, date.hour, date.minute, date.second);
  }

  static String relativeTime(dynamic dateInput) {
    final d = _parseToIST(dateInput);
    if (d == null) return '';
    final now = getServerDateIST();
    final diff = now.difference(d);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return formatDate(d);
  }
}

typedef VoidCallback = void Function();
