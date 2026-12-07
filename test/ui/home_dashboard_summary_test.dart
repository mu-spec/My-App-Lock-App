import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/rules/smart_rule.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';

Finder valueIn(String key, String value) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.text(value));

void main() {
  testWidgets('unknown counts are not fabricated as zero or a secure status',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: HomeScreen())));
    await tester.pumpAndSettle();
    expect(valueIn('home_selected_apps_count', '—'), findsOneWidget);
    expect(valueIn('home_rules_count', '—'), findsOneWidget);
    expect(valueIn('home_health_issue_count', '—'), findsOneWidget);
    expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
    expect(find.text(HealthPresentation.secureTitle), findsNothing);
  });

  testWidgets('summary reads configuration and refreshes on tab return',
      (tester) async {
    final container = AppContainer.inMemory();
    Future<void> mount(bool active) => tester.pumpWidget(AppScope(
          container: container,
          child:
              MaterialApp(home: Scaffold(body: HomeScreen(isActive: active))),
        ));
    await mount(true);
    await tester.pumpAndSettle();
    expect(valueIn('home_selected_apps_count', '0'), findsOneWidget);
    expect(valueIn('home_rules_count', '0'), findsOneWidget);
    expect(find.text(HealthPresentation.secureTitle), findsNothing);

    await mount(false);
    expect(
        (await container.protectedApps.add(ProtectedApp(
          packageName: 'com.example.private',
          label: 'Private',
          addedAt: DateTime(2026),
        )))
            .isSuccess,
        isTrue);
    expect(
        (await container.smartRules.saveRule(SmartRule(
          id: 'rule1',
          name: 'Work',
          targetPackages: ['com.example.private'],
          days: [1],
          time: const SmartRuleTime.allDay(),
          enabled: false,
        )))
            .isSuccess,
        isTrue);
    await mount(true);
    await tester.pumpAndSettle();
    expect(valueIn('home_selected_apps_count', '1'), findsOneWidget);
    // The label says saved rules, so disabled rules are included.
    expect(valueIn('home_rules_count', '1'), findsOneWidget);
    expect(find.text(HealthPresentation.secureTitle), findsNothing);

    expect(
        (await container.protectedApps.remove('com.example.private')).isSuccess,
        isTrue);
    await tester.tap(find.byKey(const Key('home_check_again')));
    await tester.pumpAndSettle();
    expect(valueIn('home_selected_apps_count', '0'), findsOneWidget);
    expect(valueIn('home_rules_count', '1'), findsOneWidget);
  });
}
