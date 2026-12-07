import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_bottom_navigation.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_page_transition.dart';
import '../../core/widgets/dashboard_header.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_provider.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_settings_screen.dart';
import 'driver_dashboard_screen.dart';
import 'driver_qr_scanner_screen.dart';
import 'driver_route_screen.dart';
import 'driver_trips_screen.dart';

class DriverShell extends StatefulWidget {
  const DriverShell({super.key});

  @override
  State<DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<DriverShell> {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final demo = context.read<AuthProvider>().isDemoMode;
      context.read<NotificationsProvider>().attachSocketListener();
      context.read<NotificationsProvider>().load(demoMode: demo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationsProvider>().unreadCount;
    final demo = context.watch<AuthProvider>().isDemoMode;
    const titles = ['Driver Cockpit', 'Trips & Passengers', 'Assigned Route', 'QR Scanner', 'Profile'];

    return Scaffold(
      body: AnimatedGradientBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              DashboardHeader(
                title: titles[_tabIndex],
                unreadCount: unread,
                isDemoMode: demo,
                onNotificationsTap: () => Navigator.push(
                  context,
                  AnimatedPageTransition(
                    page: Scaffold(appBar: AppBar(title: const Text('Driver Alerts')), body: const NotificationsScreen()),
                  ),
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    DriverDashboardScreen(onNavigateTab: (i) => setState(() => _tabIndex = i)),
                    const DriverTripsScreen(),
                    const DriverRouteScreen(),
                    const DriverQrScannerScreen(),
                    const ProfileSettingsScreen(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: AnimatedBottomNavigation(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          NavTabItem(icon: Icons.speed_rounded, label: 'Dashboard'),
          NavTabItem(icon: Icons.directions_bus_rounded, label: 'Trips'),
          NavTabItem(icon: Icons.alt_route_rounded, label: 'Route'),
          NavTabItem(icon: Icons.qr_code_scanner_rounded, label: 'Scanner'),
          NavTabItem(icon: Icons.person_rounded, label: 'Profile'),
        ],
      ),
    );
  }
}
