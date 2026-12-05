import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

void main() {
  const old = AppEntry(packageName: 'com.old', label: 'Old App');
  const added = AppEntry(packageName: 'com.new', label: 'New App');
  const another = AppEntry(packageName: 'com.other', label: 'Other App');

  Future<void> pumpApps(WidgetTester tester, AppContainer c) async {
    await tester.pumpWidget(AppScope(
      container: c,
      child: const MaterialApp(home: Scaffold(body: AppsScreen())),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const Key('apps_extra_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('baseline, new app badge, review and persisted acknowledgement',
      (tester) async {
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpApps(tester, c);
    await choose(tester, 'New apps to review');
    expect(find.text('No new apps to review'), findsOneWidget);
    apps.add(added);
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    expect(find.text('New App'), findsOneWidget);
    expect(find.text('Old App'), findsNothing);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
    await tester.tap(find.byKey(const Key('apps_mark_reviewed')));
    await tester.pumpAndSettle();
    expect(find.text('No new apps to review'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpApps(tester, c);
    await choose(tester, 'New apps to review');
    expect(find.text('No new apps to review'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
  });

  testWidgets('only shown search results are marked reviewed', (tester) async {
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpApps(tester, c);
    apps.addAll([added, another]);
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('apps_new_badge')), findsOneWidget);
    await tester.tap(find.byKey(const Key('apps_new_badge')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'New');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_mark_reviewed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_search_clear')));
    await tester.pumpAndSettle();
    expect(find.text('Other App'), findsOneWidget);
    expect(find.text('New App'), findsNothing);
  });

  testWidgets('saved security levels combine with status and search',
      (tester) async {
    final c = AppContainer.inMemory(apps: [old, added, another]);
    await c.protectedApps.add(ProtectedApp(
      packageName: old.packageName,
      label: old.label,
      addedAt: DateTime(2026),
      securityLevel: AppSecurityLevel.critical,
    ));
    await c.protectedApps.add(ProtectedApp(
      packageName: added.packageName,
      label: added.label,
      addedAt: DateTime(2026),
      securityLevel: AppSecurityLevel.sensitive,
    ));
    await pumpApps(tester, c);
    await choose(tester, 'Saved level: Critical');
    expect(find.text('Old App'), findsOneWidget);
    expect(find.text('New App'), findsNothing);
    expect(find.text('Other App'), findsNothing);
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'New');
    await tester.pumpAndSettle();
    expect(find.text('Old App'), findsNothing);
    await tester.tap(find.byKey(const Key('apps_search_clear')));
    await tester.pumpAndSettle();
    final unprotected = find.descendant(
      of: find.byType(DsSegmented<AppsFilter>),
      matching: find.text('Unprotected'),
    );
    await tester.tap(unprotected);
    await tester.pumpAndSettle();
    expect(find.text('No apps at this saved level'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull!.length, 2);
  });
}
