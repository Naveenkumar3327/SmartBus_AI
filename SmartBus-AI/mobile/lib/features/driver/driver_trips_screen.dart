import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/auth_provider.dart';
import 'driver_provider.dart';

class DriverTripsScreen extends StatelessWidget {
  const DriverTripsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final drv = context.watch<DriverProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final students = drv.data?.assignedStudents ?? [];
    final history = drv.data?.tripHistory ?? [];

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Passenger Manifest', icon: Icon(Icons.checklist_rounded, size: 18)),
              Tab(text: 'Trip History', icon: Icon(Icons.history_rounded, size: 18)),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // Passenger Manifest
                students.isEmpty
                    ? const AnimatedEmptyState(
                        title: 'No Assigned Students',
                        subtitle: 'Students assigned to your bus will appear here.',
                      )
                    : ListView.builder(
                        padding: AppSpacing.pagePadding,
                        itemCount: students.length,
                        itemBuilder: (context, i) {
                          final s = students[i];
                          final boarded = s['boarded'] == true;
                          final alighted = s['alighted'] == true;
                          return AnimationEngine.fadeSlideIn(
                            context,
                            index: i,
                            AnimatedGlassCard(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: (boarded ? AppColors.success : AppColors.electricBlue).withValues(alpha: 0.16),
                                    child: Icon(
                                      alighted
                                          ? Icons.done_all_rounded
                                          : boarded
                                              ? Icons.check_rounded
                                              : Icons.person_outline_rounded,
                                      color: boarded ? AppColors.success : AppColors.electricBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${s['full_name']} (${s['student_code']})',
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          '${s['class_grade']} • Stop: ${s['pickup_label']}',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!boarded && drv.data?.activeTrip != null)
                                    FilledButton.tonal(
                                      onPressed: () async {
                                        try {
                                          final res = await drv.verifyQr(
                                            s['qr_token']?.toString() ?? s['student_code'].toString(),
                                            status: 'boarded',
                                            demoMode: demo,
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text(res['message']?.toString() ?? 'Checked in')),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                          }
                                        }
                                      },
                                      child: const Text('Board'),
                                    )
                                  else if (boarded && !alighted && drv.data?.activeTrip != null)
                                    OutlinedButton(
                                      onPressed: () async {
                                        try {
                                          final res = await drv.verifyQr(
                                            s['qr_token']?.toString() ?? s['student_code'].toString(),
                                            status: 'alighted',
                                            demoMode: demo,
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text(res['message']?.toString() ?? 'Alighted')),
                                            );
                                          }
                                        } catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                                          }
                                        }
                                      },
                                      child: const Text('Alight'),
                                    )
                                  else
                                    StatusBadge.fromStatus(alighted ? 'alighted' : boarded ? 'boarded' : 'scheduled'),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                // Trip History
                history.isEmpty
                    ? const AnimatedEmptyState(
                        title: 'No Trips Recorded',
                        subtitle: 'Completed and active trips appear here.',
                      )
                    : ListView.builder(
                        padding: AppSpacing.pagePadding,
                        itemCount: history.length,
                        itemBuilder: (context, i) {
                          final t = history[i];
                          return AnimatedGlassCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('${t.tripCode} • ${t.routeName ?? ""}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                'Started ${AppFormatters.formatIsoDateTime(t.startedAt)} • ${t.distanceCoveredKm} km',
                              ),
                              trailing: StatusBadge.fromStatus(t.status),
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
