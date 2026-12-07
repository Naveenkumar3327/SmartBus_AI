import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_bottom_navigation.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_page_transition.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/dashboard_header.dart';
import '../auth/auth_provider.dart';
import '../notifications/notifications_provider.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_settings_screen.dart';
import '../tracking/tracking_provider.dart';
import 'admin_analytics_screen.dart';
import 'admin_crud_screens.dart';
import 'admin_dashboard_screen.dart';
import 'admin_fleet_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TrackingProvider>().attachSocket();
      context.read<NotificationsProvider>().attachSocketListener();
      context.read<NotificationsProvider>().load(demoMode: context.read<AuthProvider>().isDemoMode);
    });
  }

  void _openModule(String module) {
    Navigator.push(context, AnimatedPageTransition(page: AdminModuleScreen(module: module)));
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationsProvider>().unreadCount;
    final demo = context.watch<AuthProvider>().isDemoMode;

    const titles = ['Admin Overview', 'Live Fleet', 'Analytics & AI', 'Notifications', 'Profile'];

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const ListTile(
                leading: Icon(Icons.directions_bus_filled_rounded, color: AppColors.electricBlue, size: 30),
                title: Text('SmartBus Admin', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                subtitle: Text('Enterprise Fleet Control'),
              ),
              const Divider(),
              for (final m in [
                ('buses', 'Bus Management', Icons.directions_bus_outlined),
                ('drivers', 'Driver Management', Icons.badge_outlined),
                ('students', 'Student Management', Icons.school_outlined),
                ('parents', 'Parent Management', Icons.family_restroom_outlined),
                ('routes', 'Route Management', Icons.alt_route_rounded),
                ('trips', 'Trip Management', Icons.timeline_rounded),
                ('attendance', 'Attendance Logs', Icons.fact_check_outlined),
                ('maintenance', 'Maintenance Records', Icons.build_outlined),
                ('emergencies', 'Emergency Alerts', Icons.sos_rounded),
                ('broadcast', 'Broadcast Alert', Icons.campaign_outlined),
                ('settings', 'System Settings', Icons.settings_outlined),
              ])
                ListTile(
                  leading: Icon(m.$3, color: AppColors.electricBlue),
                  title: Text(m.$2),
                  onTap: () {
                    Navigator.pop(context);
                    _openModule(m.$1);
                  },
                ),
            ],
          ),
        ),
      ),
      body: AnimatedGradientBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              DashboardHeader(
                title: titles[_tabIndex],
                unreadCount: unread,
                isDemoMode: demo,
                onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                onNotificationsTap: () => setState(() => _tabIndex = 3),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    AdminDashboardScreen(
                      onNavigateTab: (i) => setState(() => _tabIndex = i),
                      onOpenModule: _openModule,
                    ),
                    const AdminFleetScreen(),
                    const AdminAnalyticsScreen(),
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
          NavTabItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
          NavTabItem(icon: Icons.map_rounded, label: 'Fleet'),
          NavTabItem(icon: Icons.analytics_rounded, label: 'Analytics'),
          NavTabItem(icon: Icons.notifications_rounded, label: 'Alerts'),
          NavTabItem(icon: Icons.person_rounded, label: 'Profile'),
        ],
      ),
    );
  }
}
