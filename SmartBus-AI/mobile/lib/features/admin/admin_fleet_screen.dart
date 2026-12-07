import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gps_indicator.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/shimmer_loading_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/widgets/status_badge.dart';
import '../auth/auth_provider.dart';
import '../tracking/live_map_widget.dart';
import '../tracking/tracking_provider.dart';

class AdminFleetScreen extends StatefulWidget {
  const AdminFleetScreen({super.key});

  @override
  State<AdminFleetScreen> createState() => _AdminFleetScreenState();
}

class _AdminFleetScreenState extends State<AdminFleetScreen> {
  String _statusFilter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    await context.read<TrackingProvider>().loadBuses(
          status: _statusFilter == 'all' ? null : _statusFilter,
          search: _search.isEmpty ? null : _search,
          demoMode: demo,
        );
  }

  @override
  Widget build(BuildContext context) {
    final tracking = context.watch<TrackingProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          LiveMapWidget(
            buses: tracking.buses,
            selectedBus: tracking.selectedBus,
            onBusSelected: (b) => tracking.selectBus(b.busId),
            height: 280,
          ),
          const SizedBox(height: 12),
          // Demo GPS Simulation Controls (explicitly labeled)
          AnimatedGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.play_circle_outline_rounded, color: AppColors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('DEMO GPS SIMULATION', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      Text(
                        tracking.simRunning ? 'Simulated buses moving live' : 'Paused — press Play to simulate fleet motion',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => tracking.stepBackendSimulation(demoMode: demo),
                  child: const Text('Step'),
                ),
                FilledButton.tonal(
                  onPressed: () => tracking.toggleBackendSimulation(demoMode: demo),
                  child: Text(tracking.simRunning ? 'Stop' : 'Start'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search bus number, driver, or route...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) {
              _search = v;
              _load();
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final s in ['all', 'active', 'inactive'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s.toUpperCase()),
                    selected: _statusFilter == s,
                    onSelected: (_) {
                      setState(() => _statusFilter = s);
                      _load();
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (tracking.isLoading && tracking.buses.isEmpty)
            const ShimmerLoadingWidget(itemCount: 3)
          else if (tracking.buses.isEmpty)
            const AnimatedEmptyState(
              title: 'No Buses Found',
              subtitle: 'Try adjusting your search query or status filter.',
            )
          else
            ...List.generate(tracking.buses.length, (i) {
              final bus = tracking.buses[i];
              final isSelected = tracking.selectedBus?.busId == bus.busId;
              return AnimationEngine.fadeSlideIn(
                context,
                index: i,
                AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  glowColor: isSelected ? AppColors.cyan.withValues(alpha: 0.25) : null,
                  onTap: () => tracking.selectBus(bus.busId),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(bus.busNumber, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(width: 8),
                          StatusBadge.fromStatus(bus.tripStatus),
                          const Spacer(),
                          AnimatedGpsIndicator(gpsStatus: bus.gpsStatus, size: 20),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('${bus.routeName} • Driver: ${bus.driverName}', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Occupancy: ${bus.boardedCount}/${bus.capacity}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
                          if (bus.etaPrediction != null)
                            Text(
                              'ETA ${bus.etaPrediction!.predictedEtaMinutes.toStringAsFixed(0)} min • ${(bus.etaPrediction!.delayProbability * 100).toStringAsFixed(0)}% delay risk',
                              style: const TextStyle(color: AppColors.cyan, fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
