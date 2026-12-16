import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_unlock_screen.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_unlock_screen.dart';

/// Stage 7 — prepared presentation checks for the operational
/// authentication screens. Written for the user to run on Windows;
/// NOT executed in this workspace (execution restrictions).
///
/// Covers: artwork registration, identity-palette adoption (with the
/// approved onboarding branches preserved), the compact protected-app
/// identity header, premium keypad targets, and the pattern grid's
/// premium style. All behavioral/security assertions stay in the
/// existing suites (pin/pattern/lock-challenge), which are unchanged.
void main() {
  final List<String> stage7Sources = <String>[
    'lib/ui/screens/pin/pin_unlock_screen.dart',
    'lib/ui/screens/pin/pin_setup_screen.dart',
    'lib/ui/screens/pattern/pattern_unlock_screen.dart',
    'lib/ui/screens/pattern/pattern_setup_screen.dart',
    'lib/design_system/widgets/ds_pin_pad.dart',
    'lib/design_system/widgets/ds_pin_dots.dart',
    'lib/design_system/widgets/ds_pattern_grid.dart',
  ];

  const List<String> legacy = <String>[
    '0xFF0B2234',
    '0xFFF2F8FA',
    '0xFFF3F5FB',
    '0xFF102C40',
    '0xFF315263',
    '0xFFD3E2E8',
  ];

  test('Stage 7 artwork exists and is registered in pubspec', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    for (final String asset in <String>[
      'assets/premium_3d/art_fingerprint.png',
      'assets/illustrations/shield_padlock_hero_light.png',
      'assets/premium_3d/art_theme_appearance.png',
    ]) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
      expect(pubspec, contains(asset), reason: '$asset must be registered');
    }
  });

  test(
      'Stage 7 sources use the identity palette; onboarding branches '
      'stay on their approved surfaces', () {
    for (final String path in stage7Sources) {
      final String source = File(path).readAsStringSync();
      for (final String hex in legacy) {
        expect(source.contains(hex), isFalse,
            reason: '$path still contains legacy color $hex');
      }
    }
    final String pinSetup =
        File('lib/ui/screens/pin/pin_setup_screen.dart').readAsStringSync();
    // The onboarding branch keeps its approved midnight surface.
    expect(pinSetup, contains('PremiumTokens.background'));
    expect(pinSetup, contains('0xFF061638'), reason: 'operational app bar');
    final String patternSetup =
        File('lib/ui/screens/pattern/pattern_setup_screen.dart')
            .readAsStringSync();
    expect(patternSetup, contains('GroupTwoBackground.gradient'),
        reason: 'onboarding gradient preserved');
    // 0x071222 may remain ONLY as the preserved onboarding app-bar branch.
    final int legacyAppBars = '0xFF071222'.allMatches(patternSetup).length;
    expect(legacyAppBars, 1,
        reason: 'exactly the onboarding app-bar branch remains');
    final String unlock =
        File('lib/ui/screens/pin/pin_unlock_screen.dart').readAsStringSync();
    expect(unlock, contains('shield_padlock_hero_light.png'),
        reason: 'identity artwork uses the light-mode-safe variant');
    expect(unlock, contains('art_fingerprint.png'),
        reason: 'biometric presentation artwork');
    expect(unlock, contains('showKeyBackground: true'),
        reason: 'premium keypad surfaces');
    expect(unlock, contains('MediaQuery.disableAnimationsOf'),
        reason: 'entrance motion respects reduced motion');
    final String patternUnlock =
        File('lib/ui/screens/pattern/pattern_unlock_screen.dart')
            .readAsStringSync();
    expect(patternUnlock, contains('premiumStyle: true'),
        reason: 'premium pattern grid on the unlock screen');
    expect(patternUnlock, contains('shield_padlock_hero_light.png'));
  });

  testWidgets('PIN unlock: identity header, instruction and 48 dp keys',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final AppContainer container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await container.auth.enrollPin('1234');
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const PinUnlockScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Enter your 4-digit PIN'), findsOneWidget);
    expect(find.text('Smart App Lock'), findsOneWidget);
    expect(find.byType(Image), findsWidgets,
        reason: 'approved lock artwork is shown');
    expect(find.byKey(const Key('pin_key_5')), findsOneWidget);
    final Size key = tester.getSize(find.byKey(const Key('pin_key_5')));
    expect(key.width, greaterThanOrEqualTo(48));
    expect(key.height, greaterThanOrEqualTo(48));
    expect(find.byKey(const Key('pin_key_backspace')), findsOneWidget);
    // Dots exist for the configured length.
    expect(find.byType(AnimatedContainer), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pattern unlock: identity header, hint and premium grid',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final AppContainer container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await container.auth.enrollPattern(const <int>[1, 2, 3, 6]);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const PatternUnlockScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text(PatternUnlockScreen.readyHint), findsOneWidget);
    expect(find.text('Smart App Lock'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(find.byType(DsPatternGrid), findsOneWidget);
    expect(find.text(PatternUnlockScreen.clearLabel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
