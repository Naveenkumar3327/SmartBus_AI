import 'package:flutter/material.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animated_success_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../data/repositories/auth_repository.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  late final TextEditingController _tokenCtrl = TextEditingController(text: widget.initialToken ?? '');
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _repo = AuthRepository();

  bool _loading = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_passCtrl.text.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }
    if (_passCtrl.text != _confirmCtrl.text) {
      setState(() => _error = 'Passwords do not match');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _repo.resetPassword(token: _tokenCtrl.text, password: _passCtrl.text);
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: AnimatedGradientBackground(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AnimatedGlassCard(
            child: _done
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AnimatedSuccessWidget(
                        title: 'Password Updated',
                        subtitle: 'You can now sign in with your new password.',
                      ),
                      const SizedBox(height: 16),
                      AnimatedPrimaryButton(
                        label: 'Back to Login',
                        onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _tokenCtrl,
                        decoration: const InputDecoration(labelText: 'Reset Token'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'New Password'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Confirm Password'),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(_error!, style: const TextStyle(color: AppColors.danger, fontSize: 12.5)),
                      ],
                      const SizedBox(height: 16),
                      AnimatedPrimaryButton(
                        label: 'Update Password',
                        icon: Icons.check_circle_outline_rounded,
                        isLoading: _loading,
                        onPressed: _submit,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
