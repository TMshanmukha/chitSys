import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';
import '../utils/date_utils.dart';
import 'connectivity_service.dart';

/// Dio client with exact parity to frontend/src/api/client.js plus:
/// - Offline guard blocking financial writes when disconnected
/// - Optional X-Idempotency-Key propagation on financial endpoints
/// - Activity timestamp refresh for 30-min inactivity timeout
/// - 401 unauthorized event broadcast
/// - Bounded retry (max 2 attempts) only for safe GETs or explicitly idempotent requests
class DioClient {
  DioClient._();

  static final StreamController<void> _unauthorizedController = StreamController<void>.broadcast();
  static Stream<void> get onUnauthorized => _unauthorizedController.stream;

  static final Dio instance = _createDio();

  static bool _isWriteMethod(String method) {
    final m = method.toUpperCase();
    return m == 'POST' || m == 'PUT' || m == 'PATCH' || m == 'DELETE';
  }

  static bool _isMoneyEndpoint(String path) {
    return path.contains('/collections') ||
        path.contains('/loans') ||
        path.contains('/payout') ||
        path.contains('/day-submit') ||
        path.contains('/advances') ||
        path.contains('/withdraw');
  }

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!ConnectivityService.instance.isOnline && _isWriteMethod(options.method)) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
                message: 'You are offline. Connect to the internet to save or record entries.',
              ),
            );
          }

          final token = await SecureStorageService.getToken();
          if (token != null && token.isNotEmpty && !options.headers.containsKey('Authorization')) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          if (!kIsWeb &&
              _isWriteMethod(options.method) &&
              _isMoneyEndpoint(options.path) &&
              !options.headers.containsKey('X-Idempotency-Key')) {
            options.headers['X-Idempotency-Key'] = ConnectivityService.generateIdempotencyKey();
          }

          unawaited(SecureStorageService.touchLastActivity());
          handler.next(options);
        },
        onResponse: (response, handler) {
          final serverTimeHeader = response.headers.value('x-server-time') ?? response.headers.value('date');
          if (serverTimeHeader != null) {
            AppDateUtils.setServerTime(serverTimeHeader);
          }

          if (response.data is String) {
            final trimmed = (response.data as String).trim();
            if (trimmed.startsWith('<!doctype') ||
                trimmed.startsWith('<html') ||
                trimmed.startsWith('<!DOCTYPE')) {
              return handler.reject(
                DioException(
                  requestOptions: response.requestOptions,
                  response: response,
                  type: DioExceptionType.badResponse,
                  message: 'API returned HTML instead of JSON. Please verify backend connectivity.',
                ),
              );
            }
          }
          handler.next(response);
        },
        onError: (err, handler) async {
          final reqOptions = err.requestOptions;
          final urlPath = reqOptions.path;
          final status = err.response?.statusCode;

          if (status == 401 &&
              !urlPath.contains('/auth/login') &&
              !urlPath.contains('/auth/me') &&
              !urlPath.contains('/auth/logout')) {
            await SecureStorageService.deleteToken();
            _unauthorizedController.add(null);
            return handler.next(err);
          }

          final skipRetry = reqOptions.extra['_skipRetry'] == true;
          final isWrite = _isWriteMethod(reqOptions.method);
          final hasIdempotencyKey = reqOptions.headers.containsKey('X-Idempotency-Key');
          // Never auto-retry un-keyed money POSTs on network timeout (prevents duplicate charges)
          final canRetryMethod = !isWrite || hasIdempotencyKey;
          final retryCount = (reqOptions.extra['_retryCount'] as int?) ?? 0;

          final isNetworkError = err.response == null ||
              err.type == DioExceptionType.connectionError ||
              err.type == DioExceptionType.connectionTimeout ||
              err.type == DioExceptionType.receiveTimeout;

          bool hasServerErrorMessage = false;
          if (err.response?.data is Map && (err.response!.data as Map)['message'] != null) {
            hasServerErrorMessage = true;
          }

          final isTransientStatus =
              status == 502 || status == 503 || status == 504 || (status == 500 && !hasServerErrorMessage);

          if (!skipRetry &&
              canRetryMethod &&
              ConnectivityService.instance.isOnline &&
              retryCount < 2 &&
              (isNetworkError || isTransientStatus)) {
            final nextRetry = retryCount + 1;
            reqOptions.extra['_retryCount'] = nextRetry;
            await Future<void>.delayed(Duration(milliseconds: nextRetry * 200));
            try {
              final retried = await dio.fetch<dynamic>(reqOptions);
              return handler.resolve(retried);
            } on DioException catch (retryErr) {
              return handler.next(retryErr);
            }
          }

          handler.next(err);
        },
      ),
    );

    return dio;
  }

  static Future<void> syncServerTime() async {
    if (!ConnectivityService.instance.isOnline) return;
    try {
      final res = await instance.get<dynamic>(
        '/time',
        options: Options(extra: const {'_skipRetry': true}),
      );
      if (res.data is Map) {
        final data = res.data as Map;
        AppDateUtils.setServerTime(data['serverTime'] ?? data['timestamp']);
      }
    } catch (_) {}
  }
}
