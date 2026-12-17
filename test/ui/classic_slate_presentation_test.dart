import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/widgets/premium_icon_tile.dart';

void main() {
  testWidgets('setup typography, buttons and icon styling stay scoped',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: DsThemes.build(Brightness.light),
      home: Scaffold(
        body: Column(children: <Widget>[
          const DsButton(
              key: Key('outside'), label: 'Outside', onPressed: null),
          Theme(
            data: onboardingTheme,
            child: const Column(children: <Widget>[
              DsButton(key: Key('setup'), label: 'Setup', onPressed: null),
              PremiumIconTile(icon: Icons.fingerprint_rounded, size: 48),
            ]),
          ),
        ]),
      ),
    ));

    // The primary button is the approved electric-blue gradient in BOTH
    // scopes now (the Welcome benchmark is the app-wide primary). Outside
    // onboarding it still carries the semibold label role.
    final Ink outsideInk = tester.widget<Ink>(
      find.descendant(
          of: find.byKey(const Key('outside')), matching: find.byType(Ink)),
    );
    expect(outsideInk.decoration, isA<BoxDecoration>());
    expect((outsideInk.decoration! as BoxDecoration).gradient, isNotNull);
    final DefaultTextStyle outsideLabel = tester.widget<DefaultTextStyle>(
      find.descendant(
          of: find.byKey(const Key('outside')),
          matching: find.byType(DefaultTextStyle)),
    );
    expect(outsideLabel.style.fontWeight, FontWeight.w600);
    // Scoped setup primary is the gradient CTA (Phase 2.3A): same 52dp
    // height, semibold label, rounded gradient container — never the
    // plain FilledButton used outside onboarding.
    expect(
        find.descendant(
            of: find.byKey(const Key('setup')),
            matching: find.byType(FilledButton)),
        findsNothing);
    expect(tester.getSize(find.byKey(const Key('setup'))).height, 52);
    final Ink setupInk = tester.widget<Ink>(
      find.descendant(
          of: find.byKey(const Key('setup')), matching: find.byType(Ink)),
    );
    expect(setupInk.decoration, isA<BoxDecoration>());
    expect((setupInk.decoration! as BoxDecoration).gradient, isNotNull);
    final DefaultTextStyle setupLabel = tester.widget<DefaultTextStyle>(
      find.descendant(
          of: find.byKey(const Key('setup')),
          matching: find.byType(DefaultTextStyle)),
    );
    expect(setupLabel.style.fontWeight, FontWeight.w600);
    expect(setupLabel.style.fontSize, 15);
    expect(onboardingTheme.textTheme.headlineSmall!.fontSize, 28);
    expect(onboardingTheme.textTheme.bodyMedium!.fontSize, 15);
    expect(onboardingTheme.textTheme.bodySmall!.fontSize, 14);
    expect(onboardingTheme.textTheme.labelMedium!.fontSize, 13);
    expect(
        DsThemes.build(Brightness.light).textTheme.headlineSmall!.fontSize, 24);
    final icon = tester.widget<Icon>(find.byIcon(Icons.fingerprint_rounded));
    expect(icon.size, closeTo(48 * .64, .01));
    expect(tester.takeException(), isNull);
  });
}
