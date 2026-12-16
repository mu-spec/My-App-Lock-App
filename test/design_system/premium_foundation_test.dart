// Stage 1 — prepared coverage for the premium design-system foundations.
//
// PREPARED BUT NOT EXECUTED in the agent environment (execution is the
// user's on Windows per standing rules). Covers: approved palette
// identity, concept-spec navigation theme, and the three new foundation
// components (PremiumCard, PremiumSectionHeader, StatusChip).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/theme/app_colors.dart';
import 'package:smart_app_lock/design_system/design_system.dart';

void main() {
  group('Approved palette identity (Stage 1 sweep)', () {
    test('dark palette matches the approved onboarding identity', () {
      const DsPalette p = DsPalette.dark;
      expect(p.background, const Color(0xFF030D27));
      expect(p.surface, const Color(0xFF061638));
      expect(p.surfaceElevated, const Color(0xFF0A1D43));
      expect(p.border, const Color(0xFF183A70));
      expect(p.textPrimary, const Color(0xFFF5F8FF));
      expect(p.textSecondary, const Color(0xFFA9BCE0));
      expect(p.primary, const Color(0xFF0B48E8));
      expect(p.onPrimary, Colors.white);
    });

    test('light palette carries the same electric-blue identity', () {
      expect(DsPalette.light.primary, const Color(0xFF0B48E8));
      expect(DsPalette.light.onPrimary, Colors.white);
    });

    test('legacy teal is gone from the brand accent', () {
      expect(AppColors.accent, const Color(0xFF0B48E8));
      expect(AppColors.accent, isNot(const Color(0xFF2DD4BF)));
      expect(AppColors.accentDim, const Color(0xFF078BFF));
    });

    test('semantic level colours are preserved', () {
      // Success / warning / danger must stay semantic, not brand blue.
      expect(DsPalette.dark.success, isNot(DsPalette.dark.primary));
      expect(DsPalette.dark.warning, isNot(DsPalette.dark.primary));
      expect(DsPalette.dark.danger, isNot(DsPalette.dark.primary));
    });
  });

  group('Concept-spec navigation theme (DsThemes.build)', () {
    ThemeData theme(Brightness b) => DsThemes.build(b);

    test('dark theme: solid blue rounded-square indicator', () {
      final NavigationBarThemeData nav =
          theme(Brightness.dark).navigationBarTheme;
      expect(nav.indicatorColor, const Color(0xFF0B48E8));
      // Approved compact rounded-square indicator: the path drawn inside
      // the platform's 64x32 destination box must be a centered square,
      // never the default 64-wide horizontal pill.
      final ShapeBorder? indicator = nav.indicatorShape;
      expect(indicator, isNotNull);
      final Rect box = Rect.fromLTWH(0, 0, 64, 32);
      final Rect tile = indicator!.getOuterPath(box).getBounds();
      expect(tile.width, 32, reason: 'compact square, not a 64-wide pill');
      expect(tile.height, 32);
      expect(tile.center, box.center);
      final IconThemeData? sel =
          nav.iconTheme?.resolve(<WidgetState>{WidgetState.selected});
      // Ordinary unselected state == empty state set (WidgetState has no
      // `unselected` constant).
      final IconThemeData? unsel = nav.iconTheme?.resolve(<WidgetState>{});
      expect(sel?.color, Colors.white);
      expect(unsel?.color, const Color(0xFFA9BCE0));
      expect(sel?.color, isNot(unsel?.color));
    });

    test('light theme: blue selected label, muted inactive', () {
      final NavigationBarThemeData nav =
          theme(Brightness.light).navigationBarTheme;
      final TextStyle? sel =
          nav.labelTextStyle?.resolve(<WidgetState>{WidgetState.selected});
      final TextStyle? unsel = nav.labelTextStyle?.resolve(<WidgetState>{});
      expect(sel?.color, const Color(0xFF0B48E8));
      expect(unsel?.color, const Color(0xFF5B6688));
      // Typography role: navigation labels are w500 in both states;
      // selection is conveyed by color and the indicator tile.
      expect(sel?.fontWeight, FontWeight.w500);
    });

    test('blue switch foundation in both themes', () {
      for (final Brightness b in <Brightness>[
        Brightness.dark,
        Brightness.light
      ]) {
        final SwitchThemeData sw = theme(b).switchTheme;
        final Color? on =
            sw.trackColor?.resolve(<WidgetState>{WidgetState.selected});
        expect(on, theme(b).colorScheme.primary);
      }
    });
  });

  group('Foundation components', () {
    testWidgets('PremiumCard renders its child with a bordered surface',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DsThemes.build(Brightness.dark),
          home: const Scaffold(
            body: PremiumCard(child: Text('card-body')),
          ),
        ),
      );
      expect(find.text('card-body'), findsOneWidget);
      final Container card = tester.widget<Container>(
        find
            .ancestor(
                of: find.text('card-body'), matching: find.byType(Container))
            .first,
      );
      final BoxDecoration deco = card.decoration! as BoxDecoration;
      expect(deco.gradient, isNotNull);
      expect(deco.border, isNotNull);
      expect(
        deco.border!.top.color,
        DsPalette.dark.border.withValues(alpha: 0.85),
      );
      expect(deco.gradient, isA<LinearGradient>());
    });

    testWidgets('PremiumSectionHeader shows title, subtitle and trailing',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PremiumSectionHeader(
              title: 'Protected apps',
              subtitle: '4 of 44',
              trailing: Chip(label: Text('All')),
            ),
          ),
        ),
      );
      expect(find.text('Protected apps'), findsOneWidget);
      expect(find.text('4 of 44'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
    });

    testWidgets('StatusChip renders label with leading dot',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusChip(label: 'Standard', color: Color(0xFF60A5FA)),
          ),
        ),
      );
      expect(find.text('Standard'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(StatusChip),
          matching: find.byType(Container),
        ),
        findsWidgets,
      );
    });
  });
}
