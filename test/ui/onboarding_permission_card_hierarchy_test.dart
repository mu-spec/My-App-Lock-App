import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/router.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/services/impl/static_accessibility_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_overlay_lock_service.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';

void main() {
  testWidgets(
      'active permission is one highlighted card with one explicit action',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory(usageAccessGranted: false);
    final a11y = c.accessibility as StaticAccessibilityLockService;
    final overlay = c.overlay as StaticOverlayLockService;
    await tester.pumpWidget(AppScope(
      container: c,
      child: MaterialApp(
        theme: DsThemes.build(Brightness.dark),
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: Scaffold(body: OnboardingPermissionsStep(onContinue: () {})),
      ),
    ));
    await tester.pumpAndSettle();
    for (final name in ['accessibility', 'overlay', 'usage']) {
      expect(find.byKey(Key('onboarding_perm_$name')), findsOneWidget);
    }
    final card = find.byKey(const Key('onboarding_perm_accessibility'));
    expect(
        find.descendant(
            of: card,
            matching: find.byKey(const Key('onboarding_current_step'))),
        findsOneWidget);
    expect(
        find.descendant(
            of: card,
            matching: find.byKey(const Key('onboarding_current_action'))),
        findsOneWidget);
    expect(find.text('Accessibility service'), findsOneWidget);
    expect(tester.widget<DsCard>(card).borderColor, isNotNull);
    expect(a11y.requestServiceEnableCalls, 0);
    expect(overlay.requestCalls, 0);
    await tester.tap(find.byKey(const Key('onboarding_current_action')));
    await tester.pumpAndSettle();
    expect(find.text(AccessibilitySetupScreen.onboardingDisclosureBody),
        findsOneWidget);
    expect(a11y.requestServiceEnableCalls, 0,
        reason: 'the disclosure and consent precede the Android request');
    expect(overlay.requestCalls, 0);
    expect(tester.takeException(), isNull);
  });
}
