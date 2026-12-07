import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/rules/smart_rule.dart';
import 'package:smart_app_lock/ui/screens/smart/profiles_screen.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_rule_editor_screen.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_screen.dart';
import 'package:smart_app_lock/ui/widgets/app_icon.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
        'rules and profiles navigation preserves saved settings in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = AppContainer.inMemory(apps: const [
        AppEntry(packageName: 'example.bank', label: 'Bank'),
      ]);
      expect(
          (await container.protectedApps.add(ProtectedApp(
            packageName: 'example.bank',
            label: 'Bank',
            addedAt: DateTime(2026),
          )))
              .isSuccess,
          isTrue);
      final rule = SmartRule(
        id: 'work',
        name: 'Work',
        targetPackages: ['example.bank'],
        days: [1],
        time: const SmartRuleTime.allDay(),
        action: SmartRuleAction.critical,
      );
      expect((await container.smartRules.saveRule(rule)).isSuccess, isTrue);
      await tester.pumpWidget(AppScope(
        container: container,
        child: MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: const Scaffold(body: SmartScreen()),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('smart_rule_work')), findsOneWidget);
      final icon = find.byKey(const Key('smart_rule_app_icon_work'));
      expect(icon, findsOneWidget);
      expect(tester.widget<AppIcon>(icon).packageName, 'example.bank');
      expect(find.byKey(const Key('smart_toggle_work')), findsOneWidget);
      await tester.tap(find.byKey(const Key('smart_profiles_shortcut')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfilesScreen), findsOneWidget);
      expect((await container.smartRules.getRules()).valueOrNull, [rule]);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('smart_create')));
      await tester.tap(find.byKey(const Key('smart_create')));
      await tester.pumpAndSettle();
      expect(find.byType(SmartRuleEditorScreen), findsOneWidget);
      expect(find.byKey(const Key('smart_app_example.bank')), findsOneWidget);
      expect((await container.smartRules.getRules()).valueOrNull, [rule]);
      expect(tester.takeException(), isNull);
    });
  }
}
