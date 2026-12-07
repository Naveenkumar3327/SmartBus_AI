import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/constants/app_colors.dart';
import 'auth_provider.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    (
      title: 'Live AI Fleet Telemetry',
      subtitle:
          'Track college and school buses in real time with Socket.IO telemetry, geofence alerts, and Scikit-learn ETA predictions.',
      asset: SmartBusRiveAsset.onboardingHero,
      badge: 'REAL-TIME TRACKING',
    ),
    (
      title: 'QR Boarding & Safety SOS',
      subtitle:
          'Instant digital boarding passes for students, camera QR verification for drivers, and one-tap emergency SOS dispatch.',
      asset: SmartBusRiveAsset.busRouteDrive,
      badge: 'SMART BOARDING',
    ),
    (
      title: '4 Role-Tailored Portals',
      subtitle:
          'Dedicated experiences for Fleet Administrators, Drivers, Parents, and Students — synced seamlessly with Flask & MySQL.',
      asset: SmartBusRiveAsset.smartbusLogo,
      badge: 'UNIFIED PLATFORM',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    } else {
      context.read<AuthProvider>().completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedGradientBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.directions_bus_filled_rounded, color: AppColors.electricBlue),
                        const SizedBox(width: 8),
                        Text('SmartBus AI', style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    TextButton(
                      onPressed: () => context.read<AuthProvider>().completeOnboarding(),
                      child: const Text('Skip'),
                    ),
                  ],
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _currentPage = i),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedGlassCard(
                            padding: const EdgeInsets.all(24),
                            child: RiveAnimationWidget(
                              asset: slide.asset,
                              width: 240,
                              height: 190,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.electricBlue.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              slide.badge,
                              style: const TextStyle(
                                color: AppColors.cyan,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            slide.title,
                            style: Theme.of(context).textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            slide.subtitle,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      );
                    },
                  ),
                ),
                SmoothPageIndicator(
                  controller: _pageController,
                  count: _slides.length,
                  effect: const ExpandingDotsEffect(
                    activeDotColor: AppColors.electricBlue,
                    dotColor: AppColors.darkSecondarySurface,
                    dotHeight: 8,
                    dotWidth: 8,
                    expansionFactor: 3,
                  ),
                ),
                const SizedBox(height: 22),
                AnimatedPrimaryButton(
                  label: _currentPage == _slides.length - 1 ? 'Get Started' : 'Continue',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: _next,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
