import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class SecureStorageService {
  SecureStorageService._();

  static const String _cachePrefix = 'offline_cache_';
  static const String _appLockKey = 'chitfund_app_lock_enabled';
  static const String _msgLangKey = 'chitfund_msg_lang';
  static const String _lastActivityKey = 'chitfund_last_activity_ms';

  static const FlutterSecureStorage _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<void> saveToken(String token) async {
    await _secure.write(key: AppConfig.tokenStorageKey, value: token);
  }

  static Future<String?> getToken() async {
    return _secure.read(key: AppConfig.tokenStorageKey);
  }

  static Future<void> deleteToken() async {
    await _secure.delete(key: AppConfig.tokenStorageKey);
  }

  /// Light mode is always default on first launch regardless of device theme.
  static Future<String> getThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(AppConfig.themeStorageKey);
    if (saved == 'dark' || saved == 'light') return saved!;
    return 'light';
  }

  static Future<void> saveThemeMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.themeStorageKey, mode);
  }

  static Future<String> getActiveBusiness() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConfig.activeBusinessKey) ?? 'chitfund';
  }

  static Future<void> saveActiveBusiness(String business) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.activeBusinessKey, business);
  }

  static Future<Map<String, dynamic>?> getCompanyConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AppConfig.companyConfigKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCompanyConfig(Map<String, dynamic> config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConfig.companyConfigKey, jsonEncode(config));
  }

  static Future<bool> getAppLockEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_appLockKey) ?? false;
  }

  static Future<void> saveAppLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_appLockKey, enabled);
  }

  static Future<String> getMessageLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final lang = prefs.getString(_msgLangKey);
    return (lang == 'te' || lang == 'en') ? lang! : 'en';
  }

  static Future<void> saveMessageLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_msgLangKey, lang == 'te' ? 'te' : 'en');
  }

  static Future<void> touchLastActivity() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastActivityKey, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<int?> getLastActivityMs() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_lastActivityKey);
  }

  static Future<void> saveJsonCache(String cacheKey, dynamic data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final envelope = {
        'savedAt': DateTime.now().toIso8601String(),
        'data': data,
      };
      await prefs.setString('$_cachePrefix$cacheKey', jsonEncode(envelope));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> readJsonCache(String cacheKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_cachePrefix$cacheKey');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  static Future<void> clearSessionCaches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_cachePrefix)).toList();
      for (final k in keys) {
        await prefs.remove(k);
      }
      await prefs.remove(_lastActivityKey);
    } catch (_) {}
  }
}
