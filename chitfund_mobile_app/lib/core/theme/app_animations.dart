import 'package:flutter/material.dart';

/// Animation durations and curves matching frontend/src/index.css exactly.
class AppAnimations {
  AppAnimations._();

  // Curves matching cubic-bezier definitions in index.css
  static const Curve easeOutQuint = Cubic(0.16, 1.0, 0.3, 1.0); // scaleUp, confirmScale, menu-hover-lift
  static const Curve popSpring = Cubic(0.34, 1.56, 0.64, 1.0); // successPop

  // Durations
  static const Duration pageSlideIn = Duration(milliseconds: 200);
  static const Duration confirmScale = Duration(milliseconds: 240);
  static const Duration scaleUp = Duration(milliseconds: 350);
  static const Duration successPop = Duration(milliseconds: 350);
  static const Duration ribbonUntieDelay = Duration(milliseconds: 350);
  static const Duration ribbonUntieDuration = Duration(milliseconds: 700);
  static const Duration welcomeAutoDismiss = Duration(milliseconds: 4500);
  static const Duration toastDuration = Duration(milliseconds: 4500);
  static const Duration successGlow = Duration(milliseconds: 2000);

  // Ambient floating loops
  static const Duration floatGently = Duration(seconds: 7);
  static const Duration floatGentlyRev = Duration(seconds: 8);
  static const Duration driftSlow = Duration(seconds: 9);
  static const Duration driftSlowRev = Duration(milliseconds: 9500);
  static const Duration spinSlow = Duration(seconds: 20);
  static const Duration spinSlowBg = Duration(seconds: 34);
}
