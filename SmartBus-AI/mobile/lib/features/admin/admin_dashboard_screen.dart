import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_stat_card.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/animations/shimmer_loading_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/widgets/error_retry_view.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/repositories/admin_repository.dart';
import '../auth/auth_provider.dart';
import '../tracking/live_map_widget.dart';
import '../tracking/tracking_provider.dart';
import 'admin_provider.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.onNavigateTab, required this.onOpenModule});

  final ValueChanged<int> onNavigateTab;
  final ValueChanged<String> onOpenModule;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    await Future.wait([
      context.read<AdminProvider>().loadOverview(demoMode: demo),
      context.read<TrackingProvider>().loadBuses(demoMode: demo),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final tracking = context.watch<TrackingProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final ov = admin.overview;

    if (admin.isLoading && ov == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: ShimmerLoadingWidget(itemCount: 4, cardHeight: 110),
      );
    }

    if (admin.error != null && ov == null) {
      return ErrorRetryView(message: admin.error!, onRetry: _refresh);
    }

    final stats = ov?.stats;
    final heroBus = tracking.selectedBus ?? (ov?.busSnapshots.isNotEmpty == true ? ov!.busSnapshots.first : null);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Hero Card (Deep Navy -> Electric Blue + Rive Bus Driving)
          AnimationEngine.fadeSlideIn(
            context,
            AnimatedGlassCard(
              gradient: AppColors.heroGradient,
              glowColor: AppColors.primaryBlue.withValues(alpha: 0.35),
              onTap: () => widget.onNavigateTab(1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'FLEET COMMAND CENTER',
                          style: TextStyle(color: AppColors.cyan, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.6),
                        ),
                      ),
                      const Spacer(),
                      if (heroBus != null) StatusBadge.fromStatus(heroBus.tripStatus),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              heroBus != null ? '${heroBus.busNumber} • ${heroBus.registrationNumber}' : 'Fleet Ready',
                              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              heroBus != null
                                  ? 'Driver: ${heroBus.driverName}\n${heroBus.routeName}'
                                  : 'Monitor live GPS buses, AI ETAs & safety alerts',
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                            ),
                            if (heroBus?.etaPrediction != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'AI ETA: ${heroBus!.etaPrediction!.predictedEtaMinutes.toStringAsFixed(1)} min',
                                style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700, fontSize: 13.5),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      RiveAnimationWidget(
                        asset: SmartBusRiveAsset.busRouteDrive,
                        width: 135,
                        height: 82,
                        isAlert: (stats?.delayedBuses ?? 0) > 0,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 6 Required KPI Statistics Cards
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.38,
            children: [
              AnimationEngine.fadeSlideIn(
                context,
                index: 1,
                AnimatedStatCard(
                  label: 'Total Buses',
                  value: stats?.totalBuses ?? 0,
                  icon: Icons.directions_bus_rounded,
                  accentColor: AppColors.electricBlue,
                  subtitle: '${stats?.activeBuses ?? 0} active',
                  onTap: () => widget.onOpenModule('buses'),
                ),
              ),
              AnimationEngine.fadeSlideIn(
                context,
                index: 2,
                AnimatedStatCard(
                  label: 'Active Trips',
                  value: stats?.activeTrips ?? 0,
                  icon: Icons.route_rounded,
                  accentColor: AppColors.cyan,
                  subtitle: '${stats?.studentsTravelling ?? 0} onboard',
                  onTap: () => widget.onOpenModule('trips'),
                ),
              ),
              AnimationEngine.fadeSlideIn(
                context,
                index: 3,
                AnimatedStatCard(
                  label: 'Total Students',
                  value: stats?.totalStudents ?? 0,
                  icon: Icons.school_rounded,
                  accentColor: AppColors.success,
                  subtitle: '${stats?.totalParents ?? 0} parents',
                  onTap: () => widget.onOpenModule('students'),
                ),
              ),
              AnimationEngine.fadeSlideIn(
                context,
                index: 4,
                AnimatedStatCard(
                  label: 'Active Drivers',
                  value: stats?.totalDrivers ?? 0,
                  icon: Icons.badge_rounded,
                  accentColor: AppColors.purple,
                  subtitle: '${stats?.totalRoutes ?? 0} routes',
                  onTap: () => widget.onOpenModule('drivers'),
                ),
              ),
              AnimationEngine.fadeSlideIn(
                context,
                index: 5,
                AnimatedStatCard(
                  label: 'Delayed Buses',
                  value: stats?.delayedBuses ?? 0,
                  icon: Icons.schedule_rounded,
                  accentColor: AppColors.warning,
                  subtitle: '${stats?.emergencyAlerts ?? 0} alerts',
                  onTap: () => widget.onNavigateTab(1),
                ),
              ),
              AnimationEngine.fadeSlideIn(
                context,
                index: 6,
                AnimatedStatCard(
                  label: 'Completed Trips',
                  value: stats?.completedTrips ?? 0,
                  icon: Icons.check_circle_rounded,
                  accentColor: AppColors.success,
                  subtitle: '${stats?.todayTrips ?? 0} today',
                  onTap: () => widget.onNavigateTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Open SOS Alerts Banner if any
          if (ov != null && ov.openAlerts.isNotEmpty) ...[
            AnimatedGlassCard(
              glowColor: AppColors.danger.withValues(alpha: 0.25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.emergency_share_rounded, color: AppColors.danger),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Open Emergency Alerts (${ov.openAlerts.length})',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppColors.danger),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onOpenModule('emergencies'),
                        child: const Text('Manage'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final a in ov.openAlerts.take(2))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${a.busNumber ?? "Fleet"} • ${a.alertType.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(a.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: TextButton(
                        onPressed: () async {
                          if (!demo) {
                            await AdminRepository().resolveEmergency(a.id);
                            await _refresh();
                          }
                        },
                        child: const Text('Resolve'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Live Fleet Preview Map
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Live Fleet Telemetry', style: Theme.of(context).textTheme.titleLarge),
              TextButton(onPressed: () => widget.onNavigateTab(1), child: const Text('Full Map')),
            ],
          ),
          const SizedBox(height: 8),
          LiveMapWidget(
            buses: tracking.buses,
            selectedBus: tracking.selectedBus,
            onBusSelected: (b) => tracking.selectBus(b.busId),
            height: 240,
          ),
          const SizedBox(height: 16),

          // Quick Management Modules Grid
          Text('Administration Modules', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in [
                ('buses', 'Buses', Icons.directions_bus_outlined),
                ('drivers', 'Drivers', Icons.badge_outlined),
                ('students', 'Students', Icons.school_outlined),
                ('parents', 'Parents', Icons.family_restroom_outlined),
                ('routes', 'Routes', Icons.alt_route_rounded),
                ('trips', 'Trips', Icons.timeline_rounded),
                ('attendance', 'Attendance', Icons.fact_check_outlined),
                ('maintenance', 'Maintenance', Icons.build_outlined),
                ('broadcast', 'Broadcast', Icons.campaign_outlined),
                ('settings', 'System', Icons.settings_suggest_outlined),
              ])
                ActionChip(
                  avatar: Icon(item.$3, size: 17, color: AppColors.electricBlue),
                  label: Text(item.$2),
                  onPressed: () => widget.onOpenModule(item.$1),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
