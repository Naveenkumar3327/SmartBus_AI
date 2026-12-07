import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import 'student_provider.dart';

class StudentBoardingPassScreen extends StatelessWidget {
  const StudentBoardingPassScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctx = context.watch<StudentProvider>().contextData;
    if (ctx == null) {
      return const AnimatedEmptyState(
        title: 'Boarding Pass Unavailable',
        subtitle: 'Your digital pass is generated once your student record is linked.',
      );
    }
    final s = ctx.student;

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        AnimatedGlassCard(
          gradient: AppColors.heroGradient,
          glowColor: AppColors.primaryBlue.withValues(alpha: 0.35),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'DIGITAL BOARDING PASS',
                    style: TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: 0.8),
                  ),
                  StatusBadge(label: s.busNumber ?? 'UNASSIGNED', color: AppColors.success),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: QrImageView(
                  data: s.qrPayload,
                  version: QrVersions.auto,
                  size: 190,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Text(s.fullName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              Text(
                '${s.studentCode} • ${s.classGrade}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                'Route: ${s.routeName ?? "Not assigned"} • Stop: ${s.pickupLabel ?? "Main"}',
                style: const TextStyle(color: AppColors.cyan, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Boarding History', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (ctx.boardingHistory.isEmpty)
          const AnimatedEmptyState(title: 'No Boarding Logs', subtitle: 'Your QR scan history will appear here.')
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
      ],
    );
  }
}
