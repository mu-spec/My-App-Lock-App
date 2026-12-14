import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/ui/screens/splash/startup_gate.dart';
import 'package:smart_app_lock/app/app.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/services/impl/static_watcher_service.dart';
import 'package:smart_app_lock/protection/impl/default_access_controller.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_unlock_screen.dart';

void main() {
  testWidgets(
      'splash remains until real startup completes and initializes once',
      (tester) async {
    final ready = Completer<Widget>();
    int calls = 0;
    await tester.pumpWidget(StartupGate(initialize: () {
      calls++;
      return ready.future;
    }));
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const Key('splash_title')), findsOneWidget);
    expect(find.text('Your Privacy. Protected.'), findsOneWidget);
    final Image logo = tester.widget<Image>(find.byType(Image));
    // Phase 1: the approved premium 3D emblem artwork is the single brand
    // image of the splash (same exact-asset pin, new approved artwork).
    expect((logo.image as ExactAssetImage).assetName,
        'assets/illustrations/shield_padlock_hero.png');
    expect(find.byKey(const Key('splash_loading')), findsOneWidget);
    expect(
        tester
            .widget<LinearProgressIndicator>(
                find.byKey(const Key('splash_loading')))
            .value,
        isNull);
    expect(find.text('App ready'), findsNothing);
    expect(calls, 1);
    ready.complete(const MaterialApp(home: Scaffold(body: Text('App ready'))));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('App ready'), findsOneWidget);
    expect(find.byKey(const Key('splash_loading')), findsNothing);
    expect(calls, 1);
  });

  testWidgets('startup error fails closed without mounting the app',
      (tester) async {
    final ready = Completer<Widget>();
    await tester.pumpWidget(StartupGate(initialize: () => ready.future));
    ready.completeError(StateError('private details'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Unable to start'), findsOneWidget);
    expect(find.text('Please close and reopen the app.'), findsOneWidget);
    expect(find.textContaining('private details'), findsNothing);
    expect(find.byKey(const Key('splash_loading')), findsNothing);
    expect(find.text('App ready'), findsNothing);
  });

  testWidgets('synchronous initialization failure also fails closed',
      (tester) async {
    await tester
        .pumpWidget(StartupGate(initialize: () => throw StateError('startup')));
    await tester.pump();
    expect(find.text('Unable to start'), findsOneWidget);
  });

  testWidgets('completed gate mounts the real onboarding route',
      (tester) async {
    final container = AppContainer.inMemory();
    final ready = Completer<Widget>();
    await tester.pumpWidget(StartupGate(initialize: () => ready.future));
    expect(find.byType(OnboardingScreen), findsNothing);
    ready.complete(
        SmartAppLockApp(container: container, startWithOnboarding: true));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byKey(const Key('splash_loading')), findsNothing);
  });

  testWidgets('pending native challenge is presented after splash (simulated)',
      (tester) async {
    final container =
        AppContainer.inMemory(accessibilityEnabled: true, overlayGranted: true);
    expect((await container.auth.enrollPin('2468')).isSuccess, isTrue);
    expect(
        (await container.protectedApps.add(ProtectedApp(
          packageName: 'com.example.private',
          label: 'Private',
          addedAt: DateTime(2026),
        )))
            .isSuccess,
        isTrue);
    final watcher = container.watcher as StaticWatcherService;
    watcher.pendingChallenge = 'com.example.private';
    final ready = Completer<Widget>();
    await tester.pumpWidget(StartupGate(initialize: () => ready.future));
    expect(find.byType(PinUnlockScreen), findsNothing);
    ready.complete(SmartAppLockApp(container: container));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(PinUnlockScreen), findsOneWidget);
    expect(
        (container.accessController as DefaultAccessController)
            .sessionFor('com.example.private'),
        isNull);
  });

  testWidgets('platform routes are ignored during splash and after handoff',
      (tester) async {
    tester.platformDispatcher.defaultRouteNameTestValue = '/pin/setup';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    final ready = Completer<Widget>();
    await tester.pumpWidget(StartupGate(initialize: () => ready.future));
    Future<void> push(String method, Object argument) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec
            .encodeMethodCall(MethodCall(method, argument)),
        (ByteData? _) {},
      );
      await tester.pump();
    }

    await push('pushRouteInformation',
        <String, dynamic>{'location': '/pin/setup', 'state': null});
    await push('pushRoute', '/diagnostics/detection');
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    ready.complete(SmartAppLockApp(container: AppContainer.inMemory()));
    await tester.pump();
    await tester.pumpAndSettle();
    await push('pushRoute', '/pin/setup');
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('Quick Actions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('splash stays readable on narrow screens at large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const SplashScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Smart\nApp Lock'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('splash_loading')), 120);
    expect(find.byKey(const Key('splash_loading')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
