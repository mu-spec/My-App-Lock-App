import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/utilities/result.dart';

void main() {
  Future<void> mount(WidgetTester tester,
      Map<String, OnboardingPermissionProbe> probes) async {
    tester.view.physicalSize = const Size(420, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: Scaffold(
          body: OnboardingPermissionsStep(onContinue: () {}, probes: probes)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'cards state their role and actual disabled status; notifications are separate',
      (tester) async {
    await mount(tester, <String, OnboardingPermissionProbe>{
      for (final p in OnboardingPermissionsStep.permissions)
        p.id: () async => Result.success(false),
    });
    expect(find.text('Allow the required permissions to protect your apps.'),
        findsOneWidget);
    for (final p in OnboardingPermissionsStep.permissions) {
      final card = find.byKey(Key('onboarding_perm_${p.id}'));
      expect(find.descendant(of: card, matching: find.text(p.why)),
          findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('Not enabled')),
          findsOneWidget);
      expect(
          find.descendant(
              of: card,
              matching: find.text(p.required ? 'Required' : 'Recommended')),
          findsOneWidget);
    }
    expect(find.text(OnboardingPermissionsStep.progressLabel(0, 2)),
        findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.enabledLabel), findsNothing);
    final continueAction = find.text(OnboardingPermissionsStep.skipLabel);
    final notifications =
        find.byKey(const Key('onboarding_perm_notifications'));
    expect(tester.getTopLeft(continueAction).dy,
        lessThan(tester.getTopLeft(notifications).dy));
    expect(
        find.text(OnboardingPermissionsStep.optionalHeading), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'unknown is not enabled and recommended usage does not block continuation',
      (tester) async {
    await mount(tester, <String, OnboardingPermissionProbe>{
      'accessibility': () async => Result.failure(StateError('unavailable')),
      'overlay': () async => Result.success(true),
      'usage': () async => Result.success(false),
    });
    final a11y = find.byKey(const Key('onboarding_perm_accessibility'));
    expect(
        find.descendant(
            of: a11y,
            matching: find.text(OnboardingPermissionsStep.unknownLabel)),
        findsOneWidget);
    expect(find.descendant(of: a11y, matching: find.text('Required')),
        findsOneWidget);
    expect(find.descendant(of: a11y, matching: find.text('Enabled')),
        findsNothing);
    expect(find.text(OnboardingPermissionsStep.progressLabel(1, 2)),
        findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await mount(tester, <String, OnboardingPermissionProbe>{
      'accessibility': () async => Result.success(true),
      'overlay': () async => Result.success(true),
      'usage': () async => Result.success(false),
    });
    final usage = find.byKey(const Key('onboarding_perm_usage'));
    expect(find.descendant(of: usage, matching: find.text('Recommended')),
        findsOneWidget);
    expect(find.descendant(of: usage, matching: find.text('Not enabled')),
        findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.progressLabel(2, 2)),
        findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.continueLabel), findsOneWidget);
    expect(find.textContaining('Protection Active'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
      'active permission heading and badge retain spacing at phone width',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: Scaffold(
        body: OnboardingPermissionsStep(onContinue: () {}, probes: {
          for (final p in OnboardingPermissionsStep.permissions)
            p.id: () async => Result.success(false),
        }),
      ),
    ));
    await tester.pumpAndSettle();
    final heading = find.byKey(const Key('onboarding_current_step_title'));
    final badge = find.byKey(const Key('onboarding_perm_accessibility_status'));
    expect(tester.getRect(heading).right + 8,
        lessThanOrEqualTo(tester.getRect(badge).left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding permission flow remains scrollable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var continued = false;
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(320, 480), textScaler: TextScaler.linear(2)),
        child: Scaffold(
            body: OnboardingPermissionsStep(
          onContinue: () => continued = true,
          probes: {
            for (final p in OnboardingPermissionsStep.permissions)
              p.id: () async => Result.success(false)
          },
        )),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text(OnboardingPermissionsStep.skipLabel), 180,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey<String>('onboarding_permissions')),
          matching: find.byType(Scrollable),
        ));
    await tester.tap(find.text(OnboardingPermissionsStep.skipLabel));
    await tester.pumpAndSettle();
    expect(continued, isTrue);
    expect(tester.takeException(), isNull);
  });
}
