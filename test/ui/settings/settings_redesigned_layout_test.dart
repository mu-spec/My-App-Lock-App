import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/app/theme/theme_preference.dart';
import 'package:smart_app_lock/ui/screens/settings/settings_screen.dart';
import 'package:smart_app_lock/ui/screens/settings/about_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('settings remains usable at 320 dp and 2x text in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = ThemePreferenceController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(ThemePreferenceScope(
        controller: controller,
        child: MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 720),
                padding: EdgeInsets.only(top: 24),
                textScaler: TextScaler.linear(2)),
            child: const Scaffold(body: SettingsScreen()),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text(SettingsScreen.description)).dy,
          greaterThanOrEqualTo(24));
      await tester.scrollUntilVisible(find.text('Notifications'), 120,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
          find.byKey(const Key('settings_theme_toggle')), -120,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_theme_toggle')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('theme_option_dark')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_option_dark')));
      await tester.pumpAndSettle();
      expect(controller.value, AppThemePreference.dark);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('settings_about')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_about')));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
