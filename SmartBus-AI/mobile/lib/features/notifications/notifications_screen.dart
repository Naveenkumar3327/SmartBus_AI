import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/animations/shimmer_loading_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/error_retry_view.dart';
import '../../data/repositories/tracking_repository.dart';
import '../auth/auth_provider.dart';
import 'notifications_provider.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final demo = context.read<AuthProvider>().isDemoMode;
      context.read<NotificationsProvider>().load(demoMode: demo);
    });
  }

  Future<void> _sendSos() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    final ctrl = TextEditingController(text: 'Immediate assistance needed on transit route.');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trigger Emergency SOS'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Alert Details'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Dispatch SOS'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await TrackingRepository().triggerSos(message: ctrl.text, demoMode: demo);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Emergency SOS transmitted to fleet administration.')),
        );
        context.read<NotificationsProvider>().load(demoMode: demo);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<NotificationsProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;

    return RefreshIndicator(
      onRefresh: () => prov.load(demoMode: demo),
      child: ListView(
        padding: AppSpacing.pagePadding,
        children: [
          Row(
            children: [
              RiveAnimationWidget(
                asset: SmartBusRiveAsset.notificationBell,
                width: 44,
                height: 44,
                isAlert: prov.unreadCount > 0,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Alerts & Notifications', style: Theme.of(context).textTheme.titleLarge),
                    Text('${prov.unreadCount} unread updates', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (prov.unreadCount > 0)
                TextButton(
                  onPressed: () => prov.markAllRead(demoMode: demo),
                  child: const Text('Mark all read'),
                ),
              IconButton(
                onPressed: _sendSos,
                tooltip: 'Trigger Emergency SOS',
                icon: const Icon(Icons.sos_rounded, color: AppColors.danger),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in [
                  ('all', 'All'),
                  ('bus_started', 'Started'),
                  ('bus_approaching', 'Approaching'),
                  ('bus_arrived', 'Arrived'),
                  ('emergency_alert', 'SOS'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.$2),
                      selected: prov.filterType == f.$1,
                      onSelected: (_) => prov.load(filterType: f.$1, demoMode: demo),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (prov.isLoading && prov.items.isEmpty)
            const ShimmerLoadingWidget(itemCount: 4, cardHeight: 84)
          else if (prov.error != null && prov.items.isEmpty)
            ErrorRetryView(message: prov.error!, onRetry: () => prov.load(demoMode: demo))
          else if (prov.items.isEmpty)
            const AnimatedEmptyState(
              title: 'All Caught Up',
              subtitle: 'No alerts or bus notifications match the selected filter.',
            )
          else
            ...List.generate(prov.items.length, (i) {
              final n = prov.items[i];
              final color = switch (n.severity) {
                'danger' => AppColors.danger,
                'warning' => AppColors.warning,
                'success' => AppColors.success,
                _ => AppColors.electricBlue,
              };
              return AnimationEngine.fadeSlideIn(
                context,
                index: i,
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Slidable(
                    endActionPane: ActionPane(
                      motion: const DrawerMotion(),
                      children: [
                        SlidableAction(
                          onPressed: (_) => prov.markRead(n.id, demoMode: demo),
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: Colors.white,
                          icon: Icons.done_rounded,
                          label: 'Read',
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ],
                    ),
                    child: AnimatedGlassCard(
                      padding: const EdgeInsets.all(14),
                      glowColor: n.isRead ? null : color.withValues(alpha: 0.2),
                      onTap: n.isRead ? null : () => prov.markRead(n.id, demoMode: demo),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              n.severity == 'danger'
                                  ? Icons.warning_amber_rounded
                                  : Icons.notifications_active_outlined,
                              color: color,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        n.title,
                                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                              color: Theme.of(context).colorScheme.onSurface,
                                              fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                    if (!n.isRead)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(n.message, style: Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 6),
                                Text(
                                  AppFormatters.formatIsoDateTime(n.createdAt),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
