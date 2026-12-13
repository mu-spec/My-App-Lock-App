import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/utilities/result.dart';

void main() {
  testWidgets('permission details and skip remain available at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory();
    var continued = false;
    await tester.pumpWidget(AppScope(
      container: c,
      child: MaterialApp(
        theme: DsThemes.build(Brightness.dark),
        home: Builder(
            builder: (context) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: Scaffold(
                    body: OnboardingPermissionsStep(
                      onContinue: () => continued = true,
                      probes: <String, OnboardingPermissionProbe>{
                        for (final p in OnboardingPermissionsStep.permissions)
                          p.id: () async => Result.success(false),
                      },
                    ),
                  ),
                )),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('onboarding_current_step')),
      100,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('onboarding_permissions')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.byKey(const Key('onboarding_current_step')), findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.permissions.first.why),
        findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(OnboardingPermissionsStep.skipLabel),
      180,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('onboarding_permissions')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(OnboardingPermissionsStep.skipLabel));
    await tester.pumpAndSettle();
    expect(continued, isTrue);
    expect(tester.takeException(), isNull);
  });
}
