import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gps_indicator.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/animations/shimmer_loading_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/widgets/error_retry_view.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/repositories/tracking_repository.dart';
import '../auth/auth_provider.dart';
import 'parent_provider.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key, required this.onNavigateTab});
  final ValueChanged<int> onNavigateTab;

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final demo = context.read<AuthProvider>().isDemoMode;
      context.read<ParentProvider>()
        ..attachSocket()
        ..load(demoMode: demo);
    });
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ParentProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final ctx = prov.activeContext;
    final snap = prov.liveSnapshot;

    if (prov.isLoading && ctx == null) {
      return const Padding(padding: EdgeInsets.all(16), child: ShimmerLoadingWidget(itemCount: 4));
    }
    if (prov.error != null && ctx == null) {
      return ErrorRetryView(message: prov.error!, onRetry: () => prov.load(demoMode: demo));
    }
    if (ctx == null) {
      return const AnimatedEmptyState(
        title: 'No Linked Students',
        subtitle: 'Contact school administration to link your child profile.',
      );
    }

    return RefreshIndicator(
      onRefresh: () => prov.load(demoMode: demo),
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // Multiple Child Profiles Switcher
          if (prov.students.isNotEmpty) ...[
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: prov.students.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final st = prov.students[i];
                  final selected = st.id == prov.selectedStudentId;
                  return ChoiceChip(
                    avatar: Icon(Icons.school_rounded, size: 16, color: selected ? Colors.white : AppColors.electricBlue),
                    label: Text('${st.fullName} (${st.classGrade})'),
                    selected: selected,
                    onSelected: (_) => prov.load(studentId: st.id, demoMode: demo),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],

          // AI ETA & Live Bus Hero Card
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
                              ctx.pickupEtaMinutes != null
                                  ? 'Pickup ETA: ${ctx.pickupEtaMinutes!.toStringAsFixed(0)} min'
                                  : ctx.currentStageLabel,
                              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${ctx.bus?.busNumber ?? "No Bus"} • ${ctx.route?.name ?? "Unassigned"}\nStatus: ${ctx.currentStageLabel}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                      const RiveAnimationWidget(
                        asset: SmartBusRiveAsset.busRouteDrive,
                        width: 120,
                        height: 74,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Journey Timeline
          AnimationEngine.fadeSlideIn(
            context,
            index: 1,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Live Journey Timeline', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  for (final step in ctx.tripTimeline)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            step['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            color: step['done'] == true ? AppColors.success : AppColors.darkSecondaryText,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            step['label']?.toString() ?? '',
                            style: TextStyle(
                              fontWeight: step['done'] == true ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Driver Details & Emergency Contacts
          AnimationEngine.fadeSlideIn(
            context,
            index: 2,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Driver & Emergency Contacts', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.primaryBlue,
                      child: Icon(Icons.badge_rounded, color: Colors.white),
                    ),
                    title: Text(ctx.bus?.driverName ?? snap?.driverName ?? 'Driver Unassigned'),
                    subtitle: Text('Phone: ${ctx.bus?.driverPhone ?? snap?.driverPhone ?? "N/A"} • Stop: ${ctx.pickupStop?.stopName ?? ctx.student.pickupLabel ?? "N/A"}'),
                  ),
                  const Divider(),
                  const ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.local_phone_outlined, color: AppColors.cyan),
                    title: Text('Campus Transport Control Desk'),
                    subtitle: Text('+91-98450-10000 • 24/7 Safety Helpline'),
                  ),
                  const SizedBox(height: 8),
                  AnimatedPrimaryButton(
                    label: 'Emergency SOS Alert',
                    icon: Icons.sos_rounded,
                    gradient: AppColors.dangerGradient,
                    onPressed: () async {
                      final res = await TrackingRepository().triggerSos(
                        message: 'Parent SOS triggered for ${ctx.student.fullName} (${ctx.student.studentCode}).',
                        busId: ctx.bus?.id,
                        demoMode: demo,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(res['message']?.toString() ?? 'SOS transmitted.')),
                        );
                      }
                    },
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
