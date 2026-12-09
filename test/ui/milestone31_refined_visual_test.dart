import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/onboarding_permission_hero.dart';
import 'package:smart_app_lock/ui/screens/permissions/onboarding_permission_presentation.dart';

void main() {
  testWidgets('permission hero stays readable and honest at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const Scaffold(
        body: SingleChildScrollView(
            child: Padding(
          padding: EdgeInsets.all(20),
          child: OnboardingPermissionHero(
            icon: Icons.accessibility_new_rounded,
            title: 'Accessibility Access',
            status: 'Accessibility is off',
            statusColor: Color(0xFFF59E0B),
          ),
        )),
      ),
    ));
    expect(find.text('Accessibility Access'), findsOneWidget);
    expect(find.text('Accessibility is off'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Enabled'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('formatted privacy copy preserves every original character',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: const Scaffold(
        body: SingleChildScrollView(
          child: Column(children: <Widget>[
            OnboardingDisclosureCopy(
                text: AccessibilitySetupScreen.disclosureBody),
            OnboardingDisclosureCopy(
                text: AccessibilitySetupScreen.disclosureNever),
          ]),
        ),
      ),
    ));
    for (final text in <String>[
      AccessibilitySetupScreen.disclosureBody,
      AccessibilitySetupScreen.disclosureNever,
    ]) {
      final matching = find.text(text);
      expect(matching, findsOneWidget);
      expect(tester.widget<Text>(matching).textSpan!.toPlainText(), text);
    }
    expect(tester.takeException(), isNull);
  });
}
