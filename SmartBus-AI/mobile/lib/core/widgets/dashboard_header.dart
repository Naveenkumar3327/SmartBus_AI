import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/auth/auth_provider.dart';
import '../animations/animated_notification_badge.dart';
import '../animations/animation_engine.dart';
import '../constants/app_colors.dart';
import '../theme/theme_provider.dart';
import '../utils/formatters.dart';

/// Premium personalized dashboard header with greeting, date, avatar, theme switch, and notifications.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.title,
    required this.unreadCount,
    required this.onNotificationsTap,
    this.onMenuTap,
    this.isDemoMode = false,
  });

  final String title;
  final int unreadCount;
  final VoidCallback onNotificationsTap;
  final VoidCallback? onMenuTap;
  final bool isDemoMode;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final themeProvider = context.watch<ThemeProvider>();
    final name = user?.fullName ?? 'SmartBus User';

    return AnimationEngine.fadeSlideIn(
      context,
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
        child: Row(
          children: [
            if (onMenuTap != null)
              IconButton(
                onPressed: onMenuTap,
                icon: const Icon(Icons.menu_rounded),
                tooltip: 'Open Menu',
              ),
            CircleAvatar(
              radius: 21,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.2),
              child: Text(
                AppFormatters.initials(name),
                style: const TextStyle(color: AppColors.electricBlue, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${AppFormatters.greetingForHour()}, ${name.split(' ').first}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (isDemoMode) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
                          ),
                          child: const Text(
                            'DEMO',
                            style: TextStyle(color: AppColors.warning, fontSize: 9, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${AppFormatters.formattedToday()} • $title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: themeProvider.toggleTheme,
              tooltip: themeProvider.isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                child: Icon(
                  themeProvider.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  key: ValueKey(themeProvider.isDark),
                  size: 21,
                ),
              ),
            ),
            AnimatedNotificationBadge(unreadCount: unreadCount, onTap: onNotificationsTap),
          ],
        ),
      ),
    );
  }
}
