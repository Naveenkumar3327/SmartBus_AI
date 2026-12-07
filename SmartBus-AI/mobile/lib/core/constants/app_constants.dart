/// Application-wide constants and environment defaults.
class AppConstants {
  AppConstants._();

  static const String appName = 'SmartBus AI';
  static const String appTagline = 'AI-Powered Smart Transit & Telemetry';

  /// Default Android Emulator host alias to reach Flask backend on host machine.
  /// Users can override this directly in the Login / Settings server URL dialog
  /// (e.g., http://192.168.x.x:5000 on physical Android devices, or http://127.0.0.1:5000 on desktop/web).
  static const String defaultBaseUrl = String.fromEnvironment(
    'SMARTBUS_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );

  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: '',
  );

  static const Duration apiTimeout = Duration(seconds: 15);
  static const Duration fastAnimation = Duration(milliseconds: 240);
  static const Duration mediumAnimation = Duration(milliseconds: 360);
  static const Duration heroAnimation = Duration(milliseconds: 650);

  // Storage Keys
  static const String keyBaseUrl = 'smartbus_base_url';
  static const String keyThemeMode = 'smartbus_theme_mode';
  static const String keyOnboardingDone = 'smartbus_onboarding_done';
  static const String keyDemoMockMode = 'smartbus_demo_mock_mode';
  static const String keyBiometricEnabled = 'smartbus_biometric_enabled';
  static const String keyAuthToken = 'smartbus_auth_token';
  static const String keyUserJson = 'smartbus_user_json';
  static const String keySavedEmail = 'smartbus_saved_email';
}
