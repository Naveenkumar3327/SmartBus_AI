import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartbus_ai/core/theme/app_theme.dart';
import 'package:smartbus_ai/core/theme/theme_provider.dart';
import 'package:smartbus_ai/data/datasources/demo_mock_datasource.dart';
import 'package:smartbus_ai/data/models/bus_snapshot_model.dart';
import 'package:smartbus_ai/features/admin/admin_provider.dart';
import 'package:smartbus_ai/features/admin/admin_shell.dart';
import 'package:smartbus_ai/features/auth/auth_provider.dart';
import 'package:smartbus_ai/features/driver/driver_provider.dart';
import 'package:smartbus_ai/features/driver/driver_shell.dart';
import 'package:smartbus_ai/features/notifications/notifications_provider.dart';
import 'package:smartbus_ai/features/parent/parent_provider.dart';
import 'package:smartbus_ai/features/parent/parent_shell.dart';
import 'package:smartbus_ai/features/student/student_provider.dart';
import 'package:smartbus_ai/features/student/student_shell.dart';
import 'package:smartbus_ai/features/tracking/tracking_provider.dart';

Widget _wrapWithProviders({
  required Widget child,
  required AuthProvider auth,
  ThemeProvider? theme,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: theme ?? ThemeProvider()),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider(create: (_) => TrackingProvider()),
      ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ChangeNotifierProvider(create: (_) => AdminProvider()),
      ChangeNotifierProvider(create: (_) => DriverProvider()),
      ChangeNotifierProvider(create: (_) => ParentProvider()),
      ChangeNotifierProvider(create: (_) => StudentProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: ThemeMode.dark,
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ThemeProvider switches between dark and light modes', () async {
    final tp = ThemeProvider();
    expect(tp.isDark, isTrue);
    await tp.toggleTheme();
    expect(tp.isDark, isFalse);
    await tp.setThemeMode(ThemeMode.dark);
    expect(tp.isDark, isTrue);
  });

  test('BusSnapshotModel parses backend snapshot JSON accurately', () {
    final snap = BusSnapshotModel.fromJson({
      'bus_id': 7,
      'bus_number': 'BUS-07',
      'registration_number': 'KA-01-SB-07',
      'model': 'Volvo EV',
      'capacity': 40,
      'assigned_students_count': 25,
      'boarded_count': 20,
      'occupancy_pct': 50.0,
      'bus_status': 'active',
      'driver_name': 'Marcus Sterling',
      'route_name': 'North Corridor',
      'trip_status': 'active',
      'gps_status': 'live',
      'is_live_gps': true,
      'latest_gps': {'latitude': 12.9716, 'longitude': 77.5946, 'speed_kmh': 35.0, 'heading': 90.0},
      'eta_prediction': {'predicted_eta_minutes': 9.5, 'delay_probability': 0.1, 'is_delayed_predicted': false, 'method_used': 'ml_random_forest'},
    });
    expect(snap.busNumber, 'BUS-07');
    expect(snap.isLiveGps, isTrue);
    expect(snap.latestGps?.speedKmh, 35.0);
    expect(snap.etaPrediction?.predictedEtaMinutes, 9.5);
  });

  test('DemoMockDatasource maps role accounts accurately', () {
    expect(DemoMockDatasource.userForRole('admin@smartbus.edu').role, 'admin');
    expect(DemoMockDatasource.userForRole('driver1@smartbus.edu').role, 'driver');
    expect(DemoMockDatasource.userForRole('parent1@smartbus.edu').role, 'parent');
    expect(DemoMockDatasource.userForRole('student1@smartbus.edu').role, 'student');
  });

  testWidgets('AdminShell renders KPI dashboard in Demo Mode', (tester) async {
    final auth = AuthProvider();
    await auth.setDemoMode(true);
    await auth.login(identifier: 'admin@smartbus.edu', password: 'Admin@123');

    await tester.pumpWidget(_wrapWithProviders(child: const AdminShell(), auth: auth));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Total Buses'), findsOneWidget);
    expect(find.text('Active Trips'), findsOneWidget);
    expect(find.text('FLEET COMMAND CENTER'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('DriverShell renders cockpit and trip controls in Demo Mode', (tester) async {
    final auth = AuthProvider();
    await auth.setDemoMode(true);
    await auth.login(identifier: 'driver1@smartbus.edu', password: 'Driver@123');

    await tester.pumpWidget(_wrapWithProviders(child: const DriverShell(), auth: auth));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Trip & GPS Cockpit'), findsOneWidget);
    expect(find.text('Passengers Onboard'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('ParentShell renders ETA and Journey Timeline in Demo Mode', (tester) async {
    final auth = AuthProvider();
    await auth.setDemoMode(true);
    await auth.login(identifier: 'parent1@smartbus.edu', password: 'Parent@123');

    await tester.pumpWidget(_wrapWithProviders(child: const ParentShell(), auth: auth));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Live Journey Timeline'), findsOneWidget);
    expect(find.text('Driver & Emergency Contacts'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('StudentShell renders Bus Hero and QR Boarding Pass in Demo Mode', (tester) async {
    final auth = AuthProvider();
    await auth.setDemoMode(true);
    await auth.login(identifier: 'student1@smartbus.edu', password: 'Student@123');

    await tester.pumpWidget(_wrapWithProviders(child: const StudentShell(), auth: auth));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Show Digital QR Boarding Pass'), findsOneWidget);
    await tester.tap(find.text('Pass'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('DIGITAL BOARDING PASS'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
