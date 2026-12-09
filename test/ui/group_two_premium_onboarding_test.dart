import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/security/credentials/auth_result.dart';
import 'package:smart_app_lock/security/credentials/auth_type.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_unlock_screen.dart';
import 'package:smart_app_lock/security/credentials/biometric_options.dart';
import 'package:smart_app_lock/services/biometric_service.dart';
import 'package:smart_app_lock/ui/screens/onboarding/group_two_artwork.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_setup_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

class _Biometrics implements BiometricService {
  _Biometrics(this.supported, this.kinds);
  final Future<Result<bool>> supported;
  final Set<BiometricKind> kinds;
  @override
  Future<Result<bool>> isSupported() => supported;
  @override
  Future<Result<Set<BiometricKind>>> availableKinds() async =>
      Result.success(kinds);
  @override
  Future<Result<bool>> authenticate(
          {required String reason, BiometricOptions? options}) async =>
      Result.success(false);
}

void main() {
  Future<void> mountPattern(WidgetTester tester, AppContainer c,
      {double scale = 1}) async {
    tester.view.physicalSize =
        scale == 1 ? const Size(390, 844) : const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AppScope(
        container: c,
        child: MaterialApp(
          theme: onboardingTheme,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: PatternSetupScreen(
              credentialManager: c.auth, onboardingStyle: true),
        )));
    await tester.pumpAndSettle();
  }

  Future<void> draw(WidgetTester tester, List<int> nodes) async {
    await tester.ensureVisible(find.byType(DsPatternGrid));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(DsPatternGrid));
    Offset point(int n) =>
        rect.topLeft + DsPatternGrid.nodeCenter(n, rect.size);
    final g = await tester.startGesture(point(nodes.first));
    await tester.pump();
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    var current = point(nodes.first).translate(20, 0);
    for (final n in nodes.skip(1)) {
      final end = point(n);
      for (var i = 1; i <= 6; i++) {
        await g.moveTo(Offset.lerp(current, end, i / 6)!);
        await tester.pump();
      }
      current = end;
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('pattern mismatch saves nothing, retry verifies exact entry',
      (tester) async {
    final c = AppContainer.inMemory();
    await mountPattern(tester, c);
    expect(find.byType(PatternSetupArtwork), findsOneWidget);
    expect(
        tester.widget<DsPatternGrid>(find.byType(DsPatternGrid)).premiumStyle,
        isTrue);
    await draw(tester, [1, 2, 3, 6]);
    expect(find.text(PatternSetupScreen.confirmTitle), findsOneWidget);
    await draw(tester, [1, 4, 7, 8]);
    expect(find.text(PatternSetupScreen.mismatchMessage), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await tap(tester, PatternSetupScreen.reconfirmLabel);
    await draw(tester, [1, 2, 3, 6]);
    expect(find.text(PatternSetupScreen.successTitle), findsOneWidget);
    expect((await c.auth.authenticatePattern([1, 2, 3, 6])).valueOrNull,
        isA<AuthSuccess>());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'hidden trail remains hidden, start over and clear remain available',
      (tester) async {
    final c = AppContainer.inMemory();
    await c.auth.setPatternVisibilityEnabled(false);
    await mountPattern(tester, c);
    final grid = tester.widget<DsPatternGrid>(find.byType(DsPatternGrid));
    expect(grid.showFeedback, isFalse);
    expect(find.text('Pattern trail hidden for privacy'), findsOneWidget);
    await tap(tester, PatternSetupScreen.clearLabel);
    await draw(tester, [1, 2, 3, 6]);
    await draw(tester, [1, 4, 7, 8]);
    await tap(tester, PatternSetupScreen.startOverLabel);
    expect(find.text(PatternSetupScreen.enterTitle), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    expect(
        tester.widget<DsPatternGrid>(find.byType(DsPatternGrid)).showFeedback,
        isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pattern controls reachable at 2x text on 320dp', (tester) async {
    final c = AppContainer.inMemory();
    await mountPattern(tester, c, scale: 2);
    expect(tester.takeException(), isNull);
    await tap(tester, PatternSetupScreen.clearLabel);
    await draw(tester, [1, 2, 3, 6]);
    await draw(tester, [1, 4, 7, 8]);
    expect(find.text(PatternSetupScreen.mismatchTitle), findsOneWidget);
    await tap(tester, PatternSetupScreen.startOverLabel);
    expect(find.text(PatternSetupScreen.enterTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('biometric checking, unavailable and not enrolled are honest',
      (tester) async {
    final pending = Completer<Result<bool>>();
    final c =
        AppContainer.inMemory(biometrics: _Biometrics(pending.future, {}));
    await tester.runAsync(() => c.auth.enrollPin('4829'));
    await tester.pumpWidget(AppScope(
        container: c,
        child: MaterialApp(
            theme: onboardingTheme, home: const OnboardingScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.text(OnboardingScreen.getStartedLabel));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Checking biometric availability…'), findsOneWidget);
    expect(find.text(OnboardingScreen.enableBiometricLabel), findsNothing);
    pending.complete(Result.success(false));
    await tester.pumpAndSettle();
    expect(
        find.text(OnboardingScreen.biometricUnavailableText), findsOneWidget);
    expect(find.text(OnboardingScreen.enableBiometricLabel), findsNothing);
    expect(
        tester
            .widget<BiometricSetupArtwork>(find.byType(BiometricSetupArtwork))
            .unavailable,
        isTrue);

    final n = AppContainer.inMemory(
        biometrics: _Biometrics(Future.value(Result.success(true)), {}));
    await tester.runAsync(() => n.auth.enrollPin('4829'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(AppScope(
        container: n,
        child: MaterialApp(
            theme: onboardingTheme, home: const OnboardingScreen())));
    await tester.pumpAndSettle();
    await tap(tester, OnboardingScreen.getStartedLabel);
    expect(
        find.text(OnboardingScreen.biometricNotEnrolledText), findsOneWidget);
    expect(find.text(OnboardingScreen.enableBiometricLabel), findsNothing);
    expect(find.text(OnboardingScreen.continueLabel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'available biometric remains optional and requires primary verification',
      (tester) async {
    final c = AppContainer.inMemory(
        biometrics: _Biometrics(
            Future.value(Result.success(true)), {BiometricKind.strong}));
    await tester.runAsync(() => c.auth.enrollPin('4829'));
    await tester.pumpWidget(AppScope(
        container: c,
        child: MaterialApp(
            theme: onboardingTheme, home: const OnboardingScreen())));
    await tester.pumpAndSettle();
    await tap(tester, OnboardingScreen.getStartedLabel);
    expect(find.text(OnboardingScreen.notNowLabel), findsOneWidget);
    expect(
        tester
            .widget<BiometricSetupArtwork>(find.byType(BiometricSetupArtwork))
            .unavailable,
        isFalse);
    await tap(tester, OnboardingScreen.enableBiometricLabel);
    expect(find.byType(OnboardingScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(PinUnlockScreen), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasEnrolled(AuthType.biometric),
        isFalse);
  });
  testWidgets(
      'biometric actions and explanations remain reachable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory(
        biometrics: _Biometrics(
            Future.value(Result.success(true)), {BiometricKind.strong}));
    await tester.runAsync(() => c.auth.enrollPin('4829'));
    await tester.pumpWidget(AppScope(
        container: c,
        child: MaterialApp(
            theme: onboardingTheme,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const OnboardingScreen())));
    await tester.pumpAndSettle();
    await tap(tester, OnboardingScreen.getStartedLabel);
    await tester.ensureVisible(find.text(OnboardingScreen.notNowLabel));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tap(tester, OnboardingScreen.notNowLabel);
    expect(find.byKey(const ValueKey<String>('onboarding_permissions')),
        findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasEnrolled(AuthType.biometric),
        isFalse);
    expect(tester.takeException(), isNull);
  });
}
