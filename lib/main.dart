import 'dart:async';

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
  // Decode the Welcome illustration up front so it overlaps the rest of the
  // startup work: the branded splash stays on screen while the artwork warms
  // the image cache, and the first onboarding frame never blocks on a decode.
  // This adds no artificial delay — it moves existing work into the window
  // the splash already covers.
  final Future<void> welcomeArtwork = _prewarmWelcomeArtwork();
  final AppContainer container = await AppContainer.create();
  // Phase 15 / M1: first launch (no PIN or pattern yet) starts onboarding.
  final bool onboarding = await shouldStartOnboarding(container.auth);
  // Settings module: saved appearance choice (failure -> System default).
  final AppThemePreference theme =
      await AppThemePreference.load(container.preferences);
  await welcomeArtwork;
  return SmartAppLockApp(
    container: container,
    startWithOnboarding: onboarding,
    initialThemePreference: theme,
  );
}

/// Loads the Welcome illustration into the global image cache ahead of the
/// first onboarding frame. Completes even when the asset fails to load, so a
/// missing image can never stall startup.
Future<void> _prewarmWelcomeArtwork() async {
  const String asset = 'assets/illustrations/welcome_isometric_phone.png';
  final ImageStream stream =
      AssetImage(asset).resolve(ImageConfiguration.empty);
  final Completer<void> loaded = Completer<void>();
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (ImageInfo info, bool synchronousCall) {
      if (!loaded.isCompleted) {
        loaded.complete();
      }
    },
    onError: (Object error, StackTrace? stackTrace) {
      if (!loaded.isCompleted) {
        loaded.complete();
      }
    },
  );
  stream.addListener(listener);
  try {
    await loaded.future;
  } finally {
    stream.removeListener(listener);
  }
}
