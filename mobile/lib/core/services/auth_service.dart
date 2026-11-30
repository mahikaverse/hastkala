import 'dart:convert';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../models/user_role.dart';
import 'api_config.dart';

/// Lightweight user model replacing Supabase User.
class AppUser {
  final String id;
  final String email;
  final Map<String, dynamic> userMetadata;

  AppUser({
    required this.id,
    required this.email,
    Map<String, dynamic>? userMetadata,
  }) : userMetadata = userMetadata ?? const {};

  String? get phone => userMetadata['phone'] as String?;
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  static const String _keyUserRole = 'hastkala_user_role';
  static const String _keyUserName = 'hastkala_user_name';
  static const String _keyAccessToken = 'hastkala_access_token';
  static const String _keyRefreshToken = 'hastkala_refresh_token';
  static const String _keyUserJson = 'hastkala_user_json';

  SharedPreferences? _prefs;
  AppUser? _cachedUser;
  String? _accessToken;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _accessToken = _prefs?.getString(_keyAccessToken);
      final raw = _prefs?.getString(_keyUserJson);
      if (raw != null && raw.isNotEmpty) {
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          _cachedUser = AppUser(
            id: map['id'] as String? ?? '',
            email: map['email'] as String? ?? '',
            userMetadata: (map['user_metadata'] as Map<String, dynamic>?) ?? {},
          );
        } catch (_) {}
      }
    } catch (e) {
      developer.log('SharedPreferences init error: $e', name: 'AuthService');
    }
  }

  AppUser? get currentUser => _cachedUser;

  bool get isLoggedIn =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      _cachedUser != null;

  String? get accessToken => _accessToken;

  /// Auth header map for backend calls.
  Map<String, String> get authHeaders {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_accessToken';
    }
    return h;
  }

  String get userName {
    final metaName = _cachedUser?.userMetadata['name'] as String?;
    if (metaName != null && metaName.isNotEmpty) return metaName;
    return _prefs?.getString(_keyUserName) ?? 'Artisan';
  }

  String? get userEmail => _cachedUser?.email;

  UserRole get userRole {
    final rawRole = _cachedUser?.userMetadata['role'] as String?;
    if (rawRole != null && rawRole.isNotEmpty) {
      final role = UserRole.fromString(rawRole);
      _prefs?.setString(_keyUserRole, role.dbValue);
      return role;
    }
    final cached = _prefs?.getString(_keyUserRole);
    if (cached != null && cached.isNotEmpty) {
      return UserRole.fromString(cached);
    }
    return UserRole.seller;
  }

  Future<void> saveRole(UserRole role) async {
    await _prefs?.setString(_keyUserRole, role.dbValue);
    // Refresh cached user metadata
    if (_cachedUser != null) {
      final meta = Map<String, dynamic>.from(_cachedUser!.userMetadata);
      meta['role'] = role.dbValue;
      _cachedUser = AppUser(
        id: _cachedUser!.id,
        email: _cachedUser!.email,
        userMetadata: meta,
      );
      await _persistUser(_cachedUser!);
    }
  }

  String getHomeRouteForRole([UserRole? role]) {
    final r = role ?? userRole;
    switch (r) {
      case UserRole.seller:
        return AppRoutes.artisanDashboard;
      case UserRole.b2bSeller:
        return AppRoutes.b2bHome;
      case UserRole.buyer:
        return AppRoutes.buyerHome;
    }
  }

  Future<void> _persistUser(AppUser user) async {
    await _prefs?.setString(
      _keyUserJson,
      jsonEncode({
        'id': user.id,
        'email': user.email,
        'user_metadata': user.userMetadata,
      }),
    );
  }

  Future<void> _saveSession({
    required String accessToken,
    required String refreshToken,
    required AppUser user,
  }) async {
    _accessToken = accessToken;
    _cachedUser = user;
    await _prefs?.setString(_keyAccessToken, accessToken);
    if (refreshToken.isNotEmpty) {
      await _prefs?.setString(_keyRefreshToken, refreshToken);
    }
    await _persistUser(user);

    final roleStr = user.userMetadata['role'] as String?;
    if (roleStr != null && roleStr.isNotEmpty) {
      await _prefs?.setString(_keyUserRole, UserRole.fromString(roleStr).dbValue);
    }
    final nameStr = user.userMetadata['name'] as String?;
    if (nameStr != null && nameStr.isNotEmpty) {
      await _prefs?.setString(_keyUserName, nameStr);
    }
  }

  AppUser _userFromJson(Map<String, dynamic> json) {
    final user = (json['user'] as Map<String, dynamic>?) ?? json;
    final meta = (user['user_metadata'] as Map<String, dynamic>?) ??
        (json['user_metadata'] as Map<String, dynamic>?) ??
        <String, dynamic>{};
    return AppUser(
      id: (user['id'] ?? json['user_id'] ?? '').toString(),
      email: (user['email'] ?? json['email'] ?? '').toString(),
      userMetadata: meta,
    );
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/login');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'email': cleanEmail, 'password': password}),
            )
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final user = _userFromJson(data);
          await _saveSession(
            accessToken: data['access_token'] as String? ?? '',
            refreshToken: data['refresh_token'] as String? ?? '',
            user: user,
          );
          return AuthResult.success(user: user, role: userRole);
        }

        final data = jsonDecode(res.body);
        final detail = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Login failed. Please check your credentials.';
        String message = detail;
        if (detail.contains('Invalid email or password')) {
          message = 'Invalid email or password. Please try again.';
        } else if (detail.toLowerCase().contains('not confirmed')) {
          message = 'Email is not confirmed yet. Please verify your email.';
        }
        // Definitive client error — don't try other hosts
        if (res.statusCode == 401 || res.statusCode == 403 || res.statusCode == 400) {
          return AuthResult.failure(message);
        }
      } catch (_) {
        continue;
      }
    }
    return AuthResult.failure(
        'Connection error. Please check your internet connection.');
  }

  /// Register → creates unverified user + sends OTP. Does NOT auto-login.
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? craft,
    String? businessName,
    String? phone,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();

    String? backendError;
    Map<String, dynamic>? okData;

    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/register');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'name': cleanName,
                'email': cleanEmail,
                'password': password,
                'role': role.dbValue,
                if (craft != null && craft.isNotEmpty) 'craft': craft,
                if (businessName != null && businessName.isNotEmpty)
                  'business_name': businessName,
                if (phone != null && phone.isNotEmpty) 'phone': phone,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200 || res.statusCode == 201) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          okData = data;
          break;
        } else {
          final data = jsonDecode(res.body);
          backendError = (data is Map)
              ? (data['detail'] ?? data['message'])?.toString()
              : 'Registration failed.';
          if (res.statusCode == 400 || res.statusCode == 422) {
            return AuthResult.failure(backendError ?? 'Registration failed.');
          }
        }
      } catch (_) {
        continue;
      }
    }

    if (okData == null) {
      return AuthResult.failure(
          backendError ?? 'Registration service is currently unavailable.');
    }

    await _prefs?.setString(_keyUserRole, role.dbValue);
    await _prefs?.setString(_keyUserName, cleanName);

    // needs_verification: OTP must be entered before login
    return AuthResult.success(
      needsVerification: true,
      email: cleanEmail,
      message: (okData['message'] as String?) ??
          'A verification code was sent to your email.',
    );
  }

  /// POST /api/auth/verify-email — single-use OTP, then login.
  Future<AuthResult> verifyEmail({
    required String email,
    required String otp,
    String? password,
    UserRole? role,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/verify-email');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'email': cleanEmail, 'otp': otp.trim()}),
            )
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          if (password != null && password.isNotEmpty) {
            final loginResult =
                await login(email: cleanEmail, password: password);
            if (loginResult.isSuccess) {
              if (role != null) {
                await _prefs?.setString(_keyUserRole, role.dbValue);
              }
              return loginResult;
            }
            return loginResult;
          }
          return AuthResult.success(
            email: cleanEmail,
            message: 'Email verified. Please login.',
          );
        }

        final data = jsonDecode(res.body);
        final detail = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Verification failed.';
        if (res.statusCode == 400 || res.statusCode == 429) {
          return AuthResult.failure(detail);
        }
      } catch (_) {
        continue;
      }
    }
    return AuthResult.failure(
        'Connection error. Please check your internet connection.');
  }

  /// POST /api/auth/request-otp — resend with server-side 60s cooldown.
  Future<AuthResult> requestOtp({
    required String email,
    String purpose = 'email_verification',
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/request-otp');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'email': cleanEmail, 'purpose': purpose}),
            )
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return AuthResult.success(
            email: cleanEmail,
            message: (data['message'] as String?) ?? 'Code sent.',
          );
        }
        final data = jsonDecode(res.body);
        final detail = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Could not send code.';
        if (res.statusCode == 429 || res.statusCode == 400) {
          return AuthResult.failure(detail);
        }
      } catch (_) {
        continue;
      }
    }
    return AuthResult.failure(
        'Connection error. Please check your internet connection.');
  }

  /// POST /api/auth/forgot-password — always returns generic success.
  Future<AuthResult> forgotPassword({required String email}) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/forgot-password');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'email': cleanEmail}),
            )
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return AuthResult.success(
            email: cleanEmail,
            message: (data['message'] as String?) ??
                'If the account exists, a verification code was sent.',
          );
        }
        final data = jsonDecode(res.body);
        final detail = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Could not send code.';
        if (res.statusCode == 429 || res.statusCode == 400) {
          return AuthResult.failure(detail);
        }
      } catch (_) {
        continue;
      }
    }
    return AuthResult.failure(
        'Connection error. Please check your internet connection.');
  }

  /// POST /api/auth/reset-password — OTP + new password, then login.
  Future<AuthResult> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    for (final host in ApiConfig.candidateUrls) {
      try {
        final uri = Uri.parse('$host/api/auth/reset-password');
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'email': cleanEmail,
                'otp': otp.trim(),
                'new_password': newPassword,
              }),
            )
            .timeout(const Duration(seconds: 10));

        if (res.statusCode == 200) {
          final loginResult =
              await login(email: cleanEmail, password: newPassword);
          if (loginResult.isSuccess) return loginResult;
          return AuthResult.success(
            email: cleanEmail,
            message: 'Password updated. Please login.',
          );
        }
        final data = jsonDecode(res.body);
        final detail = (data is Map && data['detail'] != null)
            ? data['detail'].toString()
            : 'Reset failed.';
        if (res.statusCode == 400 || res.statusCode == 429) {
          return AuthResult.failure(detail);
        }
      } catch (_) {
        continue;
      }
    }
    return AuthResult.failure(
        'Connection error. Please check your internet connection.');
  }

  Future<void> signOut() async {
    try {
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        for (final host in ApiConfig.candidateUrls) {
          try {
            await http
                .post(
                  Uri.parse('$host/api/auth/logout'),
                  headers: authHeaders,
                )
                .timeout(const Duration(seconds: 5));
            break;
          } catch (_) {
            continue;
          }
        }
      }
    } catch (e) {
      developer.log('SignOut error: $e', name: 'AuthService');
    }
    _accessToken = null;
    _cachedUser = null;
    await _prefs?.remove(_keyUserRole);
    await _prefs?.remove(_keyUserName);
    await _prefs?.remove(_keyAccessToken);
    await _prefs?.remove(_keyRefreshToken);
    await _prefs?.remove(_keyUserJson);
  }
}

class AuthResult {
  final bool isSuccess;
  final AppUser? user;
  final UserRole? role;
  final String? errorMessage;
  final bool needsVerification;
  final String? email;
  final String? message;

  AuthResult._({
    required this.isSuccess,
    this.user,
    this.role,
    this.errorMessage,
    this.needsVerification = false,
    this.email,
    this.message,
  });

  factory AuthResult.success({
    AppUser? user,
    UserRole? role,
    bool needsVerification = false,
    String? email,
    String? message,
  }) {
    return AuthResult._(
      isSuccess: true,
      user: user,
      role: role,
      needsVerification: needsVerification,
      email: email,
      message: message,
    );
  }

  factory AuthResult.failure(String message) {
    return AuthResult._(isSuccess: false, errorMessage: message);
  }
}
