import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'core/constants/message_templates.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/dio_client.dart';
import 'core/notifications/local_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep edge-to-edge portrait orientation clean for mobile operational workflows
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await ConnectivityService.instance.init();
  await MessageTemplates.loadConfig();

  // Request Android 13+ notification permission & create ChitFund / FinLend alert channels
  await LocalNotificationService.instance.init();

  // Initial server clock alignment (non-blocking if offline)
  DioClient.syncServerTime();

  runApp(
    const ProviderScope(
      child: ChitFundApp(),
    ),
  );
}
