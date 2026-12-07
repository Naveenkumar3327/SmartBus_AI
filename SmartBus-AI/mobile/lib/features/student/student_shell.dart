import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_bottom_navigation.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/widgets/dashboard_header.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_provider.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_settings_screen.dart';
import 'student_boarding_pass_screen.dart';
import 'student_dashboard_screen.dart';
import 'student_my_bus_screen.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({super.key});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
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
    const titles = ['Student Home', 'My Bus', 'Boarding Pass', 'Alerts', 'Profile'];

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
                    StudentDashboardScreen(onNavigateTab: (i) => setState(() => _tabIndex = i)),
                    const StudentMyBusScreen(),
                    const StudentBoardingPassScreen(),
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
          NavTabItem(icon: Icons.directions_bus_rounded, label: 'My Bus'),
          NavTabItem(icon: Icons.qr_code_2_rounded, label: 'Pass'),
          NavTabItem(icon: Icons.notifications_rounded, label: 'Alerts'),
          NavTabItem(icon: Icons.person_rounded, label: 'Profile'),
        ],
      ),
    );
  }
}
