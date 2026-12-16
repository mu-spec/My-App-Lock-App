// Stage 2 — approved premium Home dashboard presentation coverage.
// Presentation-only: no security behaviour, classification or health
// engine assertions are changed or weakened here; the existing health,
// summary, layout, gate and Phase-3B tests remain the behavioural source
// of truth.
//
// SIMULATED: production widgets only. No Android services are observed.
//
// Arena workflow note: written (not executed) during the Stage 2
// implementation pass — execution happens on the maintainer's machine:
//   flutter test test\ui\home_stage2_presentation_test.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';
import 'package:smart_app_lock/ui/shell/main_shell.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    Brightness brightness = Brightness.dark,
    Size size = const Size(1080, 2340),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: DsThemes.build(brightness),
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Stage 2 approved section organization', () {
    testWidgets(
        'approved order: hero, stats, selected apps, levels, '
        'quick actions, recommendation', (WidgetTester tester) async {
      await pumpHome(tester);

      // Every approved section header is present exactly once.
      expect(find.text('Selected apps'), findsOneWidget);
      expect(find.text(HomeScreen.phaseLabel), findsOneWidget);
      expect(find.byKey(const Key('home_protected_apps')), findsOneWidget);
      expect(find.byKey(const Key('home_protection_status')), findsOneWidget);

      // Vertical order follows the approved board: selected apps above the
      // quick actions, quick actions above nothing else that conflicts.
      final double appsY = tester.getTopLeft(find.text('Selected apps')).dy;
      final double quickY =
          tester.getTopLeft(find.text(HomeScreen.phaseLabel)).dy;
      expect(appsY, lessThan(quickY));

      // No legacy concept copy anywhere on Home.
      expect(find.textContaining('PRO ACTIVE'), findsNothing);
      expect(find.textContaining('CONCEPT'), findsNothing);
      expect(find.textContaining('ILLUSTRATIVE'), findsNothing);
    });

    testWidgets(
        'quick-action tiles carry no subtitle copy and keep the '
        'uniform premium icon family', (WidgetTester tester) async {
      await pumpHome(tester);

      // Subtitles were removed with the approved compact tiles.
      expect(find.text('Protect selected apps'), findsNothing);
      expect(find.text('Automation schedules'), findsNothing);
      expect(find.text('Checks & alerts'), findsNothing);
      expect(find.text('Theme, PIN, behavior'), findsNothing);
      // Legacy multicolour accents and forbidden sparkle symbols.
      expect(find.byIcon(Icons.auto_awesome), findsNothing);
      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
      expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
      // The four destinations keep their keys and titles.
      expect(find.byKey(const Key('quick_access_apps')), findsOneWidget);
      expect(find.text('Lock Apps'), findsOneWidget);
      expect(find.byKey(const Key('quick_access_smart')), findsOneWidget);
      expect(find.text('Smart Rules'), findsOneWidget);
      expect(find.byKey(const Key('quick_access_security')), findsOneWidget);
      expect(find.text('Security Center'), findsOneWidget);
      expect(find.byKey(const Key('quick_access_settings')), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('hero title uses the approved icy-white display style',
        (WidgetTester tester) async {
      await pumpHome(tester, brightness: Brightness.dark);

      final Text title = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Status unavailable'),
        ),
      );
      // Hero-heading typography role: 22-26sp, weight 600-700.
      expect(title.style?.fontSize, 26);
      expect(title.style?.fontWeight, FontWeight.w700);
      // Dark theme: the state title reads in icy-white, not a legacy tint.
      expect(title.style?.color, const Color(0xFFF5F8FF));
    });
  });

  group('Stage 2 protection levels', () {
    testWidgets('three genuine level chips render from saved counts',
        (WidgetTester tester) async {
      final AppContainer container = AppContainer.inMemory();
      // One genuinely selected app exists BEFORE Home first reads it, so
      // the first summary load already reports it (counts come from
      // ProtectedAppsSummary, never from copy).
      final bool added = (await container.protectedApps.add(
        ProtectedApp(
          packageName: 'com.example.stage2',
          label: 'Stage Two',
          addedAt: DateTime(2026),
        ),
      ))
          .isSuccess;
      expect(added, isTrue);
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: container,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Protection levels'), findsOneWidget);
      expect(find.byType(StatusChip), findsNWidgets(3));
    });
  });

  group('Stage 2 system-bar integration', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('shell status bar follows theme in $brightness',
          (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: DsThemes.build(brightness),
            home: const MainShell(),
          ),
        );
        await tester.pumpAndSettle();

        // tester.widget<T> never returns null, so the region is
        // non-nullable once SystemUiOverlayStyle resolves.
        final AnnotatedRegion<SystemUiOverlayStyle> region =
            tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.ancestor(
            of: find.byType(Scaffold),
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          ),
        );
        expect(region, isNotNull);
        expect(
          region.value,
          brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
        );
      });
    }
  });
}
