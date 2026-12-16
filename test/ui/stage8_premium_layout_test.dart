// Stage 8 prepared regression pins: PREPARED ONLY — not executed locally.
//
// Covers previously-uncovered layout risks (320x568 compact width, 2x text),
// the Stage-8 identity restyle of [PremiumIconTile], the DsPinDots glow
// scoping, the approved light background color, the identity shield variant
// and the authorized native protection-overlay colors. Run locally with:
//
//   flutter test test/ui/stage8_premium_layout_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/design_system/ds_palette_override.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';
import 'package:smart_app_lock/ui/widgets/premium_icon_tile.dart';

void main() {
  const String package = 'assets/premium_3d/';
  const String illustration = 'assets/illustrations/';
  const String identityShield = '${illustration}shield_padlock_hero_light.png';

  group('Stage 8 — compact width and text scaling (previously uncovered)', () {
    testWidgets('Home renders at 320x568 without layout exceptions',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: const HomeScreen(),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(find.byType(HomeScreen), findsOneWidget);
      // The compact hero still renders its approved status artwork.
      expect(find.byType(Image), findsWidgets);
    });

    testWidgets('Home survives 2x text scaling without layout exceptions',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: const HomeScreen(),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });

  group('Stage 8 — PremiumIconTile identity restyle', () {
    Widget buildTile({required ThemeData theme}) => MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: const PremiumIconTile(icon: Icons.lock_outline),
            ),
          ),
        );

    ThemeData onboardingTheme() {
      final ThemeData base = AppTheme.dark;
      return base.copyWith(
        extensions: <ThemeExtension<dynamic>>[
          ...base.extensions.values,
          const DsPaletteOverride(DsPalette.dark, onboardingPresentation: true),
        ],
      );
    }

    List<BoxDecoration> decorationsOf(WidgetTester tester) => tester
        .widgetList<Container>(find.byType(Container))
        .map((Container c) => c.decoration)
        .whereType<BoxDecoration>()
        .toList();

    testWidgets('dark tile uses the identity gradient and cobalt shadow',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildTile(theme: AppTheme.dark));
      await tester.pump();
      final List<BoxDecoration> decorations = decorationsOf(tester);
      final BoxDecoration tile = decorations.firstWhere(
        (BoxDecoration d) => d.gradient is LinearGradient,
      );
      final LinearGradient gradient = tile.gradient! as LinearGradient;
      expect(
        gradient.colors,
        <Color>[const Color(0xFF0A1D43), const Color(0xFF061638)],
        reason: 'identity dark gradient',
      );
      final List<Color> shadowColors = (tile.boxShadow ?? const <Shadow>[])
          .map((Shadow s) => s.color)
          .toList();
      expect(
        shadowColors.map((Color c) => c.value),
        contains(0x330B48E8),
        reason: 'identity cobalt shadow',
      );
    });

    testWidgets('onboarding branch keeps the approved scoped treatment',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildTile(theme: onboardingTheme()));
      await tester.pump();
      final BoxDecoration tile = decorationsOf(tester).firstWhere(
        (BoxDecoration d) => d.gradient is LinearGradient,
      );
      final LinearGradient gradient = tile.gradient! as LinearGradient;
      expect(
        gradient.colors,
        <Color>[PremiumTokens.surface, PremiumTokens.card],
        reason: 'onboarding scoped palette remains unchanged',
      );
      final List<Color> shadowColors = (tile.boxShadow ?? const <Shadow>[])
          .map((Shadow s) => s.color)
          .toList();
      expect(
        shadowColors.map((Color c) => c.value),
        isNot(contains(0x330B48E8)),
        reason: 'onboarding tiles keep their own subtle shadow',
      );
    });
  });

  group('Stage 8 — DsPinDots glow scoping', () {
    Widget buildDots({bool onboarding = false, bool error = false}) {
      final ThemeData base = AppTheme.dark;
      final ThemeData theme = onboarding
          ? base.copyWith(
              extensions: <ThemeExtension<dynamic>>[
                ...base.extensions.values,
                const DsPaletteOverride(DsPalette.dark,
                    onboardingPresentation: true),
              ],
            )
          : base;
      return MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: DsPinDots(filled: error ? 4 : 2, total: 4, error: error),
          ),
        ),
      );
    }

    Color? dotColor(WidgetTester tester, int index) {
      final AnimatedContainer dot = tester
          .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
          .elementAt(index);
      return (dot.decoration as BoxDecoration?)?.color;
    }

    testWidgets('operational dots keep the palette primary fill',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildDots());
      await tester.pump();
      // Widget count stays exactly one AnimatedContainer per dot (the glow
      // lives on the dot's own BoxDecoration) — existing pins hold.
      expect(find.byType(AnimatedContainer), findsNWidgets(4));
      expect(dotColor(tester, 0), DsPalette.dark.primary);
      expect(dotColor(tester, 2), Colors.transparent);
    });

    testWidgets('onboarding-scoped dots keep the approved visuals',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildDots(onboarding: true));
      await tester.pump();
      expect(find.byType(AnimatedContainer), findsNWidgets(4));
      expect(dotColor(tester, 0), DsPalette.dark.primary,
          reason: 'filled color is identical in every presentation');
      // Scoping removes the glow; filled/empty/error colors never change.
      final BoxDecoration first = (tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer).at(0))
          .decoration)! as BoxDecoration;
      expect(first.boxShadow, isNull,
          reason: 'onboarding dots never show the cobalt glow');
    });

    testWidgets('error state keeps the approved danger color',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildDots(error: true));
      await tester.pump();
      expect(dotColor(tester, 0), DsPalette.dark.danger);
      final BoxDecoration first = (tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer).at(0))
          .decoration)! as BoxDecoration;
      expect(first.boxShadow, isNull, reason: 'error dots never glow');
    });
  });

  group('Stage 8 — theme and artwork registration pins', () {
    test('light scaffold background is the approved premium white', () {
      final ThemeData light = AppTheme.light;
      final ThemeData dark = AppTheme.dark;
      expect(
        light.scaffoldBackgroundColor,
        const Color(0xFFF2F6FC),
        reason: 'approved light gradient top color',
      );
      expect(
        light.scaffoldBackgroundColor,
        isNot(dark.scaffoldBackgroundColor),
      );
    });

    test('unlock screens reference the light-mode shield variant', () {
      final String pin =
          File('lib/ui/screens/pin/pin_unlock_screen.dart').readAsStringSync();
      final String pattern =
          File('lib/ui/screens/pattern/pattern_unlock_screen.dart')
              .readAsStringSync();
      expect(pin, contains('shield_padlock_hero_light.png'));
      expect(pattern, contains('shield_padlock_hero_light.png'));
    });

    test('identity shield variant is registered in the asset manifest', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('shield_padlock_hero_light.png'));
      expect(File(identityShield).existsSync(), isTrue);
      expect(File('${package}art_fingerprint.png').existsSync(), isTrue);
      expect(
          File('${illustration}shield_padlock_hero.png').existsSync(), isTrue,
          reason: 'splash keeps the approved original');
    });
  });

  group('Stage 8 — native protection overlay colors (source scan)', () {
    test('authorized colors only; legacy shield color removed', () {
      final String kotlin =
          File('android/app/src/main/kotlin/com/smartapplock/app/'
                  'ProtectionOverlayController.kt')
              .readAsStringSync();
      expect(kotlin, contains('Color.rgb(3, 13, 39)'),
          reason: 'approved #030D27 shield background');
      expect(kotlin, contains('Color.rgb(245, 248, 255)'),
          reason: 'approved #F5F8FF readable text');
      expect(kotlin, isNot(contains('Color.rgb(17, 20, 28)')),
          reason: 'legacy #11141C removed');
      // Behavior preserved: messages, flags, a11y and lifecycle untouched.
      expect(kotlin, contains('Preparing secure unlock'));
      expect(kotlin, contains('WindowManager.LayoutParams.FLAG_'));
      expect(kotlin, contains('IMPORTANT_FOR_ACCESSIBILITY_NO'));
      expect(kotlin, contains('DEFAULT_MESSAGE'));
    });
  });
}
