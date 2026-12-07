import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../tracking/live_map_widget.dart';
import 'parent_provider.dart';

class ParentTrackingScreen extends StatelessWidget {
  const ParentTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<ParentProvider>();
    final snap = prov.liveSnapshot;
    final ctx = prov.activeContext;

    if (snap == null) {
      return const AnimatedEmptyState(
        title: 'No Bus Telemetry',
        subtitle: 'Live GPS tracking becomes active as soon as the assigned bus starts its trip.',
      );
    }

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        LiveMapWidget(buses: [snap], selectedBus: snap, height: 320),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Route & Stop ETA', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                'Pickup Stop: ${ctx?.pickupStop?.stopName ?? ctx?.student.pickupLabel ?? "Assigned Stop"}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                'Destination: ${ctx?.dropoffStop?.stopName ?? ctx?.route?.destinationName ?? "Campus"}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              if (snap.etaPrediction != null)
                Row(
                  children: [
                    Chip(
                      label: Text('ETA ${snap.etaPrediction!.predictedEtaMinutes.toStringAsFixed(1)} min'),
                      backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.16),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text('${snap.etaPrediction!.remainingDistanceKm.toStringAsFixed(1)} km left'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
