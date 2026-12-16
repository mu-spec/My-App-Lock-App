import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/health/protection_health_screen.dart';
import 'package:smart_app_lock/ui/screens/security/security_screen.dart';

/// Stage 5 — prepared presentation checks for the premium Security Center
/// and protection screens. Written for the user to run on Windows;
/// NOT executed in this workspace (execution restrictions).
///
/// Covers: artwork registration, identity-palette adoption (and legacy
/// removal) across the Stage-5 sources, the approved Center organization
/// (hero → assessment detail → Protection → Access and defense →
/// recommendations → Authentication → permissions → re-lock), the 48 dp
/// grace-period choices, the Advanced protection route artwork, and the
/// Protection Health screen's preserved keys.
void main() {
  final List<String> stage5Sources = <String>[
    'lib/ui/screens/security/security_screen.dart',
    'lib/ui/screens/security/security_center_section.dart',
    'lib/ui/screens/security/advanced_protection_screen.dart',
    'lib/ui/screens/security/intruder_settings_screen.dart',
    'lib/ui/screens/security/security_timeline_screen.dart',
    'lib/ui/screens/security/security_timeline_detail_screen.dart',
    'lib/ui/screens/health/protection_health_screen.dart',
    'lib/ui/widgets/secondary_screen_background.dart',
  ];

  const List<String> legacy = <String>[
    '0xFF0B2234',
    '0xFF071222',
    '0xFFF2F8FA',
    '0xFFF3F5FB',
    '0xFF102C40',
    '0xFF315263',
    '0xFFD3E2E8',
    '0xFF0C3C43',
    '0xFF102838',
    '0xFFE0F5EF',
    '0xFFF8FCFC',
    '0xFF10283A',
    '0xFF284557',
    '0xFFD6E2E7',
    '0xFF36E7CD',
    '0xFF007F78',
  ];

  test('art_security_shield exists and is registered in pubspec', () {
    final File art = File('assets/premium_3d/art_security_shield.png');
    expect(art.existsSync(), isTrue,
        reason: 'production artwork must be in the repository');
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('assets/premium_3d/art_security_shield.png'));
  });

  test('Stage 5 sources use the identity palette and no legacy colors', () {
    for (final String path in stage5Sources) {
      final String source = File(path).readAsStringSync();
      for (final String hex in legacy) {
        expect(source.contains(hex), isFalse,
            reason: '$path still contains legacy color $hex');
      }
    }
    final String center =
        File('lib/ui/screens/security/security_center_section.dart')
            .readAsStringSync();
    expect(center, contains('0xFF0A1D43'), reason: 'hero surface color');
    expect(center, contains('art_security_shield.png'),
        reason: 'the hero uses the approved shield artwork');
    final String screen =
        File('lib/ui/screens/security/security_screen.dart').readAsStringSync();
    expect(screen, contains('0xFF061638'), reason: 'background surface');
    expect(screen, contains('0xFF030D27'), reason: 'background deep');
    expect(screen, contains('_SecurityOverviewNav'),
        reason: 'grouped Protection / Access navigation exists');
    expect(screen, contains('_GraceOption'),
        reason: 'premium responsive grace choices exist');
  });

  testWidgets('Security Center organization follows the approved order',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SecurityScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder hero = find.byKey(const Key('security_overview_hero'));
    final Finder shield = find.descendant(
        of: hero, matching: find.byType(Image)); // approved shield artwork
    final Finder details = find.text('View protection details');
    final Finder protection = find.descendant(
        of: find.byType(DsSectionTitle), matching: find.text('Protection'));
    final Finder access = find.descendant(
        of: find.byType(DsSectionTitle),
        matching: find.text('Access and defense'));
    final Finder healthCard = find.byKey(const Key('security_center_health'));
    final Finder scoreCard = find.byKey(const Key('security_center_score'));
    final Finder recs =
        find.byKey(const Key('security_center_recommendations'));
    final Finder authHeading = find.text('Authentication');
    final Finder permissionsHeading = find.text('App lock permissions');
    final Finder relockHeading = find.text('Re-lock');
    final Finder grace = find.byKey(const Key('grace_selector'));

    expect(hero, findsOneWidget);
    expect(shield, findsOneWidget);
    expect(details, findsOneWidget);
    expect(protection, findsOneWidget);
    expect(access, findsOneWidget);
    expect(healthCard, findsOneWidget);
    expect(scoreCard, findsOneWidget);
    expect(recs, findsOneWidget);
    expect(authHeading, findsOneWidget);
    expect(permissionsHeading, findsOneWidget);
    expect(relockHeading, findsOneWidget);
    expect(grace, findsOneWidget);

    final double heroY = tester.getTopLeft(hero).dy;
    final double healthY = tester.getTopLeft(healthCard).dy;
    final double scoreY = tester.getTopLeft(scoreCard).dy;
    final double protectionY = tester.getTopLeft(protection).dy;
    final double accessY = tester.getTopLeft(access).dy;
    final double recsY = tester.getTopLeft(recs).dy;
    final double authY = tester.getTopLeft(authHeading).dy;
    final double permissionsY = tester.getTopLeft(permissionsHeading).dy;
    final double relockY = tester.getTopLeft(relockHeading).dy;

    expect(heroY, lessThan(healthY), reason: 'hero precedes the detail cards');
    expect(healthY, lessThan(scoreY), reason: 'health precedes the score');
    expect(scoreY, lessThan(protectionY),
        reason: 'assessment detail precedes the Protection section');
    expect(protectionY, lessThan(accessY),
        reason: 'Protection precedes Access and defense');
    expect(accessY, lessThan(recsY),
        reason: 'recommendations follow the navigation sections');
    expect(recsY, lessThan(authY),
        reason: 'the Authentication controls follow the Center');
    expect(authY, lessThan(permissionsY),
        reason: 'Authentication precedes App lock permissions');
    expect(permissionsY, lessThan(relockY),
        reason: 'App lock permissions precede Re-lock');

    // All four grace choices render as separate, fully sized options.
    for (final String label in <String>[
      'Immediate',
      '30 seconds',
      '1 minute',
      '5 minutes',
    ]) {
      final Finder option =
          find.descendant(of: grace, matching: find.text(label));
      expect(option, findsOneWidget, reason: label);
      expect(tester.getSize(option).height, greaterThanOrEqualTo(48),
          reason: '$label must keep a 48 dp target');
      expect(tester.getSize(option).width, greaterThanOrEqualTo(88),
          reason: '$label must stay fully readable');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Advanced protection opens with artwork and preserved rows; '
      'Protection Health keeps its keys', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SecurityScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder advanced = find.byKey(const Key('security_shortcut_advanced'));
    await tester.ensureVisible(advanced);
    await tester.pumpAndSettle();
    await tester.tap(advanced);
    await tester.pumpAndSettle();
    expect(find.text('Advanced protection'), findsOneWidget);
    expect(find.byKey(const Key('intruder_photo_switch')), findsOneWidget);
    expect(find.byKey(const Key('intruder_alarm_switch')), findsOneWidget);
    expect(find.byKey(const Key('intruder_settings_row')), findsOneWidget);
    expect(find.byKey(const Key('security_timeline_row')), findsOneWidget);
    expect(find.byType(Image), findsWidgets,
        reason: 'the approved Stage-2 artwork heads the screen');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const ProtectionHealthScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('health_details_status')), findsOneWidget);
    expect(find.byKey(const Key('health_check_again')), findsOneWidget);
    expect(find.byKey(const Key('health_scope_note')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
