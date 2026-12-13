import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/app_container.dart';
import 'app/theme/theme_preference.dart';
import 'ui/screens/onboarding/onboarding_decision.dart';
import 'ui/screens/splash/startup_gate.dart';

/// Smart App Lock — application entry point.
///
/// Shows a loading screen while the existing startup steps run, then mounts
/// the real app only after its dependencies and initial route are ready.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(StartupGate(initialize: _initializeApp));
}

Future<Widget> _initializeApp() async {
  final AppContainer container = await AppContainer.create();
  // Phase 15 / M1: first launch (no PIN or pattern yet) starts onboarding.
  final bool onboarding = await shouldStartOnboarding(container.auth);
  // Settings module: saved appearance choice (failure -> System default).
  final AppThemePreference theme =
      await AppThemePreference.load(container.preferences);
  return SmartAppLockApp(
    container: container,
    startWithOnboarding: onboarding,
    initialThemePreference: theme,
  );
}
