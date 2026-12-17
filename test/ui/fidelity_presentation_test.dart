// Physical-device design-fidelity presentation coverage.
//
// Prepared (not executed) during the fidelity pass; run on the
// maintainer's machine with:
//   flutter test test\ui\fidelity_presentation_test.dart
//
// Presentation only — no security behaviour, classification, health
// engine or persistence assertion is changed or weakened here. The
// existing behavioural suites remain the source of truth. Source-level
// pins assert the presence of the approved reorganizations without
// asserting render pixels (rendering is verified on the device).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/theme/theme_preference.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';

void main() {
  group('Default theme (fresh install = approved Dark identity)', () {
    test('absent preference read resolves to dark', () async {
      expect(await AppThemePreference.load(null), AppThemePreference.dark);
    });
  });

  group('Home hero responsive composition', () {
    Future<void> pumpHome(WidgetTester tester, Size size,
        {TextScaler scaler = TextScaler.noScaling}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: DsThemes.build(Brightness.dark),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: scaler),
            child: child!,
          ),
          home: const HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder heroArt() => find.byWidgetPredicate(
          (Widget widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName.contains('home_status'),
        );

    testWidgets('360 dp phone: status art sits alongside the status copy',
        (WidgetTester tester) async {
      await pumpHome(tester, const Size(360, 900));
      expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
      expect(heroArt(), findsWidgets);
      // Side-by-side composition: the art is inside a Row with the copy.
      expect(
        find.ancestor(of: heroArt().first, matching: find.byType(Row)),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 dp phone: stacked hero renders without overflow',
        (WidgetTester tester) async {
      await pumpHome(tester, const Size(320, 900));
      expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
      expect(heroArt(), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2x text scale at 360 dp: no overflow, copy still present',
        (WidgetTester tester) async {
      await pumpHome(tester, const Size(360, 900),
          scaler: const TextScaler.linear(2));
      expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Approved reorganizations are present in source', () {
    String read(String path) => File(path).readAsStringSync();

    test('Security Center: compact overview + dedicated destinations', () {
      final String screen =
          read('lib/ui/screens/security/security_screen.dart');
      // No expandable-panel remnant: detail controls live on routes.
      expect(screen, isNot(contains('_SecurityDetailsToggle')));
      expect(screen, isNot(contains('_detailsExpanded')));
      // Three dedicated destinations reuse the screen's own builders.
      expect(screen, contains('_buildAuthenticationSection'));
      expect(screen, contains('_buildPermissionsSection'));
      expect(screen, contains('_buildRelockSection'));
      expect(screen, contains('SecurityDetailDestination('));
      // Overview rows navigate (board labels).
      expect(screen, contains("label: 'App Lock Permissions',"));
      expect(screen, contains("label: 'Lock Timing',"));
      expect(screen, contains("label: 'Authentication',"));
      // The full assessment stack moved off the overview.
      final String section =
          read('lib/ui/screens/security/security_center_section.dart');
      expect(section, contains('_openAssessmentDetails'));
      expect(section, contains('_buildAssessmentDetail'));
      expect(section, contains('if (widget.overviewNavigation == null)'));
    });

    test('Smart: calendar artwork positioned alongside the heading', () {
      final String smart = read('lib/ui/screens/smart/smart_screen.dart');
      expect(smart, contains('crossAxisAlignment: CrossAxisAlignment.start'));
      expect(smart, contains("assets/premium_3d/art_smart_rules.png"));
      // Compact alongside-art sizing — no standalone 118dp block.
      expect(smart, isNot(contains('height: 118')));
    });

    test('Theme: accessible action-link foreground on TextButtons', () {
      final String theme = read('lib/design_system/ds_theme.dart');
      expect(theme, contains('textButtonTheme'));
      expect(theme, contains('palette.info'));
    });

    test('Nav: compact rounded-square selected indicator', () {
      final String shell = read('lib/ui/shell/main_shell.dart');
      expect(shell, contains('class _CompactNavIndicator'));
      expect(shell, contains('indicatorShape: const _CompactNavIndicator()'));
    });

    test('Home: fit-based hero gate (not a fixed 360dp inner width)', () {
      final String home = read('lib/ui/screens/home/home_screen.dart');
      expect(home, contains('>= 270'));
      expect(home, contains('!largeText'));
    });
  });
}
