import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_bottom_navigation.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/widgets/dashboard_header.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_provider.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_settings_screen.dart';
import 'parent_attendance_screen.dart';
import 'parent_dashboard_screen.dart';
import 'parent_tracking_screen.dart';

class ParentShell extends StatefulWidget {
  const ParentShell({super.key});

  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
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
    const titles = ['Parent Portal', 'Live Tracking', 'Attendance', 'Alerts', 'Profile'];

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
                onNotificationsTap: () => setState(() => _tabIndex = 3),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    ParentDashboardScreen(onNavigateTab: (i) => setState(() => _tabIndex = i)),
                    const ParentTrackingScreen(),
                    const ParentAttendanceScreen(),
                    const NotificationsScreen(),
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
        unreadBadgeIndex: 3,
        unreadCount: unread,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          NavTabItem(icon: Icons.home_rounded, label: 'Home'),
          NavTabItem(icon: Icons.location_on_rounded, label: 'Tracking'),
          NavTabItem(icon: Icons.fact_check_rounded, label: 'Attendance'),
          NavTabItem(icon: Icons.notifications_rounded, label: 'Alerts'),
          NavTabItem(icon: Icons.person_rounded, label: 'Profile'),
        ],
      ),
    );
  }
}
