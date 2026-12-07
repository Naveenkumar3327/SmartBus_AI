import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_page_transition.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animation_engine.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../data/datasources/local_storage_service.dart';
import 'auth_provider.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _isPasswordFocused = false;
  bool _loginSuccess = false;

  @override
  void initState() {
    super.initState();
    _passwordFocus.addListener(() {
      if (mounted) {
        setState(() => _isPasswordFocused = _passwordFocus.hasFocus);
      }
    });
    LocalStorageService.instance.getSavedEmail().then((email) {
      if (email != null && email.isNotEmpty && mounted && _identifierCtrl.text.isEmpty) {
        _identifierCtrl.text = email;
      }
    });
  }

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await context.read<AuthProvider>().login(
          identifier: _identifierCtrl.text.trim(),
          password: _passwordCtrl.text,
        );
    if (ok && mounted) {
      setState(() => _loginSuccess = true);
    }
  }

  Future<void> _biometricQuickUnlock() async {
    final auth = context.read<AuthProvider>();
    final verified = await auth.authenticateWithBiometrics();
    if (!verified || !mounted) return;
    if (_identifierCtrl.text.isNotEmpty && _passwordCtrl.text.isNotEmpty) {
      await _submit();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Biometric verified. Enter credentials or pick a demo role to sign in.')),
      );
    }
  }

  void _fillDemoRole(String email, String password) {
    setState(() {
      _identifierCtrl.text = email;
      _passwordCtrl.text = password;
    });
  }

  void _openServerConfigDialog() {
    final auth = context.read<AuthProvider>();
    final urlCtrl = TextEditingController(text: ApiClient.instance.baseUrl);
    bool demoMode = auth.isDemoMode;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Backend & Demo Configuration'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: urlCtrl,
                decoration: const InputDecoration(
                  labelText: 'Flask Backend URL',
                  hintText: 'http://10.0.2.2:5000',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Use 10.0.2.2:5000 for Android Emulator, or your PC LAN IP (e.g. http://192.168.1.25:5000) on a physical phone.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: demoMode,
                title: const Text('Offline Demo Mode'),
                subtitle: const Text('Uses clearly labeled demo fixtures if Flask server is offline'),
                onChanged: (v) => setDialogState(() => demoMode = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                await auth.setServerUrl(urlCtrl.text);
                await auth.setDemoMode(demoMode);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      body: AnimatedGradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Hero(
                      tag: 'smartbus-logo',
                      child: Icon(Icons.directions_bus_filled_rounded, color: AppColors.electricBlue, size: 28),
                    ),
                    const SizedBox(width: 8),
                    Text('SmartBus AI', style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    IconButton(
                      onPressed: _openServerConfigDialog,
                      tooltip: 'Server URL & Demo Mode',
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
                if (auth.isDemoMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.science_rounded, color: AppColors.warning, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'OFFLINE DEMO MODE ACTIVE — Using local demonstration data.',
                              style: TextStyle(color: AppColors.warning, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Center(
                  child: RiveAnimationWidget(
                    asset: SmartBusRiveAsset.loginCharacter,
                    width: 170,
                    height: 130,
                    isPasswordHidden: _isPasswordFocused && _obscurePassword,
                    isAlert: _loginSuccess,
                  ),
                ),
                AnimationEngine.fadeSlideIn(
                  context,
                  AnimatedGlassCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Sign in to Portal', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Connected server: ${ApiClient.instance.baseUrl}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _identifierCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email or Username',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your email or username' : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordCtrl,
                            focusNode: _passwordFocus,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                AnimatedPageTransition(page: const ForgotPasswordScreen()),
                              ),
                              child: const Text('Forgot password?'),
                            ),
                          ),
                          if (auth.error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                auth.error!,
                                style: const TextStyle(color: AppColors.danger, fontSize: 12.5, fontWeight: FontWeight.w500),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          AnimatedPrimaryButton(
                            label: 'Sign In',
                            icon: Icons.login_rounded,
                            isLoading: auth.isBusy,
                            onPressed: _submit,
                          ),
                          if (auth.biometricEnabled) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _biometricQuickUnlock,
                              icon: const Icon(Icons.fingerprint_rounded),
                              label: const Text('Biometric Quick Sign-In'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AnimationEngine.fadeSlideIn(
                  context,
                  index: 1,
                  AnimatedGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Seeded Demo Accounts', style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _DemoRoleChip(
                              label: 'Admin',
                              color: AppColors.primaryBlue,
                              onTap: () => _fillDemoRole('admin@smartbus.edu', 'Admin@123'),
                            ),
                            _DemoRoleChip(
                              label: 'Driver',
                              color: AppColors.cyan,
                              onTap: () => _fillDemoRole('driver1@smartbus.edu', 'Driver@123'),
                            ),
                            _DemoRoleChip(
                              label: 'Parent',
                              color: AppColors.purple,
                              onTap: () => _fillDemoRole('parent1@smartbus.edu', 'Parent@123'),
                            ),
                            _DemoRoleChip(
                              label: 'Student',
                              color: AppColors.success,
                              onTap: () => _fillDemoRole('student1@smartbus.edu', 'Student@123'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('New Parent or Student? ', style: Theme.of(context).textTheme.bodyMedium),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        AnimatedPageTransition(page: const RegisterScreen()),
                      ),
                      child: const Text('Create Account'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoRoleChip extends StatelessWidget {
  const _DemoRoleChip({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: CircleAvatar(backgroundColor: color, radius: 6),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
      side: BorderSide(color: color.withValues(alpha: 0.4)),
      backgroundColor: color.withValues(alpha: 0.1),
    );
  }
}
