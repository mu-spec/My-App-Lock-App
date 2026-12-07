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

const _apps = <AppEntry>[
  AppEntry(packageName: 'example.charlie', label: 'Charlie'),
  AppEntry(packageName: 'example.delta', label: 'Delta'),
  AppEntry(packageName: 'example.bravo', label: 'Bravo'),
  AppEntry(packageName: 'example.alpha', label: 'Alpha'),
];
const _reset = Key('apps_reset_filters');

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

class _Fixture {
  _Fixture(this.container, this.database);
  final AppContainer container;
  final _CountingDatabase database;

  static Future<_Fixture> create() async {
    final db = _CountingDatabase();
    final c = AppContainer.inMemory(apps: _apps, database: db);
    for (final pair in <(AppEntry, AppSecurityLevel)>[
      (_apps[3], AppSecurityLevel.standard),
      (_apps[2], AppSecurityLevel.sensitive),
      (_apps[0], AppSecurityLevel.critical),
    ]) {
      final result = await c.protectedApps.add(ProtectedApp(
        packageName: pair.$1.packageName,
        label: pair.$1.label,
        addedAt: DateTime(2026),
        securityLevel: pair.$2,
      ));
      expect(result.isSuccess, isTrue);
    }
    return _Fixture(c, db);
  }

  Future<void> expectOriginalProtection(
      int protectionWrites, int levelWrites) async {
    expect(database.protectionWrites, protectionWrites);
    expect(database.levelWrites, levelWrites);
    final saved =
        (await container.protectedApps.getProtectedApps()).valueOrNull!;
    expect({
      for (final app in saved) app.packageName: app.securityLevel
    }, {
      'example.alpha': AppSecurityLevel.standard,
      'example.bravo': AppSecurityLevel.sensitive,
      'example.charlie': AppSecurityLevel.critical,
    });
    expect(
        (await container.protectedApps.isProtected('example.delta'))
            .valueOrNull,
        isFalse);
  }
}

Future<void> _pumpApps(WidgetTester tester, AppContainer c,
    {Size size = const Size(800, 1600), double textScale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: c,
    child: MaterialApp(
      home: Builder(
          builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: const Scaffold(body: AppsScreen()),
              )),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _status(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(DsSegmented<AppsFilter>),
    matching: find.text(label),
  ));
  await tester.pumpAndSettle();
}

Future<void> _level(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('apps_extra_filter')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _resetAndCheckDefault(WidgetTester tester, _Fixture f,
    int protectionWrites, int levelWrites) async {
  expect(tester.widget<TextButton>(find.byKey(_reset)).onPressed, isNotNull);
  await tester.tap(find.byKey(_reset));
  await tester.pumpAndSettle();
  expect(find.byKey(_reset), findsNothing);
  expect(
      tester
          .widget<DsTextField>(find.byKey(const Key('apps_search_field')))
          .controller!
          .text,
      isEmpty);
  expect(
      tester
          .widget<DsSegmented<AppsFilter>>(find.byType(DsSegmented<AppsFilter>))
          .selected,
      AppsFilter.all);
  expect(find.text('All apps'), findsOneWidget);
  expect(find.text('4 apps'), findsOneWidget);
  final positions = <double>[];
  for (final package in <String>['alpha', 'bravo', 'charlie', 'delta']) {
    final tile = find.byKey(Key('app_tile_example.$package'));
    expect(tile, findsOneWidget);
    positions.add(tester.getTopLeft(tile).dy);
  }
  expect(positions[0], lessThan(positions[1]));
  expect(positions[1], lessThan(positions[2]));
  expect(positions[2], lessThan(positions[3]));
  await f.expectOriginalProtection(protectionWrites, levelWrites);
}

void main() {
  testWidgets('search-only reset restores default without changing protection',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    expect(find.byKey(_reset), findsNothing);
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'Bravo');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app_tile_example.bravo')), findsOneWidget);
    expect(find.byKey(const Key('app_tile_example.alpha')), findsNothing);
    await _resetAndCheckDefault(tester, f, pw, lw);
  });

  testWidgets('whitespace-only search can also be cleared with reset',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    await tester.enterText(find.byKey(const Key('apps_search_field')), '   ');
    await tester.pumpAndSettle();
    expect(find.byKey(_reset), findsOneWidget);
    await _resetAndCheckDefault(tester, f, pw, lw);
  });

  testWidgets('status-only reset handles Protected and Unprotected',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    for (final status in <String>['Protected', 'Unprotected']) {
      await _status(tester, status);
      expect(find.byKey(_reset), findsOneWidget);
      expect(
          find.text(status == 'Protected' ? 'Delta' : 'Alpha'), findsNothing);
      await _resetAndCheckDefault(tester, f, pw, lw);
    }
  });

  testWidgets('each saved-level filter resets to all apps', (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    for (final pair in <(String, String)>[
      ('Saved level: Standard', 'Alpha'),
      ('Saved level: Sensitive', 'Bravo'),
      ('Saved level: Critical', 'Charlie'),
    ]) {
      await _level(tester, pair.$1);
      expect(find.text(pair.$2), findsOneWidget);
      expect(find.text('Delta'), findsNothing);
      await _resetAndCheckDefault(tester, f, pw, lw);
    }
  });

  testWidgets('one tap resets search, status and level together',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    await _status(tester, 'Protected');
    await _level(tester, 'Saved level: Sensitive');
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'Bra');
    await tester.pumpAndSettle();
    expect(find.text('Bravo'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    await _resetAndCheckDefault(tester, f, pw, lw);
  });

  testWidgets('empty search keeps its clear action and offers full reset',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    final pw = f.database.protectionWrites;
    final lw = f.database.levelWrites;
    await _status(tester, 'Protected');
    await _level(tester, 'Saved level: Sensitive');
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text(AppsScreen.noMatchTitle), findsOneWidget);
    await tester.tap(find.text(AppsScreen.clearSearchLabel));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('app_tile_example.bravo')), findsOneWidget);
    expect(find.byKey(const Key('app_tile_example.alpha')), findsNothing);
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'zzz');
    await tester.pumpAndSettle();
    await _resetAndCheckDefault(tester, f, pw, lw);
  });

  testWidgets('bulk selection disables reset and preserves the selection',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container);
    await _status(tester, 'Unprotected');
    await tester.tap(find.byKey(const Key('apps_select_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('app_check_example.delta')));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(tester.widget<TextButton>(find.byKey(_reset)).onPressed, isNull);
    await tester.tap(find.byKey(_reset));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(
        tester
            .widget<Checkbox>(find.byKey(const Key('app_check_example.delta')))
            .value,
        isTrue);
    expect((await f.container.protectedApps.count()).valueOrNull, 3);

    // Bulk protection still applies only to the selected unprotected item.
    await tester.tap(find.byKey(const Key('apps_bulk_protect')));
    await tester.pumpAndSettle();
    final saved =
        (await f.container.protectedApps.getProtectedApps()).valueOrNull!;
    expect({
      for (final app in saved) app.packageName: app.securityLevel
    }, {
      'example.alpha': AppSecurityLevel.standard,
      'example.bravo': AppSecurityLevel.sensitive,
      'example.charlie': AppSecurityLevel.critical,
      'example.delta': AppSecurityLevel.standard,
    });
    expect(tester.widget<TextButton>(find.byKey(_reset)).onPressed, isNotNull);
    await tester.tap(find.byKey(_reset));
    await tester.pumpAndSettle();
    expect(find.byKey(_reset), findsNothing);
    expect(find.byKey(const Key('app_tile_example.delta')), findsOneWidget);
    expect((await f.container.protectedApps.count()).valueOrNull, 4);
  });

  testWidgets('reset fits a short narrow screen at normal text size',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container, size: const Size(320, 480));
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'Alpha');
    await tester.pumpAndSettle();
    expect(find.byKey(_reset), findsOneWidget);
    await tester.tap(find.byKey(_reset));
    await tester.pumpAndSettle();
    expect(find.byKey(_reset), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reset is operable at 2x text on a narrow screen',
      (tester) async {
    final f = await _Fixture.create();
    await _pumpApps(tester, f.container,
        size: const Size(320, 640), textScale: 2);
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'Alpha');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(_reset));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_reset));
    await tester.pumpAndSettle();
    expect(find.byKey(_reset), findsNothing);
    expect(
        tester
            .widget<DsTextField>(find.byKey(const Key('apps_search_field')))
            .controller!
            .text,
        isEmpty);
    expect(tester.takeException(), isNull);
  });
}
