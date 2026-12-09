import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/ui/screens/onboarding/classic_slate.dart';
import 'package:smart_app_lock/ui/screens/onboarding/classic_slate_background.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/onboarding_permission_presentation.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_setup_screen.dart';

void main() {
  test('background variants share the slate endpoints and vary only in depth',
      () {
    final variants = <Gradient>[
      ClassicSlateBackground.gradient,
      ClassicSlateBackground.pinGradient,
      ClassicSlateBackground.surfaceGradient,
    ];
    final bottoms = <Color>{};
    for (final gradient in variants) {
      final colors = (gradient as LinearGradient).colors;
      expect(colors.first, ClassicSlate.background);
      expect(colors[1], ClassicSlate.surface);
      bottoms.add(colors.last);
    }
    expect(bottoms, hasLength(3));
  });

  testWidgets('onboarding uses the shared background and permission frame',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));
    await tester.pumpAndSettle();
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final background = scaffold.body! as DecoratedBox;
    expect((background.decoration as BoxDecoration).gradient,
        same(ClassicSlateBackground.gradient));

    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: const Scaffold(
        body: OnboardingPermissionFrame(child: SizedBox.expand()),
      ),
    ));
    final frame = tester.widget<DecoratedBox>(find
        .descendant(
          of: find.byType(OnboardingPermissionFrame),
          matching: find.byType(DecoratedBox),
        )
        .first);
    expect((frame.decoration as BoxDecoration).gradient,
        same(ClassicSlateBackground.surfaceGradient));
    expect(tester.takeException(), isNull);
  });

  testWidgets('PIN and pattern backgrounds remain scoped to onboarding',
      (tester) async {
    Future<Gradient?> background(Widget child) async {
      await tester.pumpWidget(MaterialApp(theme: onboardingTheme, home: child));
      await tester.pumpAndSettle();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      return ((scaffold.body! as DecoratedBox).decoration as BoxDecoration)
          .gradient;
    }

    expect(await background(const PinSetupScreen(onboardingStyle: true)),
        same(ClassicSlateBackground.pinGradient));
    expect(await background(const PinSetupScreen()),
        isNot(same(ClassicSlateBackground.pinGradient)));
    expect(await background(const PatternSetupScreen(onboardingStyle: true)),
        same(ClassicSlateBackground.gradient));
    expect(await background(const PatternSetupScreen()),
        isNot(same(ClassicSlateBackground.gradient)));
    expect(tester.takeException(), isNull);
  });
}
