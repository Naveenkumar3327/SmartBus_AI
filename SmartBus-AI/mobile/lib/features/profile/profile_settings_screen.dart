import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/theme_provider.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../auth/auth_provider.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  void _editProfileDialog() {
    final auth = context.read<AuthProvider>();
    final nameCtrl = TextEditingController(text: auth.user?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: auth.user?.phone ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
            const SizedBox(height: 12),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await auth.updateProfile({'full_name': nameCtrl.text, 'phone': phoneCtrl.text});
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated.')));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _changePasswordDialog() {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: curCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Current Password')),
            const SizedBox(height: 12),
            TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New Password (min 8 chars)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await AuthRepository().changePassword(currentPassword: curCtrl.text, newPassword: newCtrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed securely.')));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _notificationPrefsDialog() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    final repo = NotificationRepository();
    Map<String, bool> prefs = {};
    try {
      final raw = await repo.fetchPreferences(demoMode: demo);
      prefs = raw.map((k, v) => MapEntry(k, v == true));
    } catch (_) {
      prefs = {'bus_started': true, 'bus_approaching': true, 'bus_arrived': true, 'bus_delayed': true, 'emergency_alert': true};
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Alert Preferences'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: prefs.keys
                  .map(
                    (k) => SwitchListTile.adaptive(
                      value: prefs[k] ?? true,
                      title: Text(k.replaceAll('_', ' ').toUpperCase(), style: const TextStyle(fontSize: 12.5)),
                      onChanged: (v) => setS(() => prefs[k] = v),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                await repo.savePreferences(prefs, demoMode: demo);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _serverConfigDialog() {
    final auth = context.read<AuthProvider>();
    final ctrl = TextEditingController(text: ApiClient.instance.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server Endpoint'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Flask Base URL')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await auth.setServerUrl(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = context.watch<ThemeProvider>();
    final user = auth.user;

    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        AnimatedGlassCard(
          gradient: AppColors.heroGradient,
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                child: Text(
                  AppFormatters.initials(user?.fullName),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName ?? 'SmartBus User',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Text(user?.email ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        (user?.role ?? 'student').toUpperCase(),
                        style: const TextStyle(color: AppColors.cyan, fontSize: 10.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _editProfileDialog,
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedGlassCard(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          child: Column(
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark Navy Theme'),
                subtitle: const Text('Toggle between Dark Navy and Light Mode'),
                value: theme.isDark,
                onChanged: (_) => theme.toggleTheme(),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.motion_photos_off_outlined),
                title: const Text('Reduced Motion'),
                subtitle: const Text('Minimize decorative animations'),
                value: theme.reducedMotionOverride,
                onChanged: theme.setReducedMotionOverride,
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.fingerprint_rounded),
                title: const Text('Biometric Lock'),
                subtitle: const Text('Require device biometrics for quick unlock'),
                value: auth.biometricEnabled,
                onChanged: auth.setBiometricEnabled,
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.science_outlined),
                title: const Text('Offline Demo Mode'),
                subtitle: const Text('Use local demo fixtures when backend is offline'),
                value: auth.isDemoMode,
                onChanged: auth.setDemoMode,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Notification Preferences'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _notificationPrefsDialog,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.lock_reset_rounded),
                title: const Text('Change Password'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _changePasswordDialog,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('Backend Server URL'),
                subtitle: Text(ApiClient.instance.baseUrl),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _serverConfigDialog,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AnimatedPrimaryButton(
          label: 'Sign Out',
          icon: Icons.logout_rounded,
          gradient: AppColors.dangerGradient,
          onPressed: auth.logout,
        ),
      ],
    );
  }
}
