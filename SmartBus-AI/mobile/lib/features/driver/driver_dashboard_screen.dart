import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gps_indicator.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animated_stat_card.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/animations/shimmer_loading_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/widgets/error_retry_view.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/auth_provider.dart';
import 'driver_provider.dart';

class DriverDashboardScreen extends StatefulWidget {
  const DriverDashboardScreen({super.key, required this.onNavigateTab});
  final ValueChanged<int> onNavigateTab;

  @override
  State<DriverDashboardScreen> createState() => _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends State<DriverDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DriverProvider>().loadDashboard(demoMode: context.read<AuthProvider>().isDemoMode);
    });
  }

  Future<void> _runAction(Future<String> Function() action) async {
    try {
      final msg = await action();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final drv = context.watch<DriverProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final data = drv.data;

    if (drv.isLoading && data == null) {
      return const Padding(padding: EdgeInsets.all(16), child: ShimmerLoadingWidget(itemCount: 4));
    }
    if (drv.error != null && data == null) {
      return ErrorRetryView(message: drv.error!, onRetry: () => drv.loadDashboard(demoMode: demo));
    }

    final bus = data?.bus;
    final trip = data?.activeTrip;
    final snap = drv.liveSnapshot;
    final summary = data?.dailySummary ?? {};
    final isPaused = trip?.status == 'paused';

    return RefreshIndicator(
      onRefresh: () => drv.loadDashboard(demoMode: demo),
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Assigned Bus & Active Trip Hero Card
          AnimationEngine.fadeSlideIn(
            context,
            AnimatedGlassCard(
              gradient: AppColors.heroGradient,
              glowColor: AppColors.primaryBlue.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (snap != null) AnimatedGpsIndicator(gpsStatus: snap.gpsStatus, size: 22),
                      const Spacer(),
                      StatusBadge.fromStatus(trip?.status ?? 'standby'),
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
                              bus != null ? '${bus.busNumber} • ${bus.model}' : 'No Bus Assigned',
                              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              data?.route != null
                                  ? '${data!.route!.name} (${data.route!.routeCode})\n${data.route!.originName} -> ${data.route!.destinationName}'
                                  : 'Awaiting route assignment',
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                      RiveAnimationWidget(
                        asset: SmartBusRiveAsset.busRouteDrive,
                        width: 125,
                        height: 76,
                        isActive: trip != null && !isPaused,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Trip Lifecycle Controls
          AnimationEngine.fadeSlideIn(
            context,
            index: 1,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Trip & GPS Cockpit', style: Theme.of(context).textTheme.titleMedium),
                  if (drv.gpsPermissionNote != null) ...[
                    const SizedBox(height: 6),
                    Text(drv.gpsPermissionNote!, style: const TextStyle(color: AppColors.warning, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
                  if (trip == null)
                    AnimatedPrimaryButton(
                      label: 'Start Trip & GPS Tracking',
                      icon: Icons.play_arrow_rounded,
                      gradient: AppColors.successGradient,
                      isLoading: drv.isActionBusy,
                      onPressed: () => _runAction(() => drv.startTrip(demoMode: demo)),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: AnimatedPrimaryButton(
                            label: isPaused ? 'Resume' : 'Pause',
                            icon: isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                            gradient: isPaused ? AppColors.electricGradient : AppColors.warningGradient,
                            isLoading: drv.isActionBusy,
                            onPressed: () => _runAction(() => isPaused ? drv.resumeTrip(demoMode: demo) : drv.pauseTrip(demoMode: demo)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AnimatedPrimaryButton(
                            label: 'End Trip',
                            icon: Icons.stop_rounded,
                            gradient: AppColors.dangerGradient,
                            isLoading: drv.isActionBusy,
                            onPressed: () => _runAction(() => drv.endTrip(demoMode: demo)),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _runAction(() => drv.stepDemoGps(demoMode: demo)),
                          icon: const Icon(Icons.science_outlined, color: AppColors.warning, size: 18),
                          label: const Text('Demo GPS Step'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => widget.onNavigateTab(3),
                          icon: const Icon(Icons.qr_code_scanner_rounded, color: AppColors.cyan, size: 18),
                          label: const Text('Scan QR'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Daily Stats
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              AnimatedStatCard(
                label: 'Passengers Onboard',
                value: (summary['boarded_count'] as num?) ?? 0,
                icon: Icons.groups_rounded,
                accentColor: AppColors.cyan,
                subtitle: 'Cap ${summary['capacity'] ?? 40}',
                onTap: () => widget.onNavigateTab(1),
              ),
              AnimatedStatCard(
                label: 'Distance Today',
                value: (summary['distance_today_km'] as num?) ?? 0.0,
                suffix: ' km',
                icon: Icons.speed_rounded,
                accentColor: AppColors.electricBlue,
                subtitle: '${summary['trips_today'] ?? 0} trips',
                onTap: () => widget.onNavigateTab(1),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Emergency SOS Trigger
          AnimatedPrimaryButton(
            label: 'Emergency SOS Dispatch',
            icon: Icons.sos_rounded,
            gradient: AppColors.dangerGradient,
            onPressed: () => _runAction(() => drv.triggerSos(demoMode: demo)),
          ),
        ],
      ),
    );
  }
}
