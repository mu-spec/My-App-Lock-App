import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/premium_setup.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_setup_screen.dart';

Future<void> _pumpOnboarding(
  WidgetTester tester,
  AppContainer container, {
  Size size = const Size(360, 780),
  double textScale = 1,
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: container,
    child: MaterialApp(
      theme: DsThemes.build(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: child!,
      ),
      home: const OnboardingScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Classic Slate onboarding theme is scoped and follows PIN setup',
      (tester) async {
    final container = AppContainer.inMemory();
    await _pumpOnboarding(tester, container);
    expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!.brightness,
        Brightness.light);
    expect(
        Theme.of(tester.element(find.text(OnboardingScreen.welcomeTitle)))
            .brightness,
        Brightness.light);
    final scoped =
        Theme.of(tester.element(find.text(OnboardingScreen.welcomeTitle)));
    // Visual selectors track the approved premium identity.
    expect(scoped.colorScheme.primary, PremiumSetup.palette.primary);
    expect(scoped.scaffoldBackgroundColor, PremiumSetup.palette.background);
    await _tap(tester, OnboardingScreen.getStartedLabel);
    expect(find.text(OnboardingScreen.pinOptionTitle), findsOneWidget);
    expect(find.text(OnboardingScreen.patternOptionTitle), findsOneWidget);
    await _tap(tester, OnboardingScreen.pinOptionTitle);
    expect(find.byType(PinSetupScreen), findsOneWidget);
    expect(
        Theme.of(tester.element(find.text(PinSetupScreen.chooseLengthTitle)))
            .brightness,
        Brightness.light);
    expect(
        (await container.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await _tap(tester, '4-digit PIN');
    expect(tester.widget<DsPinPad>(find.byType(DsPinPad)).showKeyBackground,
        isTrue);
    expect(
        tester.getSize(find.byKey(const Key('pin_key_1'))), const Size(84, 72));
    for (final digit in <String>['1', '2', '3', '4']) {
      await tester.tap(find.byKey(Key('pin_key_$digit')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.confirmPinTitle), findsOneWidget);
    expect(
        (await container.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
  });

  testWidgets('narrow screen and 2x text retain usable setup choices',
      (tester) async {
    final container = AppContainer.inMemory();
    await _pumpOnboarding(tester, container,
        size: const Size(320, 480), textScale: 2);
    await _tap(tester, OnboardingScreen.getStartedLabel);
    await _tap(tester, OnboardingScreen.patternOptionTitle);
    expect(find.byType(PatternSetupScreen), findsOneWidget);
    expect(
        (await container.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced-motion setting disables onboarding transition',
      (tester) async {
    final container = AppContainer.inMemory();
    await _pumpOnboarding(tester, container, reduceMotion: true);
    final switcher = tester.widget<AnimatedSwitcher>(find
        .descendant(
          of: find.byType(OnboardingScreen),
          matching: find.byType(AnimatedSwitcher),
        )
        .first);
    expect(switcher.duration, Duration.zero);
    await _tap(tester, OnboardingScreen.getStartedLabel);
    expect(find.text(OnboardingScreen.authTitle), findsOneWidget);
  });
}
