import 'package:flutter/material.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_page_transition.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/constants/app_colors.dart';
import '../../data/repositories/auth_repository.dart';
import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _repo = AuthRepository();
  bool _loading = false;
  String? _statusMessage;
  String? _devToken;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReset() async {
    if (_emailCtrl.text.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _statusMessage = null;
    });
    try {
      final res = await _repo.forgotPassword(_emailCtrl.text);
      setState(() {
        _statusMessage = res['message']?.toString();
        _devToken = res['reset_token']?.toString();
      });
    } catch (e) {
      setState(() => _statusMessage = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: AnimatedGradientBackground(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AnimatedGlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Reset Account Access', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Enter your registered SmartBus email to generate a time-limited reset token.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedPrimaryButton(
                  label: 'Generate Reset Token',
                  icon: Icons.key_rounded,
                  isLoading: _loading,
                  onPressed: _sendReset,
                ),
                if (_statusMessage != null) ...[
                  const SizedBox(height: 14),
                  Text(_statusMessage!, style: const TextStyle(color: AppColors.cyan, fontSize: 13)),
                ],
                if (_devToken != null && _devToken!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SelectableText(
                    'Dev Reset Token: $_devToken',
                    style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    AnimatedPageTransition(page: ResetPasswordScreen(initialToken: _devToken)),
                  ),
                  icon: const Icon(Icons.lock_reset_rounded),
                  label: const Text('I have a reset token'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
