import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../data/repositories/admin_repository.dart';
import '../auth/auth_provider.dart';
import 'admin_provider.dart';

class AdminAnalyticsScreen extends StatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  bool _training = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    final admin = context.read<AdminProvider>();
    await Future.wait([
      admin.loadOverview(demoMode: demo),
      admin.loadAiInsights(demoMode: demo),
    ]);
  }

  Future<void> _trainModel() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    if (demo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('[DEMO] RandomForest ETA & Delay models refreshed.')),
      );
      return;
    }
    setState(() => _training = true);
    try {
      final res = await AdminRepository().trainAiModel();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'AI model training complete.')),
        );
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _training = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final ov = admin.overview;
    final insights = admin.aiInsights;
    final meta = (insights['model_meta'] as Map?)?.cast<String, dynamic>() ?? {};
    final livePreds = (insights['live_predictions'] as List?)?.cast<Map<String, dynamic>>() ?? const [];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          // 1. Weekly Trips Bar Chart
          AnimationEngine.fadeSlideIn(
            context,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Weekly Trips (On-Time vs Delayed)', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 190,
                    child: BarChart(
                      BarChartData(
                        borderData: FlBorderData(show: false),
                        gridData: const FlGridData(show: true, drawVerticalLine: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                final labels = ov?.weeklyLabels ?? [];
                                if (idx < 0 || idx >= labels.length) return const SizedBox.shrink();
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(labels[idx].split(' ').first, style: const TextStyle(fontSize: 10)),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(ov?.weeklyLabels.length ?? 0, (i) {
                          final onTime = (ov!.weeklyOnTime[i]).toDouble();
                          final delayed = (ov.weeklyDelayed[i]).toDouble();
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(toY: onTime, color: AppColors.electricBlue, width: 10, borderRadius: BorderRadius.circular(4)),
                              BarChartRodData(toY: delayed, color: AppColors.warning, width: 10, borderRadius: BorderRadius.circular(4)),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Fleet Utilization & Attendance Summary Pie Chart
          AnimationEngine.fadeSlideIn(
            context,
            index: 1,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Fleet Utilization Breakdown', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 170,
                    child: Row(
                      children: [
                        Expanded(
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 3,
                              centerSpaceRadius: 36,
                              sections: [
                                PieChartSectionData(
                                  value: (ov?.stats.activeBuses ?? 1).toDouble().clamp(0.5, 999),
                                  color: AppColors.success,
                                  title: '${ov?.stats.activeBuses ?? 0}',
                                  radius: 42,
                                  titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                                PieChartSectionData(
                                  value: (ov?.stats.idleBuses ?? 1).toDouble().clamp(0.5, 999),
                                  color: AppColors.electricBlue,
                                  title: '${ov?.stats.idleBuses ?? 0}',
                                  radius: 42,
                                  titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                                PieChartSectionData(
                                  value: (ov?.stats.maintenanceBuses ?? 0).toDouble().clamp(0.2, 999),
                                  color: AppColors.warning,
                                  title: '${ov?.stats.maintenanceBuses ?? 0}',
                                  radius: 42,
                                  titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            _LegendRow(color: AppColors.success, label: 'Active On Route'),
                            SizedBox(height: 8),
                            _LegendRow(color: AppColors.electricBlue, label: 'Idle Standby'),
                            SizedBox(height: 8),
                            _LegendRow(color: AppColors.warning, label: 'Maintenance'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. Route Performance & Bus Occupancy Line/Bar
          AnimationEngine.fadeSlideIn(
            context,
            index: 2,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Route Performance & Delay Rate', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  if ((ov?.routePerf ?? []).isEmpty)
                    const Text('No historical route performance records yet.')
                  else
                    for (final rp in ov!.routePerf)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text('${rp['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                                Text(
                                  '${rp['avg_duration']}m avg • ${rp['delay_rate']}% delay',
                                  style: const TextStyle(color: AppColors.cyan, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: (1.0 - ((rp['delay_rate'] as num?)?.toDouble() ?? 0) / 100.0).clamp(0.1, 1.0),
                              backgroundColor: AppColors.darkSecondarySurface,
                              color: AppColors.success,
                              minHeight: 7,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Scikit-learn AI Model Card
          AnimationEngine.fadeSlideIn(
            context,
            index: 3,
            AnimatedGlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, color: AppColors.cyan),
                      const SizedBox(width: 8),
                      Expanded(child: Text('AI ETA & Delay Predictor', style: Theme.of(context).textTheme.titleMedium)),
                      Chip(
                        label: Text(meta['is_trained'] == true ? 'ML TRAINED' : 'BASELINE'),
                        backgroundColor: (meta['is_trained'] == true ? AppColors.success : AppColors.warning).withValues(alpha: 0.16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Historical samples: ${insights['sample_count'] ?? 0} • Model version: ${meta['model_version'] ?? 'untrained'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  for (final pred in livePreds.take(4))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${pred['bus_number']} • ${pred['route_name'] ?? ''}'),
                      subtitle: Text(
                        'Delay prob: ${(((pred['delay_probability'] as num?) ?? 0) * 100).toStringAsFixed(0)}%',
                      ),
                      trailing: Text(
                        '${((pred['predicted_eta_minutes'] as num?) ?? 0).toStringAsFixed(1)} min',
                        style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700),
                      ),
                    ),
                  const SizedBox(height: 10),
                  AnimatedPrimaryButton(
                    label: 'Retrain AI Models',
                    icon: Icons.model_training_rounded,
                    isLoading: _training,
                    onPressed: _trainModel,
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

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
