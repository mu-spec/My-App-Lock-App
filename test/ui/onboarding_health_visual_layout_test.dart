import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_health_step.dart';

void main() {
  testWidgets('unknown protection stays clear and usable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var finished = false;
    await tester.pumpWidget(MaterialApp(
      theme: DsThemes.build(Brightness.dark),
      home: Builder(
          builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: Scaffold(
                    body: OnboardingHealthStep(
                  onFinish: () => finished = true,
                  onReviewSetup: () {},
                )),
              )),
    ));
    await tester.pumpAndSettle();
    expect(find.text(OnboardingHealthStep.unableTitle), findsOneWidget);
    expect(find.text(OnboardingHealthStep.activeTitle), findsNothing);
    await tester.scrollUntilVisible(
      find.text(OnboardingHealthStep.finishAnywayLabel),
      120,
      scrollable: find.descendant(
        of: find
            .byKey(const ValueKey<String>('onboarding_health_unableToVerify')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(OnboardingHealthStep.finishAnywayLabel));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
    expect(tester.takeException(), isNull);
  });
}
