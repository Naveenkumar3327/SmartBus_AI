import 'package:animated_bottom_navigation_bar/animated_bottom_navigation_bar.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class NavTabItem {
  const NavTabItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

/// Role-based animated bottom navigation bar with active indicator and labels.
class AnimatedBottomNavigation extends StatelessWidget {
  const AnimatedBottomNavigation({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.unreadBadgeIndex,
    this.unreadCount = 0,
  });

  final List<NavTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int? unreadBadgeIndex;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkNavigation : AppColors.lightNavigation;
    final inactiveColor = isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          top: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: AnimatedBottomNavigationBar.builder(
        itemCount: items.length,
        activeIndex: currentIndex,
        gapLocation: GapLocation.none,
        notchSmoothness: NotchSmoothness.softEdge,
        leftCornerRadius: 20,
        rightCornerRadius: 20,
        height: 66,
        backgroundColor: bgColor,
        splashColor: AppColors.primaryBlue.withValues(alpha: 0.18),
        onTap: onTap,
        tabBuilder: (int index, bool isActive) {
          final item = items[index];
          final color = isActive ? AppColors.electricBlue : inactiveColor;
          final showBadge = unreadBadgeIndex == index && unreadCount > 0;
          return Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedScale(
                    scale: isActive ? 1.12 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(item.icon, size: 22, color: color),
                  ),
                  if (showBadge)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
