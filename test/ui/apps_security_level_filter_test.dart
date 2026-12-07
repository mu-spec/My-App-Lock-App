import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_local_database.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

// Host-side widget tests with in-memory stores and simulated platform services.
const _apps = <AppEntry>[
  AppEntry(packageName: 'example.alpha', label: 'Alpha'),
  AppEntry(packageName: 'example.bravo', label: 'Bravo'),
  AppEntry(packageName: 'example.charlie', label: 'Charlie'),
  AppEntry(packageName: 'example.delta', label: 'Delta'),
];

class _CountingDatabase extends InMemoryLocalDatabase {
  int protectionWrites = 0;
  int levelWrites = 0;

  @override
  Future<void> saveProtectedApp(ProtectedApp app) async {
    protectionWrites++;
    await super.saveProtectedApp(app);
  }

  @override
  Future<void> removeProtectedApp(String packageName) async {
    protectionWrites++;
    await super.removeProtectedApp(packageName);
  }

  @override
  Future<bool> updateProtectedAppSecurityLevel(
      String packageName, AppSecurityLevel level) async {
    levelWrites++;
    return super.updateProtectedAppSecurityLevel(packageName, level);
  }
}

Future<void> _pumpApps(WidgetTester tester, AppContainer container) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: container,
    child: const MaterialApp(home: Scaffold(body: AppsScreen())),
  ));
  await tester.pumpAndSettle();
}

Future<void> _chooseLevel(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('apps_extra_filter')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _chooseStatus(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(DsSegmented<AppsFilter>),
    matching: find.text(label),
  ));
  await tester.pumpAndSettle();
}

Finder _tile(String package) => find.byKey(Key('app_tile_$package'));

void _expectVisible(Set<String> visible) {
  for (final app in _apps) {
    expect(_tile(app.packageName),
        visible.contains(app.packageName) ? findsOneWidget : findsNothing,
        reason: app.packageName);
  }
}

Future<void> _add(AppContainer c, AppEntry app, AppSecurityLevel level) async {
  final result = await c.protectedApps.add(ProtectedApp(
    packageName: app.packageName,
    label: app.label,
    addedAt: DateTime(2026),
    securityLevel: level,
  ));
  expect(result.isSuccess, isTrue);
}

void main() {
  testWidgets('all levels exclude other levels and filtering is read-only',
      (tester) async {
    final db = _CountingDatabase();
    final c = AppContainer.inMemory(apps: _apps, database: db);
    await _add(c, _apps[0], AppSecurityLevel.standard);
    await _add(c, _apps[1], AppSecurityLevel.sensitive);
    await _add(c, _apps[2], AppSecurityLevel.critical);
    await _pumpApps(tester, c);
    final protectionWrites = db.protectionWrites;
    final levelWrites = db.levelWrites;

    // All apps includes unprotected apps; Protected plus All apps shows all
    // three protected levels, not just a selected level.
    _expectVisible(
        {'example.alpha', 'example.bravo', 'example.charlie', 'example.delta'});
    await _chooseStatus(tester, 'Protected');
    _expectVisible({'example.alpha', 'example.bravo', 'example.charlie'});
    await _chooseStatus(tester, 'All');

    for (final pair in <(String, String)>[
      ('Saved level: Standard', 'example.alpha'),
      ('Saved level: Sensitive', 'example.bravo'),
      ('Saved level: Critical', 'example.charlie'),
    ]) {
      await _chooseLevel(tester, pair.$1);
      _expectVisible(
          {pair.$2}); // Explicitly excludes both other levels and Delta.
    }

    await _chooseLevel(tester, 'Saved level: Sensitive');
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'brav');
    await tester.pumpAndSettle();
    _expectVisible({'example.bravo'});
    await _chooseStatus(tester, 'Unprotected');
    _expectVisible({});
    expect(find.text(AppsScreen.noMatchTitle), findsOneWidget);
    await _chooseStatus(tester, 'Protected');
    _expectVisible({'example.bravo'});
    await tester.tap(find.byKey(const Key('apps_search_clear')));
    await tester.pumpAndSettle();
    await _chooseLevel(tester, 'All apps');
    _expectVisible({'example.alpha', 'example.bravo', 'example.charlie'});

    expect(db.protectionWrites, protectionWrites);
    expect(db.levelWrites, levelWrites);
    final saved = (await c.protectedApps.getProtectedApps()).valueOrNull!;
    expect({
      for (final app in saved) app.packageName: app.securityLevel
    }, {
      'example.alpha': AppSecurityLevel.standard,
      'example.bravo': AppSecurityLevel.sensitive,
      'example.charlie': AppSecurityLevel.critical,
    });
    expect((await c.protectedApps.isProtected('example.delta')).valueOrNull,
        isFalse);
  });

  testWidgets('each empty level shows the saved-level empty state',
      (tester) async {
    final c = AppContainer.inMemory(apps: [_apps[3]]);
    await _pumpApps(tester, c);
    for (final label in <String>[
      'Saved level: Standard',
      'Saved level: Sensitive',
      'Saved level: Critical',
    ]) {
      await _chooseLevel(tester, label);
      expect(find.text('No apps at this saved level'), findsOneWidget,
          reason: label);
      expect(
          find.text(
              'Only protected apps with the selected saved level are shown.'),
          findsOneWidget,
          reason: label);
      expect(_tile('example.delta'), findsNothing, reason: label);
      expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
    }
  });

  testWidgets(
      'active level refreshes after external protection and PIN unprotect',
      (tester) async {
    final c = AppContainer.inMemory(apps: [_apps[0]]);
    expect((await c.auth.enrollPin('1234')).isSuccess, isTrue);
    await _pumpApps(tester, c);
    await _chooseLevel(tester, 'Saved level: Standard');
    expect(find.text('No apps at this saved level'), findsOneWidget);
    expect(_tile('example.alpha'), findsNothing);

    // Unprotected rows are hidden by a level filter. Simulate a user adding
    // protection elsewhere, then resume the same screen with the filter active.
    await _add(c, _apps[0], AppSecurityLevel.standard);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Saved level: Standard'), findsOneWidget);
    expect(_tile('example.alpha'), findsOneWidget);
    expect((await c.protectedApps.isProtected('example.alpha')).valueOrNull,
        isTrue);

    // The actual switch still requires the existing credential confirmation.
    await tester.tap(find.byKey(const Key('app_toggle_example.alpha')));
    await tester.pumpAndSettle();
    expect((await c.protectedApps.isProtected('example.alpha')).valueOrNull,
        isTrue);
    for (final digit in '1234'.split('')) {
      await tester.tap(find.byKey(Key('pin_key_$digit')));
      await tester.pumpAndSettle();
    }
    expect((await c.protectedApps.isProtected('example.alpha')).valueOrNull,
        isFalse);
    expect(_tile('example.alpha'), findsNothing);
    expect(find.text('No apps at this saved level'), findsOneWidget);
  });
}
