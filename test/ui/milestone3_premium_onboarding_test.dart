import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/ui/screens/onboarding/classic_slate.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_health_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_premium_components.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/utilities/result.dart';

void main() {
  testWidgets(
      'permission sections reflect roles without claiming unknown is enabled',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: Scaffold(
        body: OnboardingPermissionsStep(onContinue: () {}, probes: {
          'accessibility': () async =>
              Result.failure(StateError('unavailable')),
          'overlay': () async => Result.success(true),
          'usage': () async => Result.success(false),
        }),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('REQUIRED FOR APP LOCKING'), findsOneWidget);
    final badge = tester.widget<OnboardingStateBadge>(
        find.byKey(const Key('onboarding_perm_accessibility_status')));
    expect(badge.label, OnboardingPermissionsStep.unknownLabel);
    expect(badge.enabled, isFalse);
    expect(badge.attention, isTrue);
    expect(find.text(OnboardingPermissionsStep.progressLabel(1, 2)),
        findsOneWidget);
    await tester.scrollUntilVisible(find.text('RECOMMENDED BACKUP'), 160,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey<String>('onboarding_permissions')),
            matching: find.byType(Scrollable)));
    expect(find.text('RECOMMENDED BACKUP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('attention badge keeps readable deep-slate text', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: const Scaffold(
        body: OnboardingStateBadge(label: "Couldn't check", attention: true),
      ),
    ));
    final text = tester.widget<Text>(find.text("Couldn't check"));
    expect(text.style!.color, ClassicSlate.primary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('app selection is explicit and remains usable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory(apps: const [
      AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
    ]);
    await tester.pumpWidget(AppScope(
      container: c,
      child: MaterialApp(
        theme: onboardingTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(body: OnboardingAppsStep(onDone: () {})),
      ),
    ));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('onboarding_app_com.whatsapp'));
    await tester.scrollUntilVisible(row, 120,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey<String>('onboarding_apps')),
            matching: find.byType(Scrollable)));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    final before = tester.widget<Semantics>(
        find.ancestor(of: row, matching: find.byType(Semantics)).first);
    expect(before.properties.checked, isFalse);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
    await tester.tap(row);
    await tester.pumpAndSettle();
    final after = tester.widget<Semantics>(
        find.ancestor(of: row, matching: find.byType(Semantics)).first);
    expect(after.properties.checked, isTrue);
    await tester.scrollUntilVisible(find.text('1 selected'), -120,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey<String>('onboarding_apps')),
            matching: find.byType(Scrollable)));
    expect(find.text('1 selected'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty,
        reason: 'Selection alone must never protect an app.');
    expect(tester.takeException(), isNull);
  });

  testWidgets('unavailable health uses unknown artwork and never claims active',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: Scaffold(
        body: OnboardingHealthStep(onFinish: () {}, onReviewSetup: () {}),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(OnboardingHealthStep.unableTitle), findsOneWidget);
    expect(find.text(OnboardingHealthStep.activeTitle), findsNothing);
    expect(
        tester
            .widget<ProtectionResultArtwork>(
                find.byType(ProtectionResultArtwork))
            .state,
        ProtectionArtworkState.unknown);
    expect(tester.takeException(), isNull);
  });
}
