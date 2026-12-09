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

    FilledButton button(String key) => tester.widget<FilledButton>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(FilledButton),
          ),
        );
    final ButtonStyle normal = button('outside').style!;
    final ButtonStyle setup = button('setup').style!;
    expect(normal.minimumSize!.resolve(<WidgetState>{})!.height, 44);
    expect(setup.minimumSize!.resolve(<WidgetState>{})!.height, 52);
    expect(normal.textStyle!.resolve(<WidgetState>{})!.fontWeight,
        FontWeight.w600);
    expect(
        setup.textStyle!.resolve(<WidgetState>{})!.fontWeight, FontWeight.w800);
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
