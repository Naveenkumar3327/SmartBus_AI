import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_stat_card.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import 'parent_provider.dart';

class ParentAttendanceScreen extends StatelessWidget {
  const ParentAttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctx = context.watch<ParentProvider>().activeContext;
    if (ctx == null) {
      return const AnimatedEmptyState(
        title: 'No Attendance History',
        subtitle: 'Boarding logs will appear once your student scans their boarding pass.',
      );
    }

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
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
            ),
            AnimatedStatCard(
              label: 'Total Boardings',
              value: ctx.totalBoarded,
              icon: Icons.qr_code_2_rounded,
              accentColor: AppColors.cyan,
              subtitle: '${ctx.totalAlighted} dropped off',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Boarding & Drop-off Logs', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (ctx.boardingHistory.isEmpty)
          const AnimatedEmptyState(title: 'No Scans Yet', subtitle: 'No boarding records found.')
        else
          for (final b in ctx.boardingHistory)
            AnimatedGlassCard(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${b.busNumber ?? ""} • ${b.tripCode ?? ""}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(AppFormatters.formatIsoDateTime(b.boardedAt)),
                trailing: StatusBadge.fromStatus(b.boardingStatus),
              ),
            ),
        const SizedBox(height: 12),
        Text('Recent Bus Trips', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final t in ctx.tripHistory)
          AnimatedGlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.tripCode, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${t.routeName ?? ""} • ${AppFormatters.formatIsoDateTime(t.startedAt)}'),
              trailing: StatusBadge.fromStatus(t.status),
            ),
          ),
      ],
    );
  }
}
