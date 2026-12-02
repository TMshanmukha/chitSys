import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/socket_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/utils/friendly_error.dart';
import '../domain/user_model.dart';

class WelcomeCelebrationPayload {
  final String name;
  final String role;
  final String business;

  const WelcomeCelebrationPayload({
    required this.name,
    required this.role,
    required this.business,
  });
}

class AuthState {
  final UserModel? user;
  final bool loading;
  final String? authError;
  final String activeBusiness; // 'chitfund' | 'interest'
  final WelcomeCelebrationPayload? welcomeCelebration;

  const AuthState({
    this.user,
    this.loading = true,
    this.authError,
    this.activeBusiness = 'chitfund',
    this.welcomeCelebration,
  });

  bool get isAuthenticated => user != null;
  bool get isAdmin => user?.isAdmin ?? false;
  bool get isAgent => user?.isAgent ?? false;

  AuthState copyWith({
    UserModel? user,
    bool clearUser = false,
    bool? loading,
    String? authError,
    bool clearAuthError = false,
    String? activeBusiness,
    WelcomeCelebrationPayload? welcomeCelebration,
    bool clearWelcome = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      loading: loading ?? this.loading,
      authError: clearAuthError ? null : (authError ?? this.authError),
      activeBusiness: activeBusiness ?? this.activeBusiness,
      welcomeCelebration: clearWelcome ? null : (welcomeCelebration ?? this.welcomeCelebration),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  StreamSubscription<void>? _unauthSub;

  AuthNotifier() : super(const AuthState()) {
    _unauthSub = DioClient.onUnauthorized.listen((_) {
      SocketService.instance.disconnect();
      unawaited(SecureStorageService.clearSessionCaches());
      state = state.copyWith(
        clearUser: true,
        authError: 'Your session has expired. Please sign in again.',
      );
    });
    checkAuth();
  }

  static const Duration inactivityTimeout = Duration(minutes: 30);

  Future<void> checkAuth() async {
    state = state.copyWith(loading: true);
    final savedBusiness = await SecureStorageService.getActiveBusiness();
    final token = await SecureStorageService.getToken();
    if (token == null || token.isEmpty) {
      state = state.copyWith(clearUser: true, loading: false, activeBusiness: savedBusiness);
      return;
    }

    final lastActivityMs = await SecureStorageService.getLastActivityMs();
    if (lastActivityMs != null) {
      final idle = DateTime.now().millisecondsSinceEpoch - lastActivityMs;
      if (idle > inactivityTimeout.inMilliseconds) {
        await SecureStorageService.deleteToken();
        await SecureStorageService.clearSessionCaches();
        state = state.copyWith(
          clearUser: true,
          loading: false,
          activeBusiness: savedBusiness,
          authError: 'Session timed out after 30 minutes of inactivity. Please sign in again.',
        );
        return;
      }
    }

    try {
      final res = await DioClient.instance.get<dynamic>('/auth/me');
      final data = res.data;
      if (data is Map && data['success'] == true && data['user'] is Map) {
        final user = UserModel.fromJson(Map<String, dynamic>.from(data['user']));
        await SecureStorageService.touchLastActivity();
        state = state.copyWith(
          user: user,
          loading: false,
          clearAuthError: true,
          activeBusiness: savedBusiness,
        );
        await SocketService.instance.connectIfAuthenticated();
        return;
      }
      await SecureStorageService.deleteToken();
      await SecureStorageService.clearSessionCaches();
      state = state.copyWith(clearUser: true, loading: false, activeBusiness: savedBusiness);
    } catch (e) {
      await SecureStorageService.deleteToken();
      await SecureStorageService.clearSessionCaches();
      state = state.copyWith(clearUser: true, loading: false, activeBusiness: savedBusiness);
    }
  }

  /// Verifies inactivity timeout on foreground resume and logs out cleanly if expired.
  Future<bool> checkInactivityOnResume() async {
    if (!state.isAuthenticated) return true;
    final lastActivityMs = await SecureStorageService.getLastActivityMs();
    if (lastActivityMs != null) {
      final idle = DateTime.now().millisecondsSinceEpoch - lastActivityMs;
      if (idle > inactivityTimeout.inMilliseconds) {
        await logout(reason: 'You were signed out due to 30 minutes of inactivity.');
        return false;
      }
    }
    await SecureStorageService.touchLastActivity();
    await SocketService.instance.connectIfAuthenticated();
    return true;
  }

  Future<void> setBusiness(String business) async {
    final norm = business == 'interest' ? 'interest' : 'chitfund';
    await SecureStorageService.saveActiveBusiness(norm);
    state = state.copyWith(activeBusiness: norm);
  }

  Future<UserModel> login({
    required String role,
    required String username,
    required String password,
    required String business,
  }) async {
    state = state.copyWith(clearAuthError: true);
    try {
      final payloadUsername = role == 'ADMIN'
          ? (username.trim().isEmpty ? 'admin' : username.trim())
          : username.trim();

      final res = await DioClient.instance.post<dynamic>(
        '/auth/login',
        data: {
          'role': role,
          'username': payloadUsername,
          'password': password,
          'business': business,
        },
      );

      final data = res.data;
      if (data is Map && data['success'] == true && data['user'] is Map) {
        final token = data['token']?.toString();
        if (token != null && token.isNotEmpty) {
          await SecureStorageService.saveToken(token);
        }
        await SecureStorageService.saveActiveBusiness(business);

        final user = UserModel.fromJson(Map<String, dynamic>.from(data['user']));
        state = state.copyWith(
          user: user,
          loading: false,
          clearAuthError: true,
          activeBusiness: business,
          welcomeCelebration: WelcomeCelebrationPayload(
            name: user.fullName,
            role: user.role,
            business: business,
          ),
        );
        await SocketService.instance.connectIfAuthenticated();
        return user;
      }

      throw Exception(
        (data is Map ? data['message']?.toString() : null) ?? 'Authentication failed.',
      );
    } catch (err) {
      final msg = FriendlyError.getMessage(
        err,
        'Invalid username or password. Please verify your credentials and try again.',
      );
      state = state.copyWith(authError: msg);
      throw Exception(msg);
    }
  }

  void dismissWelcomeCelebration() {
    state = state.copyWith(clearWelcome: true);
  }

  void markPasswordChanged() {
    final u = state.user;
    if (u?.interestProfile != null) {
      state = state.copyWith(
        user: UserModel(
          id: u!.id,
          fullName: u.fullName,
          username: u.username,
          role: u.role,
          assignedBusiness: u.assignedBusiness,
          phone: u.phone,
          createdAt: u.createdAt,
          interestProfile: InterestProfile(
            role: u.interestProfile!.role,
            permissions: u.interestProfile!.permissions,
            isActive: u.interestProfile!.isActive,
            mustChangePassword: false,
            dailyTarget: u.interestProfile!.dailyTarget,
          ),
        ),
      );
    }
  }

  Future<void> logout({String? reason}) async {
    try {
      await DioClient.instance.post<dynamic>('/auth/logout');
    } catch (_) {}
    await SecureStorageService.deleteToken();
    await SecureStorageService.clearSessionCaches();
    SocketService.instance.disconnect();
    state = state.copyWith(
      clearUser: true,
      clearAuthError: reason == null,
      authError: reason,
      clearWelcome: true,
    );
  }

  @override
  void dispose() {
    _unauthSub?.cancel();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(),
);
