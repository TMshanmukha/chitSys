class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = 'https://chitfund-backend-vb2t.onrender.com/api';
  static const String socketUrl = 'https://chitfund-backend-vb2t.onrender.com';

  static const Duration connectTimeout = Duration(seconds: 25);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Exact storage keys matching web frontend
  static const String tokenStorageKey = 'chit_token';
  static const String themeStorageKey = 'chitfund_theme';
  static const String activeBusinessKey = 'active_business';
  static const String companyConfigKey = 'chitfund_company_config';
  static const String welcomeCelebrationKey = 'chitfund_celebrate_welcome';

  // Exact polling intervals from NotificationContext.jsx
  static const Duration pollConnectedInterval = Duration(seconds: 20);
  static const Duration pollDisconnectedInterval = Duration(seconds: 6);
  static const Duration timeSyncInterval = Duration(minutes: 5);

  static const String helpDeskPhone = '+919876543210';
}
