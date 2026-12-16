import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/rules/smart_rule.dart';
import 'package:smart_app_lock/ui/screens/smart/profiles_screen.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_rule_presentation.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_screen.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_wide_button.dart';

/// Stage 4 — prepared presentation checks for the premium Smart Rules and
/// Security Profiles experience. Written for the user to run on Windows;
/// NOT executed in this workspace (execution restrictions).
///
/// Covers: artwork registration, legacy palette removal from the Smart
/// sources, the approved screen order (header → artwork → explanation →
/// navigation → active-profile summary → rule cards → create), the >=48 dp
/// primary buttons, and the Profiles summary/list/create ordering.
void main() {
  final List<String> smartSources = <String>[
    'lib/ui/screens/smart/smart_screen.dart',
    'lib/ui/screens/smart/profiles_screen.dart',
    'lib/ui/screens/smart/smart_rule_editor_screen.dart',
    'lib/ui/screens/smart/profile_editor_screen.dart',
    'lib/ui/screens/smart/smart_wide_button.dart',
    'lib/ui/widgets/secondary_screen_background.dart',
  ];

  // Stage-2/4 legacy presentation (teal family + old gradients). These must
  // not appear anywhere in the Smart sources anymore.
  const List<String> legacy = <String>[
    '0xFF0B2234',
    '0xFF071222',
    '0xFFF2F8FA',
    '0xFFF3F5FB',
    '0xFF102C40',
    '0xFF315263',
    '0xFFD3E2E8',
    '0xFF0E3A4A',
    '0xFF102A3C',
    '0xFF305367',
    '0xFF36E7CD',
    '0xFF007F78',
  ];

  // Approved onboarding-identity colors that must be present.
  const List<String> identity = <String>[
    '0xFF061638',
    '0xFF030D27',
    '0xFF0A1D43',
    '0xFF183A70',
    '0xFFF2F6FC',
    '0xFFECEFF8',
  ];

  test('art_smart_rules exists and is registered in pubspec', () {
    final File art = File('assets/premium_3d/art_smart_rules.png');
    expect(art.existsSync(), isTrue,
        reason: 'production artwork must be in the repository');
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('assets/premium_3d/art_smart_rules.png'));
  });

  test('Smart sources carry the identity palette and no legacy colors', () {
    for (final String path in smartSources) {
      final String source = File(path).readAsStringSync();
      for (final String hex in legacy) {
        expect(source.contains(hex), isFalse,
            reason: '$path still contains legacy color $hex');
      }
    }
    // Identity colors are used by the screens themselves (the shared
    // background widget and both list screens).
    final String smartScreen =
        File('lib/ui/screens/smart/smart_screen.dart').readAsStringSync();
    for (final String hex in <String>[
      '0xFF061638',
      '0xFF030D27',
      '0xFF0A1D43',
      '0xFF183A70',
      '0xFFF2F6FC',
      '0xFFECEFF8',
    ]) {
      expect(smartScreen.contains(hex), isTrue,
          reason: 'smart_screen.dart should use identity color $hex');
    }
    final String background =
        File('lib/ui/widgets/secondary_screen_background.dart')
            .readAsStringSync();
    for (final String hex in identity) {
      expect(background.contains(hex), isTrue,
          reason: 'secondary background should use identity color $hex');
    }
  });

  testWidgets('Smart screen order: artwork before navigation, create last',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory(apps: const <AppEntry>[
      AppEntry(packageName: 'example.bank', label: 'Bank'),
    ]);
    addTearDown(container.capabilityMonitor.dispose);
    expect(
        (await container.protectedApps.add(ProtectedApp(
          packageName: 'example.bank',
          label: 'Bank',
          addedAt: DateTime(2026),
        )))
            .isSuccess,
        isTrue);
    expect(
        (await container.smartRules.saveRule(SmartRule(
          id: 'work',
          name: 'Work',
          targetPackages: const <String>['example.bank'],
          days: const <int>[1],
          time: const SmartRuleTime.allDay(),
          action: SmartRuleAction.critical,
        )))
            .isSuccess,
        isTrue);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SmartScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder heading = find.text(SmartRuleText.heading);
    final Finder hero = find.byType(Image).first;
    final Finder description = find.text(SmartScreen.description);
    final Finder tabs = find.byKey(const Key('smart_profiles_shortcut'));
    final Finder profileCard = find.byKey(const Key('smart_profile_card'));
    final Finder ruleCard = find.byKey(const Key('smart_rule_work'));
    final Finder create = find.byKey(const Key('smart_create'));

    expect(heading, findsOneWidget);
    expect(hero, findsOneWidget);
    expect(description, findsOneWidget);
    expect(tabs, findsOneWidget);
    expect(profileCard, findsOneWidget);
    expect(ruleCard, findsOneWidget);
    expect(create, findsOneWidget);
    expect(find.byType(SmartWideButton), findsOneWidget);

    final double headingY = tester.getTopLeft(heading).dy;
    final double heroY = tester.getTopLeft(hero).dy;
    final double descriptionY = tester.getTopLeft(description).dy;
    final double tabsY = tester.getTopLeft(tabs).dy;
    expect(heroY, greaterThan(headingY), reason: 'artwork follows the header');
    expect(descriptionY, greaterThan(heroY),
        reason: 'explanation follows the artwork');
    expect(tabsY, greaterThan(descriptionY),
        reason: 'navigation follows the explanation');

    // The active-profile summary (with its Change action) precedes the saved
    // rule cards, and the primary Create action comes after the cards.
    await tester.ensureVisible(profileCard);
    await tester.pumpAndSettle();
    await tester.ensureVisible(ruleCard);
    await tester.pumpAndSettle();
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    final double profileY = tester.getTopLeft(profileCard).dy;
    final double ruleY = tester.getTopLeft(ruleCard).dy;
    final double createY = tester.getTopLeft(create).dy;
    expect(profileY, lessThan(ruleY),
        reason: 'active-profile summary precedes the rule cards');
    expect(ruleY, lessThan(createY),
        reason: 'Create Smart Rule follows the saved rule cards');
    expect(find.byKey(const Key('smart_profile_change')), findsOneWidget);

    // Primary actions meet the 48 dp touch-target floor.
    expect(tester.getSize(create).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profiles screen: summary above tiles, create at the end',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory(apps: const <AppEntry>[
      AppEntry(packageName: 'example.bank', label: 'Bank'),
    ]);
    addTearDown(container.capabilityMonitor.dispose);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: ProfilesScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    final Finder summary = find.byKey(const Key('profile_active_summary'));
    final Finder tile = find.byKey(const Key('profile_tile_normal'));
    final Finder create = find.byKey(const Key('profile_new'));
    expect(summary, findsOneWidget);
    expect(tile, findsOneWidget);
    expect(create, findsOneWidget);
    expect(
        find.byKey(const Key('profile_active_summary_status')), findsOneWidget);

    final double summaryY = tester.getTopLeft(summary).dy;
    final double tileY = tester.getTopLeft(tile).dy;
    final double createY = tester.getTopLeft(create).dy;
    expect(summaryY, lessThan(tileY),
        reason: 'active-profile summary precedes the available profiles');
    expect(tileY, lessThan(createY),
        reason: 'the new-profile action follows the list');
    expect(tester.getSize(create).height, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });
}
