import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../network/dio_client.dart';
import '../network/socket_service.dart';
import '../utils/notification_formatter.dart';
import '../../features/auth/presentation/auth_provider.dart';
import 'local_notification_service.dart';

class AppNotification {
  final int id;
  final String title;
  final String message;
  final String type;
  final String? link;
  final String business;
  final bool isRead;
  final String createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.link,
    required this.business,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] is int) ? json['id'] : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: NotificationFormatter.cleanTitle(json['title']?.toString()),
      message: NotificationFormatter.cleanText(json['message']?.toString()),
      type: (json['type']?.toString() ?? 'SYSTEM').toUpperCase(),
      link: json['link']?.toString(),
      business: (json['business']?.toString() ?? 'chitfund').toLowerCase(),
      isRead: json['is_read'] == true || json['is_read'] == 1,
      createdAt: json['created_at']?.toString() ?? '',
    );
  }

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      link: link,
      business: business,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

class NotificationState {
  final List<AppNotification> notifications;
  final int unreadCount;
  final bool loading;
  final String activeBusiness;

  const NotificationState({
    this.notifications = const [],
    this.unreadCount = 0,
    this.loading = false,
    this.activeBusiness = 'chitfund',
  });

  NotificationState copyWith({
    List<AppNotification>? notifications,
    int? unreadCount,
    bool? loading,
    String? activeBusiness,
  }) {
    return NotificationState(
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
      loading: loading ?? this.loading,
      activeBusiness: activeBusiness ?? this.activeBusiness,
    );
  }
}

class NotificationNotifier extends StateNotifier<NotificationState> {
  final Ref _ref;
  Timer? _pollTimer;
  StreamSubscription<bool>? _socketConnSub;
  StreamSubscription<Map<String, dynamic>>? _socketNotifSub;
  int _prevUnread = 0;

  NotificationNotifier(this._ref) : super(const NotificationState()) {
    _init();
  }

  void _init() {
    _socketConnSub = SocketService.instance.connectionStream.listen((connected) {
      _schedulePolling(connected);
    });
    _socketNotifSub = SocketService.instance.notificationStream.listen((raw) {
      final notif = AppNotification.fromJson(raw);
      if (notif.business != 'all' && notif.business != state.activeBusiness) {
        return;
      }
      _triggerAlertSoundAndTray(notif);
      final exists = state.notifications.any((n) => n.id == notif.id);
      if (!exists) {
        state = state.copyWith(
          notifications: [notif, ...state.notifications],
          unreadCount: state.unreadCount + (notif.isRead ? 0 : 1),
        );
      }
      fetchNotifications(isPolling: true);
    });
  }

  void setActiveBusiness(String business) {
    final normalized = business == 'interest' ? 'interest' : 'chitfund';
    if (state.activeBusiness != normalized) {
      state = state.copyWith(activeBusiness: normalized);
      fetchNotifications(isPolling: false);
    }
  }

  void startPollingIfAuthenticated(bool authenticated) {
    _pollTimer?.cancel();
    if (!authenticated) {
      state = const NotificationState();
      _prevUnread = 0;
      return;
    }
    fetchNotifications(isPolling: false);
    _schedulePolling(SocketService.instance.isConnected);
  }

  void _schedulePolling(bool isSocketConnected) {
    _pollTimer?.cancel();
    final auth = _ref.read(authProvider);
    if (!auth.isAuthenticated) return;

    final interval = isSocketConnected
        ? AppConfig.pollConnectedInterval
        : AppConfig.pollDisconnectedInterval;

    _pollTimer = Timer.periodic(interval, (_) {
      fetchNotifications(isPolling: true);
    });
  }

  Future<void> _triggerAlertSoundAndTray(AppNotification n) async {
    try {
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
    await LocalNotificationService.instance.showNotification(
      id: n.id == 0 ? DateTime.now().millisecondsSinceEpoch.remainder(100000) : n.id,
      title: n.title,
      body: n.message,
      business: n.business,
      link: n.link,
      type: n.type,
    );
  }

  Future<void> fetchNotifications({bool isPolling = false}) async {
    final auth = _ref.read(authProvider);
    if (!auth.isAuthenticated) return;

    if (!isPolling) {
      state = state.copyWith(loading: true);
    }
    try {
      final res = await DioClient.instance.get<dynamic>(
        '/notifications',
        queryParameters: {'business': state.activeBusiness},
      );
      final data = res.data;
      if (data is Map && data['success'] == true) {
        final rawList = (data['notifications'] as List?) ?? [];
        final parsed = rawList
            .whereType<Map>()
            .map((m) => AppNotification.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        final unread = (data['unreadCount'] is int)
            ? data['unreadCount'] as int
            : int.tryParse(data['unreadCount']?.toString() ?? '') ??
                parsed.where((n) => !n.isRead).length;

        if (isPolling && unread > _prevUnread && _prevUnread > 0) {
          final latest = parsed.where((n) => !n.isRead).firstOrNull;
          if (latest != null) {
            await _triggerAlertSoundAndTray(latest);
          }
        }
        _prevUnread = unread;
        state = state.copyWith(
          notifications: parsed,
          unreadCount: unread,
          loading: false,
        );
      } else {
        state = state.copyWith(loading: false);
      }
    } catch (_) {
      state = state.copyWith(loading: false);
    }
  }

  Future<void> markAsRead(int id) async {
    final target = state.notifications.where((n) => n.id == id).firstOrNull;
    final wasUnread = target != null && !target.isRead;
    state = state.copyWith(
      notifications: state.notifications.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList(),
      unreadCount: wasUnread ? (state.unreadCount - 1).clamp(0, 9999) : state.unreadCount,
    );
    try {
      await DioClient.instance.patch<dynamic>('/notifications/$id/read');
    } catch (_) {
      fetchNotifications(isPolling: true);
    }
  }

  Future<void> toggleRead(int id, bool shouldBeRead) async {
    final target = state.notifications.where((n) => n.id == id).firstOrNull;
    if (target == null) return;
    final delta = shouldBeRead ? (target.isRead ? 0 : -1) : (target.isRead ? 1 : 0);
    state = state.copyWith(
      notifications: state.notifications.map((n) => n.id == id ? n.copyWith(isRead: shouldBeRead) : n).toList(),
      unreadCount: (state.unreadCount + delta).clamp(0, 9999),
    );
    try {
      await DioClient.instance.patch<dynamic>(
        '/notifications/$id/read',
        data: {'is_read': shouldBeRead},
      );
    } catch (_) {
      fetchNotifications(isPolling: true);
    }
  }

  Future<void> markAllAsRead() async {
    state = state.copyWith(
      notifications: state.notifications.map((n) => n.copyWith(isRead: true)).toList(),
      unreadCount: 0,
    );
    _prevUnread = 0;
    try {
      await DioClient.instance.patch<dynamic>(
        '/notifications/mark-all-read',
        data: {'business': state.activeBusiness},
      );
    } catch (_) {
      fetchNotifications(isPolling: true);
    }
  }

  Future<void> deleteNotification(int id) async {
    final target = state.notifications.where((n) => n.id == id).firstOrNull;
    final wasUnread = target != null && !target.isRead;
    state = state.copyWith(
      notifications: state.notifications.where((n) => n.id != id).toList(),
      unreadCount: wasUnread ? (state.unreadCount - 1).clamp(0, 9999) : state.unreadCount,
    );
    try {
      await DioClient.instance.delete<dynamic>('/notifications/$id');
    } catch (_) {
      fetchNotifications(isPolling: true);
    }
  }

  Future<void> clearAll() async {
    state = state.copyWith(notifications: const [], unreadCount: 0);
    _prevUnread = 0;
    try {
      await DioClient.instance.delete<dynamic>(
        '/notifications/clear-all',
        queryParameters: {'business': state.activeBusiness},
      );
    } catch (_) {
      fetchNotifications(isPolling: true);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _socketConnSub?.cancel();
    _socketNotifSub?.cancel();
    super.dispose();
  }
}

final notificationProvider = StateNotifierProvider<NotificationNotifier, NotificationState>(
  (ref) => NotificationNotifier(ref),
);
