import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rive/rive.dart' as rive;
import '../constants/app_colors.dart';
import 'animation_engine.dart';

enum SmartBusRiveAsset {
  smartbusLogo('assets/rive/smartbus_logo.riv'),
  busRouteDrive('assets/rive/bus_route_drive.riv'),
  onboardingHero('assets/rive/onboarding_hero.riv'),
  loginCharacter('assets/rive/login_character.riv'),
  gpsPulse('assets/rive/gps_pulse.riv'),
  loadingBus('assets/rive/loading_bus.riv'),
  successCheck('assets/rive/success_check.riv'),
  emptyState('assets/rive/empty_state.riv'),
  notificationBell('assets/rive/notification_bell.riv');

  const SmartBusRiveAsset(this.assetPath);
  final String assetPath;
}

/// Renders verified `.riv` files via the Rive Flutter runtime (`RiveWidgetBuilder`)
/// when exported `.riv` binaries exist in `assets/rive/`, and falls back smoothly
/// to interactive CustomPainter vector animations matching each Rive artboard & state machine.
class RiveAnimationWidget extends StatefulWidget {
  const RiveAnimationWidget({
    super.key,
    required this.asset,
    this.width = 120,
    this.height = 120,
    this.fit = BoxFit.contain,
    this.isActive = true,
    this.isAlert = false,
    this.isPasswordHidden = false,
    this.progress = 0.0,
    this.artboardName,
    this.stateMachineName,
  });

  final SmartBusRiveAsset asset;
  final double width;
  final double height;
  final BoxFit fit;
  final bool isActive;
  final bool isAlert;
  final bool isPasswordHidden;
  final double progress;
  final String? artboardName;
  final String? stateMachineName;

  @override
  State<RiveAnimationWidget> createState() => _RiveAnimationWidgetState();
}

class _RiveAnimationWidgetState extends State<RiveAnimationWidget> with SingleTickerProviderStateMixin {
  bool _hasRivBinary = false;
  bool _checkedAsset = false;
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _durationForAsset(widget.asset),
    );
    _checkRivAsset();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationPlayback();
  }

  @override
  void didUpdateWidget(covariant RiveAnimationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) {
      _checkedAsset = false;
      _hasRivBinary = false;
      _controller.duration = _durationForAsset(widget.asset);
      _checkRivAsset();
    }
    _syncAnimationPlayback();
  }

  void _syncAnimationPlayback() {
    if (AnimationEngine.reduceMotion(context) || !widget.isActive) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  Duration _durationForAsset(SmartBusRiveAsset asset) {
    return switch (asset) {
      SmartBusRiveAsset.busRouteDrive => const Duration(milliseconds: 3200),
      SmartBusRiveAsset.gpsPulse => const Duration(milliseconds: 1800),
      SmartBusRiveAsset.loadingBus => const Duration(milliseconds: 1400),
      SmartBusRiveAsset.notificationBell => const Duration(milliseconds: 1600),
      _ => const Duration(milliseconds: 2600),
    };
  }

  Future<void> _checkRivAsset() async {
    try {
      await rootBundle.load(widget.asset.assetPath);
      if (mounted) {
        setState(() {
          _hasRivBinary = true;
          _checkedAsset = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasRivBinary = false;
          _checkedAsset = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checkedAsset && _hasRivBinary) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: rive.RiveWidgetBuilder(
          fileLoader: rive.FileLoader.fromAsset(widget.asset.assetPath, riveFactory: rive.Factory.rive),
          artboardSelector: widget.artboardName != null
              ? rive.ArtboardSelector.byName(widget.artboardName!)
              : const rive.ArtboardDefault(),
          stateMachineSelector: widget.stateMachineName != null
              ? rive.StateMachineSelector.byName(widget.stateMachineName!)
              : const rive.StateMachineDefault(),
          builder: (context, state) {
            return switch (state) {
              rive.RiveLoading() => _buildFallbackPainter(),
              rive.RiveFailed() => _buildFallbackPainter(),
              rive.RiveLoaded() => rive.RiveWidget(controller: state.controller),
            };
          },
        ),
      );
    }
    return RepaintBoundary(child: _buildFallbackPainter());
  }

  Widget _buildFallbackPainter() {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _RiveFallbackPainter(
              asset: widget.asset,
              t: _controller.value,
              isActive: widget.isActive,
              isAlert: widget.isAlert,
              isPasswordHidden: widget.isPasswordHidden,
              progress: widget.progress,
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
          );
        },
      ),
    );
  }
}

class _RiveFallbackPainter extends CustomPainter {
  _RiveFallbackPainter({
    required this.asset,
    required this.t,
    required this.isActive,
    required this.isAlert,
    required this.isPasswordHidden,
    required this.progress,
    required this.isDark,
  });

  final SmartBusRiveAsset asset;
  final double t;
  final bool isActive;
  final bool isAlert;
  final bool isPasswordHidden;
  final double progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    switch (asset) {
      case SmartBusRiveAsset.smartbusLogo:
        _paintLogo(canvas, size);
      case SmartBusRiveAsset.busRouteDrive:
        _paintBusDrive(canvas, size);
      case SmartBusRiveAsset.onboardingHero:
        _paintOnboardingHero(canvas, size);
      case SmartBusRiveAsset.loginCharacter:
        _paintLoginBot(canvas, size);
      case SmartBusRiveAsset.gpsPulse:
        _paintGpsPulse(canvas, size);
      case SmartBusRiveAsset.loadingBus:
        _paintLoadingBus(canvas, size);
      case SmartBusRiveAsset.successCheck:
        _paintSuccessCheck(canvas, size);
      case SmartBusRiveAsset.emptyState:
        _paintEmptyState(canvas, size);
      case SmartBusRiveAsset.notificationBell:
        _paintNotificationBell(canvas, size);
    }
  }

  void _paintLogo(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.42;
    final pulse = 0.92 + 0.12 * math.sin(t * math.pi * 2);

    canvas.drawCircle(
      c,
      r * pulse,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.cyan.withValues(alpha: 0.45),
    );
    canvas.drawCircle(
      c,
      r * 0.82,
      Paint()..color = AppColors.primaryBlue.withValues(alpha: 0.16),
    );

    final floatDy = math.sin(t * math.pi * 2) * 3.0;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c.translate(0, floatDy), width: r * 1.15, height: r * 0.96),
      Radius.circular(r * 0.24),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.electricBlue, AppColors.royalBlue],
        ).createShader(bodyRect.outerRect),
    );
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.45),
    );

    // Windshield
    final glassRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c.translate(0, floatDy - r * 0.1), width: r * 0.86, height: r * 0.42),
      Radius.circular(r * 0.12),
    );
    canvas.drawRRect(glassRect, Paint()..color = AppColors.darkBackground);

    // AI Beacon dot
    canvas.drawCircle(
      c.translate(0, floatDy - r * 0.1),
      r * 0.08 * (0.85 + 0.35 * math.sin(t * math.pi * 2)),
      Paint()..color = AppColors.success,
    );

    // Headlights
    final lampPaint = Paint()..color = AppColors.warning;
    canvas.drawCircle(c.translate(-r * 0.34, floatDy + r * 0.26), r * 0.09, lampPaint);
    canvas.drawCircle(c.translate(r * 0.34, floatDy + r * 0.26), r * 0.09, lampPaint);
  }

  void _paintBusDrive(Canvas canvas, Size size) {
    final yRoad = size.height * 0.78;
    final left = size.width * 0.08;
    final right = size.width * 0.92;

    // Road line
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(left, yRoad - 3, right, yRoad + 3), const Radius.circular(3)),
      Paint()
        ..shader = LinearGradient(
          colors: [AppColors.primaryBlue, isAlert ? AppColors.warning : AppColors.cyan],
        ).createShader(Rect.fromLTRB(left, yRoad - 3, right, yRoad + 3)),
    );

    // Stops
    canvas.drawCircle(Offset(left, yRoad), 6, Paint()..color = AppColors.success);
    canvas.drawCircle(Offset(size.width * 0.5, yRoad), 5, Paint()..color = AppColors.electricBlue);
    canvas.drawCircle(Offset(right, yRoad), 7, Paint()..color = AppColors.warning);

    // Moving bus
    final cycle = (t < 0.8) ? (t / 0.8) : (1.0 - (t - 0.8) / 0.2);
    final busX = left + (right - left - 68) * cycle + 34;
    final bounce = math.sin(t * math.pi * 8) * 1.5;
    final busRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(busX, yRoad - 24 + bounce), width: 68, height: 28),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      busRect,
      Paint()
        ..shader = LinearGradient(
          colors: isAlert
              ? [AppColors.warning, AppColors.danger]
              : [AppColors.electricBlue, AppColors.royalBlue],
        ).createShader(busRect.outerRect),
    );
    // Windows
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(busX + 2, yRoad - 28 + bounce), width: 46, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = AppColors.darkBackground,
    );
    // Wheels
    final wheelPaint = Paint()..color = const Color(0xFF0F172A);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = AppColors.cyan;
    for (final dx in [-18.0, 18.0]) {
      final wc = Offset(busX + dx, yRoad - 9 + bounce);
      canvas.drawCircle(wc, 6.5, wheelPaint);
      canvas.drawCircle(wc, 6.5, rimPaint);
    }
  }

  void _paintOnboardingHero(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.4;
    final scale = 0.94 + 0.08 * math.sin(t * math.pi * 2);

    canvas.drawCircle(
      c,
      r * scale,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.primaryBlue.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.cyan.withValues(alpha: 0.45),
    );

    final angle = t * math.pi * 2;
    final sat = Offset(c.dx + math.cos(angle) * r * 0.72, c.dy + math.sin(angle) * r * 0.72);
    canvas.drawCircle(sat, 8, Paint()..color = AppColors.success);
    canvas.drawCircle(sat, 14, Paint()..color = AppColors.success.withValues(alpha: 0.22));

    _paintLogo(canvas, size * 0.72);
  }

  void _paintLoginBot(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final floatY = math.sin(t * math.pi * 2) * 4;
    final head = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c.translate(0, floatY + 6), width: 108, height: 76),
      const Radius.circular(24),
    );
    canvas.drawRRect(
      head,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF111B30)],
        ).createShader(head.outerRect),
    );
    canvas.drawRRect(
      head,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = isAlert ? AppColors.success : AppColors.electricBlue,
    );

    final visor = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c.translate(0, floatY + 4), width: 82, height: 38),
      const Radius.circular(13),
    );
    canvas.drawRRect(visor, Paint()..color = AppColors.darkBackground);

    // Eyes react to password focus or blink
    final blink = (t > 0.42 && t < 0.48) ? 0.15 : 1.0;
    final eyeHeight = isPasswordHidden ? 3.0 : 14.0 * blink;
    final eyeColor = isAlert ? AppColors.success : AppColors.cyan;
    for (final dx in [-18.0, 18.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(dx, floatY + 4), width: 14, height: eyeHeight),
          const Radius.circular(6),
        ),
        Paint()..color = eyeColor,
      );
    }

    // Antenna
    canvas.drawLine(
      c.translate(0, floatY - 32),
      c.translate(0, floatY - 46),
      Paint()
        ..strokeWidth = 3
        ..color = AppColors.electricBlue,
    );
    canvas.drawCircle(
      c.translate(0, floatY - 48),
      6,
      Paint()..color = isAlert ? AppColors.success : AppColors.cyan,
    );
  }

  void _paintGpsPulse(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.45;
    final color = isAlert
        ? AppColors.warning
        : isActive
            ? AppColors.success
            : AppColors.darkSecondaryText;
    if (isActive) {
      final waveRadius = r * (0.35 + 0.65 * t);
      final alpha = (1.0 - t).clamp(0.0, 1.0) * 0.55;
      canvas.drawCircle(c, waveRadius, Paint()..color = color.withValues(alpha: alpha));
    }
    canvas.drawCircle(c, r * 0.34, Paint()..color = color);
    canvas.drawCircle(
      c,
      r * 0.34,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  void _paintLoadingBus(Canvas canvas, Size size) {
    final y = size.height * 0.68;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(size.width * 0.1, y, size.width * 0.9, y + 5),
        const Radius.circular(3),
      ),
      Paint()..color = AppColors.electricBlue.withValues(alpha: 0.25),
    );
    final x = size.width * (0.2 + 0.6 * (0.5 - 0.5 * math.cos(t * math.pi * 2)));
    final bounce = math.sin(t * math.pi * 4).abs() * -4;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y - 16 + bounce), width: 48, height: 24),
        const Radius.circular(7),
      ),
      Paint()..color = AppColors.electricBlue,
    );
  }

  void _paintSuccessCheck(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.36;
    final halo = 1.0 + 0.16 * math.sin(t * math.pi * 2);
    canvas.drawCircle(c, r * halo * 1.18, Paint()..color = AppColors.success.withValues(alpha: 0.22));
    canvas.drawCircle(c, r, Paint()..color = AppColors.success);
    final path = Path()
      ..moveTo(c.dx - r * 0.38, c.dy + r * 0.04)
      ..lineTo(c.dx - r * 0.1, c.dy + r * 0.32)
      ..lineTo(c.dx + r * 0.42, c.dy - r * 0.26);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  void _paintEmptyState(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.38;
    final dy = math.sin(t * math.pi * 2) * 5;
    canvas.drawCircle(
      c,
      r * 1.05,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.electricBlue.withValues(alpha: 0.28),
    );
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c.translate(0, dy), width: r * 1.2, height: r * 0.85),
      const Radius.circular(14),
    );
    canvas.drawRRect(card, Paint()..color = isDark ? AppColors.darkSecondarySurface : AppColors.lightSecondarySurface);
    canvas.drawRRect(
      card,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.cyan.withValues(alpha: 0.65),
    );
    canvas.drawCircle(c.translate(0, dy), 8, Paint()..color = AppColors.electricBlue);
  }

  void _paintNotificationBell(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final angle = isAlert ? math.sin(t * math.pi * 4) * 0.14 : 0.0;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final bell = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: size.width * 0.44, height: size.height * 0.46),
      const Radius.circular(12),
    );
    canvas.drawRRect(bell, Paint()..color = AppColors.electricBlue);
    canvas.restore();
    if (isAlert) {
      canvas.drawCircle(
        Offset(c.dx + size.width * 0.18, c.dy - size.height * 0.18),
        6 + 1.5 * math.sin(t * math.pi * 2),
        Paint()..color = AppColors.danger,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RiveFallbackPainter old) =>
      old.t != t ||
      old.isActive != isActive ||
      old.isAlert != isAlert ||
      old.isPasswordHidden != isPasswordHidden ||
      old.isDark != isDark ||
      old.asset != asset;
}
