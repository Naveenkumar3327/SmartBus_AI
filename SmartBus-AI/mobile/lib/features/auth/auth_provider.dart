import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../core/network/api_client.dart';
import '../../core/network/socket_service.dart';
import '../../data/datasources/local_storage_service.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';

enum AuthStatus { unknown, onboarding, unauthenticated, authenticated }

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo = AuthRepository();
  final LocalStorageService _storage = LocalStorageService.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  Map<String, dynamic> _profile = {};
  bool _isDemoMode = false;
  bool _biometricEnabled = false;
  bool _isBusy = false;
  String? _error;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  Map<String, dynamic> get profile => _profile;
  bool get isDemoMode => _isDemoMode;
  bool get biometricEnabled => _biometricEnabled;
  bool get isBusy => _isBusy;
  String? get error => _error;
  String get role => _user?.role ?? 'student';

  Future<void> bootstrap() async {
    await ApiClient.instance.init();
    _isDemoMode = await _storage.isDemoModeEnabled();
    _biometricEnabled = await _storage.isBiometricEnabled();
    final onboardingDone = await _storage.isOnboardingDone();
    final token = await _storage.getAuthToken();
    final cached = await _storage.getUserSession();

    if (token != null && token.isNotEmpty && cached != null) {
      _user = cached.user;
      _profile = cached.profile;
      _status = AuthStatus.authenticated;
      if (!_isDemoMode) {
        SocketService.instance.connect(authToken: token);
        // Validate live session quietly in background
        _repo.fetchMe().then((fresh) {
          _user = fresh.user;
          _profile = fresh.profile;
          notifyListeners();
        }).catchError((_) {});
      }
      notifyListeners();
      return;
    }

    _status = onboardingDone ? AuthStatus.unauthenticated : AuthStatus.onboarding;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    await _storage.setOnboardingDone(true);
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> setDemoMode(bool enabled) async {
    _isDemoMode = enabled;
    await _storage.setDemoModeEnabled(enabled);
    notifyListeners();
  }

  Future<void> setServerUrl(String url) async {
    await ApiClient.instance.updateBaseUrl(url);
    notifyListeners();
  }

  Future<bool> login({required String identifier, required String password}) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _repo.login(identifier: identifier, password: password, demoMode: _isDemoMode);
      _user = res.user;
      _profile = res.profile;
      _status = AuthStatus.authenticated;
      if (!_isDemoMode) {
        SocketService.instance.connect(authToken: res.token);
      }
      _isBusy = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String username,
    required String email,
    required String phone,
    required String role,
    required String password,
    String? studentCode,
    String? classGrade,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _repo.register(
        fullName: fullName,
        username: username,
        email: email,
        phone: phone,
        role: role,
        password: password,
        studentCode: studentCode,
        classGrade: classGrade,
      );
      _user = res.user;
      _profile = res.profile;
      _status = AuthStatus.authenticated;
      SocketService.instance.connect(authToken: res.token);
      _isBusy = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics || await _localAuth.isDeviceSupported();
      if (!canCheck) return false;
      return await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock SmartBus AI',
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    _biometricEnabled = enabled;
    await _storage.setBiometricEnabled(enabled);
    notifyListeners();
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    if (_isDemoMode) {
      if (_user != null) {
        _user = UserModel(
          id: _user!.id,
          email: _user!.email,
          username: _user!.username,
          fullName: data['full_name']?.toString() ?? _user!.fullName,
          role: _user!.role,
          phone: data['phone']?.toString() ?? _user!.phone,
        );
        notifyListeners();
      }
      return;
    }
    final fresh = await _repo.updateProfile(data);
    _user = fresh.user;
    _profile = fresh.profile;
    notifyListeners();
  }

  Future<void> logout() async {
    SocketService.instance.disconnect();
    await _repo.logout(demoMode: _isDemoMode);
    _user = null;
    _profile = {};
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
