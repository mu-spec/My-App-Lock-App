import 'package:flutter/material.dart';

/// Centralized onboarding typography (Phase 2.3A design targets).
///
/// Role sizes are logical Flutter font sizes at text scale 1; MediaQuery
/// text scaling applies on top, so 2× accessibility scaling is preserved.
/// The font family is inherited from the ambient theme (approved Roboto) —
/// these styles never set `fontFamily`.
///
/// Scope: onboarding only. Welcome/Splash typography and operational
/// authentication screens do not use this class.
abstract final class OnboardingType {
  static TextStyle _t(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle();

  /// Main screen heading — 26–28sp / 700 / 1.20–1.25.
  static TextStyle mainHeading(BuildContext context) => _t(context).copyWith(
        fontSize: 27,
        fontWeight: FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.3,
      );

  /// Navigation title and screen sub-titles — 20sp / 600 / 1.25.
  static TextStyle navTitle(BuildContext context) => _t(context).copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.25,
      );

  /// Section heading — 17–18sp / 600 / 1.30.
  static TextStyle sectionHeading(BuildContext context) => _t(context).copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
      );

  /// Card / option title — 16–17sp / 600 / 1.30.
  static TextStyle cardTitle(BuildContext context) => _t(context).copyWith(
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
      );

  /// Body description — 14–16sp / 400 / 1.40–1.50.
  static TextStyle body(BuildContext context) => _t(context).copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
      );

  /// Secondary description — 13–14sp / 400 / 1.40.
  static TextStyle bodySecondary(BuildContext context) => _t(context).copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
      );

  /// Primary button label — 15–16sp / 600 / 1.25.
  static TextStyle primaryButton(BuildContext context) => _t(context).copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.2,
      );

  /// Secondary action label — 14–15sp / 600 / 1.30.
  static TextStyle secondaryButton(BuildContext context) =>
      _t(context).copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 0.2,
      );

  /// Progress label (uppercase eyebrow) — 11–12sp / 600 / 1.30.
  static TextStyle progressLabel(BuildContext context) => _t(context).copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 1.0,
      );

  /// Status badge — 12–13sp / 500–600 / 1.25.
  static TextStyle badge(BuildContext context) => _t(context).copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.6,
      );

  /// Validation / message text — 13–14sp / 500 / 1.40.
  static TextStyle validation(BuildContext context) => _t(context).copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        height: 1.4,
      );

  /// Keypad digits — 28–30sp / 500 / 1.15.
  static TextStyle keypadDigit(BuildContext context) => _t(context).copyWith(
        fontSize: 29,
        fontWeight: FontWeight.w500,
        height: 1.15,
      );

  /// Selection count / small emphasis — 13–14sp / 500–600 / 1.30.
  static TextStyle countLabel(BuildContext context) => _t(context).copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.3,
      );
}
