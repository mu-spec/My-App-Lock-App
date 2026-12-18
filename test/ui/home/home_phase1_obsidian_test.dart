// Phase 1 — "Obsidian & Sapphire" Home dashboard redesign coverage.
//
// Presentation-only: no security behaviour, classification or health
// engine assertions are changed or weakened here; the existing health,
// summary, layout and gate tests remain the behavioural source of truth.
//
// SIMULATED: production widgets, the in-memory container's static
// services. No Android services are observed.
//
// Arena workflow note: written (not executed) during the Phase 1
// implementation pass — execution happens on the maintainer's machine:
//   flutter test test\ui\home\home_phase1_obsidian_test.dart

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/security/credentials/biometric_options.dart';
import 'package:smart_app_lock/services/biometric_service.dart';
import 'package:smart_app_lock/services/impl/static_overlay_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_watcher_service.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_palette.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';
import 'package:smart_app_lock/ui/shell/main_shell.dart';
import 'package:smart_app_lock/utilities/result.dart';

const String _pkg = 'com.example.phase1';

class _Bio implements BiometricService {
  @override
  Future<Result<bool>> isSupported() async => Result.success(true);

  @override
  Future<Result<Set<BiometricKind>>> availableKinds() async =>
      Result.success(<BiometricKind>{BiometricKind.strong});

  @override
  Future<Result<bool>> authenticate({
    required String reason,
    BiometricOptions? options,
  }) async =>
      Result.success(false);
}

/// A healthy simulated device; [app] controls the selected-app count.
Future<AppContainer> _healthyContainer(
    {bool app = true, bool pin = true}) async {
  final AppContainer c = AppContainer.inMemory(
    biometrics: _Bio(),
    accessibilityEnabled: true,
    overlayGranted: true,
  );
  if (pin) {
    await c.auth.enrollPin('2468');
  }
  if (app) {
    await c.protectedApps.add(
      ProtectedApp(
        packageName: _pkg,
        label: 'Phase One',
        addedAt: DateTime(2026, 11, 1),
      ),
    );
  }
  (c.watcher as StaticWatcherService)
    ..protectionConfigured = app
    ..running = true
    ..accessibilityServiceConnected = true
    ..shieldArmed = true
    ..challengePending = false
    ..backgroundRestricted = false
    ..powerSaveMode = false
    ..ignoringBatteryOptimizations = false
    ..sdkInt = 34;
  return c;
}

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    HomeScreen? home,
    Brightness brightness = Brightness.dark,
    Size size = const Size(360, 800),
    TextScaler scaler = TextScaler.noScaling,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: DsThemes.build(brightness),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child!,
        ),
        home: home ?? const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Phase 1 offline composition', () {
    testWidgets('unknown state stays honest on the Obsidian surface',
        (WidgetTester tester) async {
      await pumpHome(tester);

      // Genuine unavailable copy — never a fabricated success.
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text(HealthPresentation.unavailableTitle),
        ),
        findsOneWidget,
      );
      expect(find.text('Protection On'), findsNothing);
      expect(find.text('All Good'), findsNothing);

      // Never-checked art is genuinely pending.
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
      for (final Key key in <Key>[
        const Key('home_selected_apps_count'),
        const Key('home_rules_count'),
        const Key('home_health_issue_count'),
      ]) {
        expect(
          find.descendant(of: find.byKey(key), matching: find.text('—')),
          findsOneWidget,
        );
      }

      // No check-again action when protection cannot be checked.
      expect(find.byKey(const Key('home_check_again')), findsNothing);

      // Approved background color.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color ==
                  HomePalette.dark.background,
        ),
        findsOneWidget,
      );
    });
  });

  group('Phase 1 protected composition (verified fixture)', () {
    testWidgets('verified secure state shows the approved On composition',
        (WidgetTester tester) async {
      final AppContainer c = await _healthyContainer();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder hero = find.byKey(const Key('home_protection_status'));

      // Verified-only heading with the green success indicator.
      expect(find.descendant(of: hero, matching: find.text('Protection On')),
          findsOneWidget);
      expect(
        find.descendant(
            of: hero, matching: find.byIcon(Icons.check_circle_rounded)),
        findsOneWidget,
      );
      expect(find.text('Protection Off'), findsNothing);

      // Genuine health message is preserved verbatim.
      expect(
        find.descendant(
          of: hero,
          matching:
              find.text('All protection checks passed on the last check.'),
        ),
        findsOneWidget,
      );

      // Reference actions: Manage apps primary, genuine details and
      // refresh secondaries (existing behaviour preserved).
      expect(find.descendant(of: hero, matching: find.text('Manage apps')),
          findsOneWidget);
      expect(find.descendant(of: hero, matching: find.text('View details')),
          findsOneWidget);
      expect(find.byKey(const Key('home_check_again')), findsOneWidget);

      // Approved check-mark shield artwork for the verified state.
      expect(
        find.descendant(
          of: hero,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    'assets/home_status/hero_shield_on.png',
          ),
        ),
        findsOneWidget,
      );

      // Verified active row (never shown without a verified report).
      expect(find.byKey(const Key('home_status_active_row')), findsOneWidget);
      expect(find.text('Protection is active'), findsOneWidget);
      expect(find.text('Your important apps are locked.'), findsOneWidget);
      expect(find.byKey(const Key('home_get_started')), findsNothing);

      // Genuine statistics: selected apps, saved rules, findings status.
      expect(
        find.descendant(
          of: find.byKey(const Key('home_selected_apps_count')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_rules_count')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
      final Text findings = tester.widget<Text>(find
          .descendant(
            of: find.byKey(const Key('home_health_issue_count')),
            matching: find.byType(Text),
          )
          .first);
      expect(findings.data, isNot(equals('—')),
          reason: 'a genuine report never reads as unknown');
    });

    testWidgets('attention state keeps the genuine fix action',
        (WidgetTester tester) async {
      final AppContainer c = await _healthyContainer();
      (c.watcher as StaticWatcherService).getHealthError =
          StateError('simulated bridge failure');
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Attention required'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Fix protection'),
        ),
        findsOneWidget,
      );
      expect(find.text('Protection On'), findsNothing);
      expect(find.byKey(const Key('home_status_active_row')), findsNothing);
    });

    testWidgets(
        'offline state reads as Protection Off with a genuine '
        'repair entry', (WidgetTester tester) async {
      final AppContainer c = await _healthyContainer();
      (c.overlay as StaticOverlayLockService).overlayGranted = false;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Protection Off'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Fix protection'),
        ),
        findsOneWidget,
      );
      expect(find.text('Protection On'), findsNothing);
    });
  });

  group('Phase 1 Quick Actions geometry', () {
    testWidgets(
        'all four tiles share identical width and height and '
        'keep their destinations', (WidgetTester tester) async {
      final List<int> navigated = <int>[];
      await pumpHome(
        tester,
        home: HomeScreen(onNavigate: navigated.add),
      );

      final Finder apps = find.byKey(const Key('quick_access_apps'));
      final Finder smart = find.byKey(const Key('quick_access_smart'));
      final Finder security = find.byKey(const Key('quick_access_security'));
      final Finder settings = find.byKey(const Key('quick_access_settings'));

      final Rect rApps = tester.getRect(apps);
      final Rect rSmart = tester.getRect(smart);
      final Rect rSecurity = tester.getRect(security);
      final Rect rSettings = tester.getRect(settings);

      // Exact 2×2 grid: equal widths, equal heights, reference height.
      expect(rApps.width, closeTo(rSmart.width, 0.01));
      expect(rApps.width, closeTo(rSettings.width, 0.01));
      expect(rApps.height, closeTo(rSmart.height, 0.01));
      expect(rApps.height, closeTo(rSecurity.height, 0.01));
      expect(rApps.height, greaterThanOrEqualTo(76));
      expect(rApps.height, lessThanOrEqualTo(84));
      expect(rApps.top, closeTo(rSmart.top, 0.01),
          reason: 'first row shares one baseline');
      expect(rSecurity.top, closeTo(rSettings.top, 0.01),
          reason: 'second row shares one baseline');
      expect(rApps.left, closeTo(rSecurity.left, 0.01),
          reason: 'first column shares one edge');
      expect(rSmart.left, closeTo(rSettings.left, 0.01),
          reason: 'second column shares one edge');

      await tester.tap(apps);
      await tester.pumpAndSettle();
      await tester.tap(smart);
      await tester.pumpAndSettle();
      await tester.tap(security);
      await tester.pumpAndSettle();
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(navigated, <int>[1, 2, 3, 4]);
    });
  });

  group('Phase 1 bottom navigation appearance', () {
    testWidgets('obsidian bar, sapphire indicator, contrasted labels',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: DsThemes.build(Brightness.dark),
          home: const MainShell(),
        ),
      );
      await tester.pumpAndSettle();

      final NavigationBarTheme theme =
          tester.widget<NavigationBarTheme>(find.byType(NavigationBarTheme));
      expect(theme.data.backgroundColor, HomePalette.dark.background);
      expect(theme.data.indicatorColor, HomePalette.dark.primary);

      final TextStyle? selected = theme.data.labelTextStyle
          ?.resolve(<WidgetState>{WidgetState.selected});
      final TextStyle? unselected =
          theme.data.labelTextStyle?.resolve(<WidgetState>{});
      expect(selected?.color, HomePalette.dark.textPrimary);
      expect(unselected?.color, HomePalette.dark.textSecondary);
      expect(selected?.fontSize, 12);
      expect(selected?.fontWeight, FontWeight.w500);

      final NavigationBar nav =
          tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(nav.destinations, hasLength(5));
      expect(
        nav.destinations
            .map((Widget d) => (d as NavigationDestination).label)
            .toList(),
        <String>['Home', 'Apps', 'Smart', 'Security', 'Settings'],
      );

      // Subtle top hairline on the navigation container.
      expect(
        find.ancestor(
          of: find.byType(NavigationBarTheme),
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).border?.top.color ==
                    HomePalette.dark.border,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group('Phase 1 theme variants (Light)', () {
    testWidgets('Home resolves the neutral white/graphite light variant',
        (WidgetTester tester) async {
      await pumpHome(tester, brightness: Brightness.light);
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color ==
                  HomePalette.light.background,
        ),
        findsOneWidget,
      );
      expect(find.text('Smart App Lock'), findsOneWidget);
      expect(find.byKey(const Key('home_selected_apps_count')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bottom navigation follows the light variant',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: DsThemes.build(Brightness.light),
          home: const MainShell(),
        ),
      );
      await tester.pumpAndSettle();

      final NavigationBarTheme theme =
          tester.widget<NavigationBarTheme>(find.byType(NavigationBarTheme));
      expect(theme.data.backgroundColor, HomePalette.light.background);
      expect(theme.data.indicatorColor, HomePalette.light.primary);
      final TextStyle? selected = theme.data.labelTextStyle
          ?.resolve(<WidgetState>{WidgetState.selected});
      final TextStyle? unselected =
          theme.data.labelTextStyle?.resolve(<WidgetState>{});
      expect(selected?.color, HomePalette.light.textPrimary);
      expect(unselected?.color, HomePalette.light.textSecondary);
    });
  });

  group('Phase 1 contrast (computed from the approved palette)', () {
    double luminance(Color c) {
      double channel(int value) {
        final double s = value / 255;
        return s <= 0.03928
            ? s / 12.92
            : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
      }

      return 0.2126 * channel(c.red) +
          0.7152 * channel(c.green) +
          0.0722 * channel(c.blue);
    }

    double contrast(Color a, Color b) {
      final double la = luminance(a);
      final double lb = luminance(b);
      final double hi = math.max(la, lb);
      final double lo = math.min(la, lb);
      return (hi + 0.05) / (lo + 0.05);
    }

    test('white button text meets AA across the ENTIRE gradient', () {
      // #3978F5 alone is only ≈4.05:1 with white; the filled button uses
      // the deeper brand-compatible stops — both gradient endpoints at
      // or above 4.5 keeps every interpolated point AA-compliant, while
      // the accent ink stays out of white-text fills.
      expect(contrast(Colors.white, HomePalette.buttonFill),
          greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, HomePalette.buttonFillDeep),
          greaterThanOrEqualTo(4.5));
      expect(contrast(Colors.white, HomePalette.dark.primary), lessThan(4.5));
    });

    test('light variant text meets AA on white/graphite surfaces', () {
      for (final Color surface in <Color>[
        HomePalette.light.background,
        HomePalette.light.card,
      ]) {
        expect(contrast(HomePalette.light.textPrimary, surface),
            greaterThanOrEqualTo(4.5));
        expect(contrast(HomePalette.light.textSecondary, surface),
            greaterThanOrEqualTo(4.5));
        expect(contrast(HomePalette.light.success, surface),
            greaterThanOrEqualTo(4.5));
        expect(contrast(HomePalette.light.warning, surface),
            greaterThanOrEqualTo(4.5));
        expect(contrast(HomePalette.light.danger, surface),
            greaterThanOrEqualTo(4.5));
      }
      expect(contrast(HomePalette.light.primary, HomePalette.light.card),
          greaterThanOrEqualTo(3.0));
    });

    test('primary and secondary text meet AA on Obsidian surfaces', () {
      expect(
          contrast(HomePalette.dark.textPrimary, HomePalette.dark.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(HomePalette.dark.textPrimary, HomePalette.dark.card),
          greaterThanOrEqualTo(4.5));
      expect(
          contrast(HomePalette.dark.textSecondary, HomePalette.dark.background),
          greaterThanOrEqualTo(4.5));
      expect(contrast(HomePalette.dark.textSecondary, HomePalette.dark.card),
          greaterThanOrEqualTo(4.5));
    });

    test('sapphire icon ink keeps graphical contrast on card surfaces', () {
      expect(contrast(HomePalette.dark.primary, HomePalette.dark.card),
          greaterThanOrEqualTo(3.0));
      expect(contrast(HomePalette.dark.success, HomePalette.dark.card),
          greaterThanOrEqualTo(3.0));
    });
  });

  group('Phase 1 responsive layout', () {
    for (final Size size in <Size>[
      const Size(320, 568),
      const Size(360, 800),
      const Size(390, 844),
    ]) {
      testWidgets('no overflow at ${size.width.toInt()}dp',
          (WidgetTester tester) async {
        await pumpHome(tester, size: size);
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.byKey(const Key('quick_access_security')),
          240,
          scrollable: find.descendant(
            of: find.byKey(const Key('home_dashboard_scroll')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('quick_access_security')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('200% text stacks the grid to one column without clipping',
        (WidgetTester tester) async {
      await pumpHome(
        tester,
        size: const Size(320, 568),
        scaler: const TextScaler.linear(2),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('quick_access_apps')),
        240,
        scrollable: find.descendant(
          of: find.byKey(const Key('home_dashboard_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      final Rect apps =
          tester.getRect(find.byKey(const Key('quick_access_apps')));
      final Rect smart =
          tester.getRect(find.byKey(const Key('quick_access_smart')));
      expect(apps.left, closeTo(smart.left, 0.01),
          reason: 'single-column stack at 200% text');
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(const Key('quick_access_settings')),
        240,
        scrollable: find.descendant(
          of: find.byKey(const Key('home_dashboard_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('quick_access_settings')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'three statistic columns stay EQUAL and horizontal at '
        '360dp and 390dp', (WidgetTester tester) async {
      // Item 1 (final): the row/stack decision uses the width available
      // to the cells AFTER every padding — both normal phone widths keep
      // three equal horizontal columns.
      for (final Size size in <Size>[
        const Size(360, 800),
        const Size(390, 844),
      ]) {
        await pumpHome(tester, size: size);
        final Rect a =
            tester.getRect(find.byKey(const Key('home_selected_apps_count')));
        final Rect r =
            tester.getRect(find.byKey(const Key('home_rules_count')));
        final Rect h =
            tester.getRect(find.byKey(const Key('home_health_issue_count')));
        expect(a.top, closeTo(r.top, 0.01),
            reason: '${size.width.toInt()}dp keeps row 1 on one line');
        expect(r.top, closeTo(h.top, 0.01),
            reason: '${size.width.toInt()}dp keeps row 1 on one line');
        expect(a.left, lessThan(r.left),
            reason: 'three distinct columns, left to right');
        expect(r.left, lessThan(h.left));
        expect(a.width, closeTo(r.width, 0.01),
            reason: 'columns are equal width');
        expect(r.width, closeTo(h.width, 0.01),
            reason: 'columns are equal width');
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Phase 1 palette scope (source)', () {
    String read(String path) => File(path).readAsStringSync();

    test('Obsidian palette is scoped to Home and the shell navigation', () {
      final String home = read('lib/ui/screens/home/home_screen.dart');
      final String shell = read('lib/ui/shell/main_shell.dart');
      expect(home, contains('HomePalette.of(context)'));
      expect(shell, contains('HomePalette.of(context)'));
      expect(shell, contains('HomePalette.dark.primary'));
      // Home's filled button uses the deep gradient stops (white text
      // stays ≥4.5:1 across the ENTIRE gradient).
      expect(home, contains('HomePalette.buttonFill'));
      expect(home, contains('HomePalette.buttonFillDeep'));

      // No unapproved screen adopts the new palette…
      for (final String path in <String>[
        'lib/ui/screens/apps/apps_screen.dart',
        'lib/ui/screens/smart/smart_screen.dart',
        'lib/ui/screens/security/security_screen.dart',
        'lib/ui/screens/settings/settings_screen.dart',
      ]) {
        final String screen = read(path);
        expect(screen, isNot(contains('0xFF101318')),
            reason: '$path must not adopt the Obsidian background');
        expect(screen, isNot(contains('HomePalette')),
            reason: '$path must not import the Home palette');
      }

      // …and Home/the shell drop the legacy saturated navy/electric ink.
      expect(home, isNot(contains('0xFF061638')));
      expect(home, isNot(contains('0xFF078BFF')));
      expect(shell, isNot(contains('0xFF061638')));
      expect(shell, isNot(contains('0xFF0B48E8')));

      // Approved palette hexes are present exactly.
      final String palette = read('lib/ui/screens/home/home_palette.dart');
      for (final String hex in <String>[
        '0xFF101318',
        '0xFF1B2029',
        '0xFF303844',
        '0xFF3978F5',
        '0xFFF4F6FA',
        '0xFFA7B1C0',
        // Neutral light variant + deep button stop.
        '0xFFF4F6F9',
        '0xFF5A6472',
        '0xFF2756BC',
      ]) {
        expect(palette, contains(hex));
      }

      // No uppercase status title is ever rendered from Home.
      expect(home, isNot(contains("'SECURE'")));
      expect(home, isNot(contains("'ATTENTION REQUIRED'")));
      expect(home, isNot(contains("'PROTECTION OFFLINE'")));
    });
  });

  group('Phase 1 empty state owned by the hero', () {
    testWidgets(
        'no apps: short hero copy + Choose apps, and the bottom row never '
        'repeats it', (WidgetTester tester) async {
      final AppContainer c = await _healthyContainer(app: false);
      final List<int> navigated = <int>[];
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: HomeScreen(onNavigate: navigated.add),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder hero = find.byKey(const Key('home_protection_status'));
      // Approved short copy for the genuine no-apps state.
      expect(
        find.descendant(
            of: hero, matching: find.text('No apps are locked yet')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: hero, matching: find.text('Choose apps')),
        findsOneWidget,
      );
      // "Choose apps" is never repeated across sections, and the
      // decorative active row never appears without a verified report.
      expect(find.text('Choose apps to lock and keep them private.'),
          findsNothing);
      expect(find.byKey(const Key('home_get_started')), findsNothing);
      expect(find.byKey(const Key('home_status_active_row')), findsNothing);

      await tester
          .tap(find.descendant(of: hero, matching: find.text('Choose apps')));
      await tester.pumpAndSettle();
      expect(navigated, <int>[1]);
    });
  });

  group('Phase 1 genuine Protection Off artwork (item 5)', () {
    testWidgets(
        'protection Off shows the reference padlock shield and NEVER the '
        'success-check illustration', (WidgetTester tester) async {
      // First-time setup (no PIN, no apps): configured protection is
      // unavailable — the genuine OFF state.
      final AppContainer c = await _healthyContainer(pin: false, app: false);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(isActive: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder hero = find.byKey(const Key('home_protection_status'));
      expect(find.descendant(of: hero, matching: find.text('Protection Off')),
          findsOneWidget);
      expect(find.text('Protection On'), findsNothing);

      // Reference OFF artwork: padlock shield with its subtle glow.
      expect(
        find.descendant(
          of: hero,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    'assets/home_status/hero_shield_off.png',
          ),
        ),
        findsOneWidget,
      );
      // NEVER the verified success-check shield while protection is off.
      expect(
        find.descendant(
          of: hero,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName ==
                    'assets/home_status/hero_shield_on.png',
          ),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Phase 1 bottom-row priority (item 6)', () {
    testWidgets(
        'a genuine recommendation is never suppressed by the decorative '
        'verified-active row', (WidgetTester tester) async {
      final AppContainer c = await _healthyContainer();
      // A real catalog suggestion (WhatsApp → raise to Sensitive) makes
      // the Security Center's own assessment produce a genuine item
      // while protection stays verified.
      await c.protectedApps.add(
        ProtectedApp(
          packageName: 'com.whatsapp',
          label: 'WhatsApp',
          addedAt: DateTime(2026, 11, 1),
        ),
      );
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: c,
          child: MaterialApp(
            theme: DsThemes.build(Brightness.dark),
            home: const HomeScreen(isActive: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The genuine recommendation wins the single bottom row…
      expect(find.byKey(const Key('home_recommendation')), findsOneWidget);
      // …the decorative verified-active row does NOT suppress it…
      expect(find.byKey(const Key('home_status_active_row')), findsNothing);
      expect(find.text('Protection is active'), findsNothing);
      expect(find.byKey(const Key('home_get_started')), findsNothing);
      // …and the verified state itself stays honest in the hero.
      expect(
        find.descendant(
          of: find.byKey(const Key('home_protection_status')),
          matching: find.text('Protection On'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
