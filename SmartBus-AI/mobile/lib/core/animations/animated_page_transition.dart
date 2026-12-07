import 'package:flutter/material.dart';
import 'animation_engine.dart';

/// Smooth fade + upward slide page transition route (200-450ms).
class AnimatedPageTransition<T> extends PageRouteBuilder<T> {
  AnimatedPageTransition({required Widget page, super.settings})
      : super(
          transitionDuration: AnimationEngine.standard,
          reverseTransitionDuration: AnimationEngine.quick,
          pageBuilder: (_, _, _) => page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (AnimationEngine.reduceMotion(context)) return child;
            final curved = CurvedAnimation(parent: animation, curve: AnimationEngine.springCurve);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
                child: child,
              ),
            );
          },
        );
}
