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
import 'package:smart_app_lock/ui/screens/home/home_palette.dart';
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
    testWidgets('approved order: hero, statistics, quick actions',
        (WidgetTester tester) async {
      await pumpHome(tester);

      // Every approved section is present exactly once.
      expect(find.text(HomeScreen.phaseLabel), findsOneWidget);
      expect(find.byKey(const Key('home_protection_status')), findsOneWidget);
      expect(find.byKey(const Key('home_selected_apps_count')), findsOneWidget);

      // Vertical order follows the approved reference: hero above the
      // statistics card, statistics above the Quick Actions heading.
      final double heroY =
          tester.getTopLeft(find.byKey(const Key('home_protection_status'))).dy;
      final double statsY = tester
          .getTopLeft(find.byKey(const Key('home_selected_apps_count')))
          .dy;
      final double quickY =
          tester.getTopLeft(find.text(HomeScreen.phaseLabel)).dy;
      expect(heroY, lessThan(statsY));
      expect(statsY, lessThan(quickY));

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
      // Protection-status typography role: 24sp, weight 700.
      expect(title.style?.fontSize, 24);
      expect(title.style?.fontWeight, FontWeight.w700);
      // Obsidian surface: the state title reads in approved primary text.
      expect(title.style?.color, const Color(0xFFF4F6FA));
    });
  });

  group('Stage 2 statistics (genuine counts)', () {
    testWidgets('selected-app count surfaces in the statistics card',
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

      // The approved redesign removed the level-chip card from Home; the
      // genuine selected count still surfaces in the statistics card.
      expect(find.byType(StatusChip), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('home_selected_apps_count')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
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
        // Phase 1 (final): the explicit style is derived from the ACTIVE
        // HomePalette variant, so bar icons always match the ACTUALLY
        // rendered background — light icons on Obsidian, dark icons on
        // the white/graphite light variant — and the navigation-bar
        // colour and icon brightness are pinned to that surface.
        final SystemUiOverlayStyle style = region.value;
        if (brightness == Brightness.dark) {
          expect(style.statusBarIconBrightness, Brightness.light);
          expect(style.statusBarBrightness, Brightness.dark);
          expect(style.systemNavigationBarColor, HomePalette.dark.background);
          expect(style.systemNavigationBarIconBrightness, Brightness.light);
        } else {
          expect(style.statusBarIconBrightness, Brightness.dark);
          expect(style.statusBarBrightness, Brightness.light);
          expect(style.systemNavigationBarColor, HomePalette.light.background);
          expect(style.systemNavigationBarIconBrightness, Brightness.dark);
        }
      });
    }
  });
}
