import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../tracking/live_map_widget.dart';
import 'student_provider.dart';

class StudentMyBusScreen extends StatelessWidget {
  const StudentMyBusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<StudentProvider>();
    final ctx = prov.contextData;
    final snap = prov.liveSnapshot;

    if (snap == null) {
      return const AnimatedEmptyState(
        title: 'No Bus Telemetry',
        subtitle: 'Live map tracking appears when your assigned bus is active.',
      );
    }

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        LiveMapWidget(buses: [snap], selectedBus: snap, height: 300),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My Bus & Driver', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryBlue,
                  child: Icon(Icons.directions_bus_rounded, color: Colors.white),
                ),
                title: Text('${ctx?.bus?.busNumber ?? snap.busNumber} • ${ctx?.bus?.model ?? snap.model}'),
                subtitle: Text('Reg: ${ctx?.bus?.registrationNumber ?? snap.registrationNumber} • Capacity: ${snap.capacity}'),
              ),
              const Divider(height: 1),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: AppColors.cyan,
                  child: Icon(Icons.badge_rounded, color: Colors.white),
                ),
                title: Text('Driver: ${ctx?.bus?.driverName ?? snap.driverName}'),
                subtitle: Text('Contact: ${ctx?.bus?.driverPhone ?? snap.driverPhone ?? "Via Transport Desk"}'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
