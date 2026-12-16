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
  // Decode the splash emblem up front so the very first Flutter frame can
  // paint the COMPLETE branded splash (overlaps engine boot and startup
  // initialization; adds no artificial delay).
  final Future<void> splashArtwork =
      _prewarmArtwork('assets/illustrations/shield_padlock_hero.png');
  runApp(StartupGate(initialize: () => _initializeApp(splashArtwork)));
}

Future<Widget> _initializeApp(Future<void> splashArtwork) async {
  // Decode the Welcome illustration up front so it overlaps the rest of the
  // startup work: the branded splash stays on screen while the artwork warms
  // the image cache, and the first onboarding frame never blocks on a decode.
  // This adds no artificial delay — it moves existing work into the window
  // the splash already covers.
  final Future<void> welcomeArtwork =
      _prewarmArtwork('assets/illustrations/welcome_isometric_phone.png');
  final AppContainer container = await AppContainer.create();
  // Phase 15 / M1: first launch (no PIN or pattern yet) starts onboarding.
  final bool onboarding = await shouldStartOnboarding(container.auth);
  // Appearance: saved user choice; missing/absent preference -> Dark (the
  // approved onboarding identity), regardless of the Android system theme.
  final AppThemePreference theme =
      await AppThemePreference.load(container.preferences);
  // Never hand off from the splash before every brand artwork is decoded,
  // so the emblem and the Welcome illustration are complete on first use.
  await Future.wait(<Future<void>>[welcomeArtwork, splashArtwork]);
  return SmartAppLockApp(
    container: container,
    startWithOnboarding: onboarding,
    initialThemePreference: theme,
  );
}

/// Loads [asset] into the global image cache ahead of first use. Completes
/// even when the asset fails to load, so a missing image can never stall
/// startup.
Future<void> _prewarmArtwork(String asset) async {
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
