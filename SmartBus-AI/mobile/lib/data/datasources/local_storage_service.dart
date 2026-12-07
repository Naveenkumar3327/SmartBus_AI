import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../models/user_model.dart';

/// Persists auth tokens securely (Keystore/EncryptedSharedPreferences) and non-sensitive settings in SharedPreferences.
class LocalStorageService {
  LocalStorageService._();
  static final LocalStorageService instance = LocalStorageService._();

  static const FlutterSecureStorage _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  Future<void> saveAuthToken(String token) async {
    try {
      await _secure.write(key: AppConstants.keyAuthToken, value: token);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyAuthToken, token);
    }
  }

  Future<String?> getAuthToken() async {
    try {
      final v = await _secure.read(key: AppConstants.keyAuthToken);
      if (v != null) return v;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keyAuthToken);
  }

  Future<void> saveUserSession(UserModel user, Map<String, dynamic> profile) async {
    final payload = jsonEncode({'user': user.toJson(), 'profile': profile});
    try {
      await _secure.write(key: AppConstants.keyUserJson, value: payload);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyUserJson, payload);
    }
  }

  Future<({UserModel user, Map<String, dynamic> profile})?> getUserSession() async {
    try {
      String? raw;
      try {
        raw = await _secure.read(key: AppConstants.keyUserJson);
      } catch (_) {}
      raw ??= (await SharedPreferences.getInstance()).getString(AppConstants.keyUserJson);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final user = UserModel.fromJson(map['user'] as Map<String, dynamic>);
      final profile = (map['profile'] as Map?)?.cast<String, dynamic>() ?? {};
      return (user: user, profile: profile);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAuthSession() async {
    try {
      await _secure.delete(key: AppConstants.keyAuthToken);
      await _secure.delete(key: AppConstants.keyUserJson);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyAuthToken);
    await prefs.remove(AppConstants.keyUserJson);
  }

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keyBaseUrl) ?? AppConstants.defaultBaseUrl;
  }

  Future<void> setBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyBaseUrl, normalized);
  }

  Future<bool> isOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyOnboardingDone) ?? false;
  }

  Future<void> setOnboardingDone(bool done) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyOnboardingDone, done);
  }

  Future<bool> isDemoModeEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyDemoMockMode) ?? false;
  }

  Future<void> setDemoModeEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyDemoMockMode, enabled);
  }

  Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyBiometricEnabled) ?? false;
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyBiometricEnabled, enabled);
  }

  Future<String?> getSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.keySavedEmail);
  }

  Future<void> setSavedEmail(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keySavedEmail, email);
  }
}
