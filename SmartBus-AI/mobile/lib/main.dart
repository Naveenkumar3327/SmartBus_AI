import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/admin/admin_provider.dart';
import 'features/admin/admin_shell.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/onboarding_screen.dart';
import 'features/auth/splash_screen.dart';
import 'features/driver/driver_provider.dart';
import 'features/driver/driver_shell.dart';
import 'features/notifications/notifications_provider.dart';
import 'features/parent/parent_provider.dart';
import 'features/parent/parent_shell.dart';
import 'features/student/student_provider.dart';
import 'features/student/student_shell.dart';
import 'features/tracking/tracking_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartBusApp());
}

class SmartBusApp extends StatelessWidget {
  const SmartBusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()..loadTheme()),
        ChangeNotifierProvider(create: (_) => AuthProvider()..bootstrap()),
        ChangeNotifierProvider(create: (_) => TrackingProvider()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
        ChangeNotifierProvider(create: (_) => DriverProvider()),
        ChangeNotifierProvider(create: (_) => ParentProvider()),
        ChangeNotifierProvider(create: (_) => StudentProvider()),
      ],
      child: Consumer2<ThemeProvider, AuthProvider>(
        builder: (context, theme, auth, _) {
          return MaterialApp(
            title: 'SmartBus AI',
            debugShowCheckedModeBanner: false,
            themeMode: theme.themeMode,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeAnimationDuration: const Duration(milliseconds: 280),
            home: _resolveRoot(auth),
          );
        },
      ),
    );
  }

  Widget _resolveRoot(AuthProvider auth) {
    return switch (auth.status) {
      AuthStatus.unknown => const SplashScreen(),
      AuthStatus.onboarding => const OnboardingScreen(),
      AuthStatus.unauthenticated => const LoginScreen(),
      AuthStatus.authenticated => switch (auth.role) {
          'admin' => const AdminShell(),
          'driver' => const DriverShell(),
          'parent' => const ParentShell(),
          _ => const StudentShell(),
        },
    };
  }
}
