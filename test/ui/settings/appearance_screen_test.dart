// Appearance destination regression — the physical-device failure where
// opening Appearance made the Settings content disappear and unusable.
//
// Covers the required lifecycle: opening, changing, closing and
// reopening the destination, plus a narrow-width (320dp) open to prove
// the stacked option rows lay out without overflow or exceptions.
// Presentation only: no security behaviour is read or changed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/theme/theme_preference.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/ui/screens/settings/appearance_screen.dart';
import 'package:smart_app_lock/ui/screens/settings/settings_screen.dart';

void main() {
  Future<ThemePreferenceController> pumpSettings(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    AppThemePreference initial = AppThemePreference.system,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final ThemePreferenceController controller =
        ThemePreferenceController(initial: initial);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ThemePreferenceScope(
      controller: controller,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SettingsScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> openAppearance(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('settings_theme_toggle')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Appearance opens with three stacked choices, applies a change, '
      'closes and reopens without failure', (WidgetTester tester) async {
    final ThemePreferenceController controller = await pumpSettings(tester);

    // Open: the destination renders with the full option set.
    await openAppearance(tester);
    expect(find.byType(AppearanceScreen), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget); // route title
    expect(find.byKey(const Key('settings_theme_selector')), findsOneWidget);
    for (final AppThemePreference p in AppThemePreference.values) {
      final Finder option = find.byKey(Key('theme_option_${p.id}'));
      expect(option, findsOneWidget, reason: p.id);
      expect(tester.getSize(option).height, greaterThanOrEqualTo(48),
          reason: '${p.id} must keep a 48 dp target');
    }
    expect(find.text('Dark is the default.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Change: the selection applies through the genuine controller.
    await tester.tap(find.byKey(const Key('theme_option_light')));
    await tester.pumpAndSettle();
    expect(controller.value, AppThemePreference.light);
    expect(tester.takeException(), isNull);

    // Close: back returns to a fully usable Settings screen.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceScreen), findsNothing);
    expect(find.byKey(const Key('settings_theme_selector')), findsNothing);
    expect(find.byKey(const Key('settings_list')), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    // The row value reports the genuine current choice.
    expect(find.text('Light'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Reopen: the previous failure mode does not reproduce; the applied
    // choice is still the selected one.
    await openAppearance(tester);
    expect(find.byType(AppearanceScreen), findsOneWidget);
    expect(find.byKey(const Key('settings_theme_selector')), findsOneWidget);
    final Semantics light = tester.widget<Semantics>(find.descendant(
      of: find.byKey(const Key('theme_option_light')),
      matching: find.byType(Semantics),
    ));
    expect(light.properties.selected, isTrue);
    final Semantics dark = tester.widget<Semantics>(find.descendant(
      of: find.byKey(const Key('theme_option_dark')),
      matching: find.byType(Semantics),
    ));
    expect(dark.properties.selected, isFalse);
    expect(tester.takeException(), isNull);

    // And the destination still applies choices after the reopen.
    await tester.tap(find.byKey(const Key('theme_option_dark')));
    await tester.pumpAndSettle();
    expect(controller.value, AppThemePreference.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Appearance lays out fully at 320dp without overflow',
      (WidgetTester tester) async {
    await pumpSettings(tester, size: const Size(320, 800));
    await openAppearance(tester);
    expect(find.byType(AppearanceScreen), findsOneWidget);
    // Every option row stays inside the viewport width.
    for (final AppThemePreference p in AppThemePreference.values) {
      final Rect rect = tester.getRect(find.byKey(Key('theme_option_${p.id}')));
      expect(rect.left, greaterThanOrEqualTo(0), reason: p.id);
      expect(rect.right, lessThanOrEqualTo(320), reason: p.id);
    }
    expect(tester.takeException(), isNull);
  });
}
