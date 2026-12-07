import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/animated_success_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_spacing.dart';
import '../auth/auth_provider.dart';
import 'driver_provider.dart';

class DriverQrScannerScreen extends StatefulWidget {
  const DriverQrScannerScreen({super.key});

  @override
  State<DriverQrScannerScreen> createState() => _DriverQrScannerScreenState();
}

class _DriverQrScannerScreenState extends State<DriverQrScannerScreen> {
  final _manualCtrl = TextEditingController();
  final MobileScannerController _scannerCtrl = MobileScannerController();
  String _boardingStatus = 'boarded';
  bool _processing = false;
  String? _lastResult;
  bool _lastSuccess = false;

  @override
  void dispose() {
    _manualCtrl.dispose();
    _scannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyPayload(String raw) async {
    if (_processing || raw.trim().isEmpty) return;
    setState(() {
      _processing = true;
      _lastResult = null;
    });
    try {
      final demo = context.read<AuthProvider>().isDemoMode;
      final res = await context.read<DriverProvider>().verifyQr(
            raw.trim(),
            status: _boardingStatus,
            demoMode: demo,
          );
      setState(() {
        _lastSuccess = true;
        _lastResult = res['message']?.toString() ?? 'Boarding verified!';
        _manualCtrl.clear();
      });
    } catch (e) {
      setState(() {
        _lastSuccess = false;
        _lastResult = e.toString();
      });
    } finally {
      if (mounted) {
        await Future.delayed(const Duration(milliseconds: 900));
        if (mounted) setState(() => _processing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'boarded', label: Text('Verify Boarding'), icon: Icon(Icons.login_rounded)),
            ButtonSegment(value: 'alighted', label: Text('Verify Drop-off'), icon: Icon(Icons.logout_rounded)),
          ],
          selected: {_boardingStatus},
          onSelectionChanged: (v) => setState(() => _boardingStatus = v.first),
        ),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          padding: EdgeInsets.zero,
          child: SizedBox(
            height: 250,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: Stack(
                children: [
                  MobileScanner(
                    controller: _scannerCtrl,
                    onDetect: (capture) {
                      final code = capture.barcodes.firstOrNull?.rawValue;
                      if (code != null && code.isNotEmpty) {
                        _verifyPayload(code);
                      }
                    },
                    errorBuilder: (context, error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.camera_alt_outlined, size: 38, color: AppColors.cyan),
                            const SizedBox(height: 8),
                            Text(
                              'Camera scanner unavailable (${error.errorCode.name}). Use manual student code entry below.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: IconButton.filledTonal(
                      onPressed: () => _scannerCtrl.toggleTorch(),
                      icon: const Icon(Icons.flashlight_on_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Manual Token / Student ID Fallback', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              TextField(
                controller: _manualCtrl,
                decoration: const InputDecoration(
                  labelText: 'QR Token or Student Code (e.g. STU-001)',
                  prefixIcon: Icon(Icons.qr_code_2_rounded),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedPrimaryButton(
                label: 'Verify Passenger',
                icon: Icons.verified_user_rounded,
                isLoading: _processing,
                onPressed: () => _verifyPayload(_manualCtrl.text),
              ),
            ],
          ),
        ),
        if (_lastResult != null) ...[
          const SizedBox(height: 14),
          AnimatedGlassCard(
            glowColor: (_lastSuccess ? AppColors.success : AppColors.danger).withValues(alpha: 0.25),
            child: _lastSuccess
                ? AnimatedSuccessWidget(title: 'Boarding Verified', subtitle: _lastResult, size: 84)
                : Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppColors.danger),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_lastResult!, style: const TextStyle(color: AppColors.danger))),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}
