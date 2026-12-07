import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../tracking/live_map_widget.dart';
import 'driver_provider.dart';

class DriverRouteScreen extends StatelessWidget {
  const DriverRouteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final drv = context.watch<DriverProvider>();
    final route = drv.data?.route;
    final snap = drv.liveSnapshot;

    if (route == null) {
      return const AnimatedEmptyState(
        title: 'No Assigned Route',
        subtitle: 'Contact fleet administration to assign a route to your bus.',
      );
    }

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        if (snap != null)
          LiveMapWidget(
            buses: [snap],
            selectedBus: snap,
            height: 260,
          ),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${route.routeCode} • ${route.name}', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${route.originName} -> ${route.destinationName} • ${route.totalDistanceKm} km (${route.estimatedDurationMin} min)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              for (int i = 0; i < route.stops.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.18),
                        child: Text(
                          '${route.stops[i].stopOrder}',
                          style: const TextStyle(color: AppColors.cyan, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(route.stops[i].stopName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(
                              '+${route.stops[i].scheduledArrivalOffsetMin} min • Geofence ${route.stops[i].geofenceRadiusM.round()}m',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
