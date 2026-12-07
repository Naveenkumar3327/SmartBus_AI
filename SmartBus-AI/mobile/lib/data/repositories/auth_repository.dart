import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../datasources/local_storage_service.dart';
import '../models/user_model.dart';

class AuthRepository {
  final ApiClient _api = ApiClient.instance;
  final LocalStorageService _storage = LocalStorageService.instance;

  Future<({UserModel user, Map<String, dynamic> profile, String token})> login({
    required String identifier,
    required String password,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      final user = DemoMockDatasource.userForRole(identifier);
      const token = 'demo-offline-token';
      await _storage.saveAuthToken(token);
      await _storage.saveUserSession(user, {});
      return (user: user, profile: <String, dynamic>{}, token: token);
    }

    await _api.ensureCsrfToken();
    final resp = await _api.postJson('/api/auth/login', body: {
      'identifier': identifier.trim(),
      'password': password,
      'remember': true,
    });
    final user = UserModel.fromJson((resp['user'] as Map).cast<String, dynamic>());
    final profile = (resp['profile'] as Map?)?.cast<String, dynamic>() ?? {};
    final token = resp['token']?.toString() ?? '';
    final csrf = resp['csrf_token']?.toString();
    _api.setSessionTokens(authToken: token, csrfToken: csrf);
    await _storage.saveAuthToken(token);
    await _storage.saveUserSession(user, profile);
    await _storage.setSavedEmail(user.email);
    return (user: user, profile: profile, token: token);
  }

  Future<({UserModel user, Map<String, dynamic> profile, String token})> register({
    required String fullName,
    required String username,
    required String email,
    required String phone,
    required String role,
    required String password,
    String? studentCode,
    String? classGrade,
  }) async {
    await _api.ensureCsrfToken();
    final resp = await _api.postJson('/api/auth/register', body: {
      'full_name': fullName.trim(),
      'username': username.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'role': role,
      'password': password,
      'confirm_password': password,
      if (studentCode != null && studentCode.isNotEmpty) 'student_code': studentCode.trim(),
      if (classGrade != null && classGrade.isNotEmpty) 'class_grade': classGrade.trim(),
    });
    final user = UserModel.fromJson((resp['user'] as Map).cast<String, dynamic>());
    final profile = (resp['profile'] as Map?)?.cast<String, dynamic>() ?? {};
    final token = resp['token']?.toString() ?? '';
    _api.setSessionTokens(authToken: token, csrfToken: resp['csrf_token']?.toString());
    await _storage.saveAuthToken(token);
    await _storage.saveUserSession(user, profile);
    return (user: user, profile: profile, token: token);
  }

  Future<({UserModel user, Map<String, dynamic> profile})> fetchMe() async {
    final resp = await _api.getJson('/api/auth/me');
    final user = UserModel.fromJson((resp['user'] as Map).cast<String, dynamic>());
    final profile = (resp['profile'] as Map?)?.cast<String, dynamic>() ?? {};
    await _storage.saveUserSession(user, profile);
    return (user: user, profile: profile);
  }

  Future<Map<String, dynamic>> forgotPassword(String email) {
    return _api.postJson('/api/auth/forgot-password', body: {'email': email.trim()});
  }

  Future<Map<String, dynamic>> resetPassword({required String token, required String password}) {
    return _api.postJson('/api/auth/reset-password', body: {
      'token': token.trim(),
      'password': password,
      'confirm_password': password,
    });
  }

  Future<({UserModel user, Map<String, dynamic> profile})> updateProfile(Map<String, dynamic> data) async {
    final resp = await _api.putJson('/api/auth/profile', body: data);
    final user = UserModel.fromJson((resp['user'] as Map).cast<String, dynamic>());
    final profile = (resp['profile'] as Map?)?.cast<String, dynamic>() ?? {};
    await _storage.saveUserSession(user, profile);
    return (user: user, profile: profile);
  }

  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    await _api.postJson('/api/auth/change-password', body: {
      'current_password': currentPassword,
      'new_password': newPassword,
      'confirm_password': newPassword,
    });
  }

  Future<void> logout({bool demoMode = false}) async {
    if (!demoMode) {
      try {
        await _api.postJson('/api/auth/logout');
      } catch (_) {}
    }
    _api.clearSessionTokens();
    await _storage.clearAuthSession();
  }
}
