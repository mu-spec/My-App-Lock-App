// Phase 3B — Home presentation coverage for the approved Phase 3A.1
// design. Presentation-only: no security behaviour, classification or
// health-engine assertions are changed or weakened here; the existing
// health, summary, layout and gate tests remain the behavioural source
// of truth.
//
// SIMULATED: production widgets only. No Android services are observed.
//
// Arena workflow note: written (not executed) during the Phase 3B
// implementation pass — execution happens on the maintainer's machine:
//   flutter test test\ui\home_presentation_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app.dart';
import 'package:smart_app_lock/design_system/security/app_level_colors.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';

/// valueIn: exactly one Text with [value] under the widget keyed [key]
/// (mirrors home_dashboard_summary_test).
Finder valueIn(Key key, String value) => find.descendant(
      of: find.byKey(key),
      matching: find.text(value),
    );

void main() {
  Future<void> pumpHome(
    WidgetTester tester,
    ValueChanged<int>? onNavigate, {
    bool animationsDisabled = false,
    Size size = const Size(1080, 2340),
    TextScaler scaler = TextScaler.noScaling,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: animationsDisabled,
            textScaler: scaler,
          ),
          child: child!,
        ),
        home: HomeScreen(onNavigate: onNavigate),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Home Phase 3B presentation', () {
    testWidgets('branded compact header: established mark, no concept copy',
        (WidgetTester tester) async {
      await pumpHome(tester, null);

      // Established launcher mark (not a generic checkmark).
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/branding/launcher_foreground.png',
        ),
        findsOneWidget,
      );
      expect(find.text('Smart App Lock'), findsWidgets);
      // No concept-preview labels or illustrative-data watermarks.
      expect(find.textContaining('PRO ACTIVE'), findsNothing);
      expect(find.textContaining('PROTECTED ·'), findsNothing);
      expect(find.textContaining('CONCEPT'), findsNothing);
      expect(find.textContaining('ILLUSTRATIVE'), findsNothing);
      // No shell AppBar duplicate is required; header lives in Home.
      expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
    });

    testWidgets('unavailable state: verbatim title, honest stats, no action',
        (WidgetTester tester) async {
      await pumpHome(tester, null);

      // Genuine presentation title, unchanged wording.
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text(HealthPresentation.unavailableTitle),
        ),
        findsOneWidget,
      );
      // Not SECURE when nothing can be verified.
      expect(find.text('Protection On'), findsNothing);
      // Art: never-checked state is genuinely pending (genuine asset).
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    'assets/home_status/status_pending.png',
          ),
        ),
        findsOneWidget,
      );
      // Unknown stays "—" — never a fabricated zero.
      expect(
          valueIn(const Key('home_selected_apps_count'), '—'), findsOneWidget);
      expect(valueIn(const Key('home_rules_count'), '—'), findsOneWidget);
      expect(
          valueIn(const Key('home_health_issue_count'), '—'), findsOneWidget);
      // No check-again action when protection cannot be checked.
      expect(find.byKey(const Key('home_check_again')), findsNothing);
      // Status content is inside the pinned status key (ancestor rule).
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.byKey(const Key('home_top_issue')),
        ),
        findsNothing, // no issues can be enumerated without a report
      );
    });

    testWidgets('quick actions: destinations, scheduling symbol, no sparkle',
        (WidgetTester tester) async {
      final List<int> navigated = <int>[];
      await pumpHome(tester, navigated.add);

      expect(find.byKey(const Key('quick_access_apps')), findsOneWidget);
      expect(find.byKey(const Key('quick_access_smart')), findsOneWidget);
      expect(find.byKey(const Key('quick_access_security')), findsOneWidget);
      expect(find.byKey(const Key('quick_access_settings')), findsOneWidget);
      // Smart Rules uses the premium dimensional sapphire icon family
      // (the clock asset matches the reference's Quick Action icons).
      expect(
        find.descendant(
          of: find.byKey(const Key('quick_access_smart')),
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    'assets/home_quick_actions/qa_clock.png',
          ),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.auto_awesome), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
      // Section label preserved for existing callers/tests.
      expect(find.text(HomeScreen.phaseLabel), findsOneWidget);

      await tester.tap(find.byKey(const Key('quick_access_apps')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_access_smart')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_access_security')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_access_settings')));
      await tester.pumpAndSettle();
      expect(navigated, <int>[1, 2, 3, 4]);
    });

    testWidgets('one bottom nav, scheduling Smart icon, contrasted labels',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SmartAppLockApp());
      await tester.pumpAndSettle();

      // Exactly one navigation bar (one active indicator by construction).
      expect(find.byType(NavigationBar), findsOneWidget);
      final NavigationBar nav =
          tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(nav.destinations, hasLength(5));
      final NavigationDestination smart =
          nav.destinations[2] as NavigationDestination;
      expect((smart.selectedIcon as Icon).icon, Icons.schedule);
      expect((smart.icon as Icon).icon, Icons.schedule_outlined);

      // Inactive labels are explicitly contrasted (light theme default):
      // selected and unselected label colors must differ.
      final TextStyle? selectedStyle =
          nav.labelTextStyle?.resolve(<WidgetState>{WidgetState.selected});
      final TextStyle? unselectedStyle =
          nav.labelTextStyle?.resolve(<WidgetState>{});
      expect(selectedStyle?.color, isNotNull);
      expect(unselectedStyle?.color, isNotNull);
      expect(selectedStyle?.color, isNot(equals(unselectedStyle?.color)));
    });

    testWidgets('reduced motion: no entrance/transition animations',
        (WidgetTester tester) async {
      await pumpHome(tester, null, animationsDisabled: true);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
    });

    testWidgets('320×568 at 2× text: no overflow, content scrollable',
        (WidgetTester tester) async {
      await pumpHome(
        tester,
        null,
        size: const Size(320, 568),
        scaler: const TextScaler.linear(2),
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('quick_access_security')),
        300,
        scrollable: find.descendant(
          of: find.byKey(const Key('home_dashboard_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('quick_access_security')), findsOneWidget);
      expect(find.text(HomeScreen.phaseLabel), findsOneWidget);
    });
  });

  group('Level colors (presentation-only mapping)', () {
    test('dark fills are the approved level hexes', () {
      expect(
        AppLevelColors.fill(AppSecurityLevel.standard),
        const Color(0xFF60A5FA),
      );
      expect(
        AppLevelColors.fill(AppSecurityLevel.sensitive),
        const Color(0xFFF59E0B),
      );
      expect(
        AppLevelColors.fill(AppSecurityLevel.critical),
        const Color(0xFFF87171),
      );
    });

    test('light ink adapts for contrast on white', () {
      expect(
        AppLevelColors.ink(AppSecurityLevel.standard, Brightness.light),
        const Color(0xFF2563EB),
      );
      expect(
        AppLevelColors.ink(AppSecurityLevel.sensitive, Brightness.light),
        const Color(0xFFD97706),
      );
      expect(
        AppLevelColors.ink(AppSecurityLevel.critical, Brightness.light),
        const Color(0xFFDC2626),
      );
    });

    test('dark ink matches the dark fills', () {
      expect(
        AppLevelColors.ink(AppSecurityLevel.standard, Brightness.dark),
        AppLevelColors.fill(AppSecurityLevel.standard),
      );
      expect(
        AppLevelColors.ink(AppSecurityLevel.sensitive, Brightness.dark),
        AppLevelColors.fill(AppSecurityLevel.sensitive),
      );
      expect(
        AppLevelColors.ink(AppSecurityLevel.critical, Brightness.dark),
        AppLevelColors.fill(AppSecurityLevel.critical),
      );
    });
  });
}
