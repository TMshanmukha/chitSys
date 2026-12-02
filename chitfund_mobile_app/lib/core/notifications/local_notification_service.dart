import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../utils/notification_formatter.dart';

class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<Map<String, dynamic>> _tapController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onNotificationTap => _tapController.stream;

  bool _initialized = false;

  static const String chitChannelId = 'chitfund_alerts';
  static const String finlendChannelId = 'finlend_alerts';

  Future<void> init() async {
    if (kIsWeb || _initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (response) {
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            final parsed = jsonDecode(response.payload!);
            if (parsed is Map<String, dynamic>) {
              _tapController.add(parsed);
            }
          } catch (_) {}
        }
      },
    );

    final androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      await androidPlugin.requestNotificationsPermission();
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          chitChannelId,
          'ChitFund Pro Alerts',
          description: 'Auctions, daily route collections, day closings & member dues',
          importance: Importance.high,
          playSound: true,
        ),
      );
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          finlendChannelId,
          'FinLend Pro Alerts',
          description: 'Loan disbursements, repayments & shift handover updates',
          importance: Importance.high,
          playSound: true,
        ),
      );
    }

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse?.payload != null) {
      try {
        final parsed = jsonDecode(launchDetails.notificationResponse!.payload!);
        if (parsed is Map<String, dynamic>) {
          _tapController.add(parsed);
        }
      } catch (_) {}
    }

    _initialized = true;
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String business = 'chitfund',
    String? link,
    String? type,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) await init();

    final channelId = business == 'interest' ? finlendChannelId : chitChannelId;
    final channelName = business == 'interest' ? 'FinLend Pro Alerts' : 'ChitFund Pro Alerts';

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
    );

    await _plugin.show(
      id,
      NotificationFormatter.cleanTitle(title),
      NotificationFormatter.cleanText(body),
      details,
      payload: jsonEncode({
        'id': id,
        'business': business,
        'link': link,
        'type': type,
      }),
    );
  }
}
