import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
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
import 'student_provider.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key, required this.onNavigateTab});
  final ValueChanged<int> onNavigateTab;

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final demo = context.read<AuthProvider>().isDemoMode;
      context.read<StudentProvider>()
        ..attachSocket()
        ..load(demoMode: demo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<StudentProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final ctx = prov.contextData;
    final snap = prov.liveSnapshot;

    if (prov.isLoading && ctx == null) {
      return const Padding(padding: EdgeInsets.all(16), child: ShimmerLoadingWidget(itemCount: 4));
    }
    if (prov.error != null && ctx == null) {
      return ErrorRetryView(message: prov.error!, onRetry: () => prov.load(demoMode: demo));
    }
    if (ctx == null) {
      return const AnimatedEmptyState(
        title: 'Profile Pending Assignment',
        subtitle: 'Your student profile has not been assigned to a bus route yet.',
      );
    }

    return RefreshIndicator(
      onRefresh: () => prov.load(demoMode: demo),
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Student Bus Hero Card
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
                      if (snap != null) AnimatedGpsIndicator(gpsStatus: snap.gpsStatus, size: 22),
                      const Spacer(),
                      StatusBadge.fromStatus(snap?.tripStatus ?? 'standby'),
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
                              ctx.bus != null ? '${ctx.bus!.busNumber} • ${ctx.bus!.registrationNumber}' : 'No Bus Assigned',
                              style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Driver: ${ctx.bus?.driverName ?? snap?.driverName ?? "Unassigned"}\n${ctx.currentStageLabel}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                            ),
                            if (ctx.pickupEtaMinutes != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Pickup ETA: ${ctx.pickupEtaMinutes!.toStringAsFixed(0)} min',
                                style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const RiveAnimationWidget(asset: SmartBusRiveAsset.busRouteDrive, width: 120, height: 74),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          AnimatedPrimaryButton(
            label: 'Show Digital QR Boarding Pass',
            icon: Icons.qr_code_2_rounded,
            onPressed: () => widget.onNavigateTab(2),
          ),
          const SizedBox(height: 14),

          // Pickup & Dropoff + Attendance Stats
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              AnimatedStatCard(
                label: 'Attendance Rate',
                value: ctx.attendanceRatePct,
                suffix: '%',
                icon: Icons.verified_rounded,
                accentColor: AppColors.success,
                subtitle: '${ctx.totalBoarded} trips',
                onTap: () => widget.onNavigateTab(2),
              ),
              AnimatedStatCard(
                label: 'Route Stops',
                value: ctx.route?.stops.length ?? 0,
                icon: Icons.pin_drop_rounded,
                accentColor: AppColors.cyan,
                subtitle: ctx.route?.routeCode ?? '',
                onTap: () => widget.onNavigateTab(1),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Pickup & Dropoff Card
          AnimationEngine.fadeSlideIn(
            context,
            index: 2,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pickup & Drop-off', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.my_location_rounded, color: AppColors.success),
                    title: const Text('Pickup Stop'),
                    subtitle: Text(ctx.pickupStop?.stopName ?? ctx.student.pickupLabel ?? 'Not specified'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.flag_rounded, color: AppColors.warning),
                    title: const Text('Drop-off Stop'),
                    subtitle: Text(ctx.dropoffStop?.stopName ?? ctx.student.dropoffLabel ?? ctx.route?.destinationName ?? 'Campus'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Upcoming Stops
          if (ctx.route != null && ctx.route!.stops.isNotEmpty)
            AnimationEngine.fadeSlideIn(
              context,
              index: 3,
              AnimatedGlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upcoming Route Stops', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    for (final s in ctx.route!.stops)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.16),
                              child: Text('${s.stopOrder}', style: const TextStyle(fontSize: 11, color: AppColors.cyan)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(s.stopName, style: const TextStyle(fontWeight: FontWeight.w500))),
                            Text('+${s.scheduledArrivalOffsetMin}m', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
