import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_key_value_store.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_local_database.dart';
import 'package:smart_app_lock/data/storage/preferences_store.dart';
import 'package:smart_app_lock/services/impl/method_channel_installed_apps_service.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';
import 'package:smart_app_lock/ui/screens/apps/security_level_sheet.dart';

class _WriteCountingDatabase extends InMemoryLocalDatabase {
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

void main() {
  const a = AppEntry(packageName: 'com.old', label: 'Old', versionName: '1');
  const b = AppEntry(packageName: 'com.new', label: 'New', versionName: '1');
  const c =
      AppEntry(packageName: 'com.extra', label: 'Extra', versionName: '1');
  const u = AppEntry(packageName: 'com.free', label: 'Free');

  Future<void> pumpApps(WidgetTester tester, AppContainer container) async {
    await tester.pumpWidget(AppScope(
      container: container,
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

  Future<void> refresh(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'baseline, updates and reinstall retain explicit review semantics',
      (tester) async {
    final apps = <AppEntry>[a];
    final kv = InMemoryKeyValueStore();
    final db = InMemoryLocalDatabase();
    var container =
        AppContainer.inMemory(apps: apps, keyValueStore: kv, database: db);
    await pumpApps(tester, container);
    await choose(tester, 'New apps to review');
    expect(find.text('No new apps to review'), findsOneWidget);

    // Changing version/name is an update of the same package, not a new app.
    apps[0] = a.copyWith(versionName: '2', label: 'Old Updated');
    await refresh(tester);
    expect(find.text('No new apps to review'), findsOneWidget);

    apps.addAll([b, c]);
    await refresh(tester);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);
    expect((await container.protectedApps.getProtectedApps()).valueOrNull,
        isEmpty);

    // New apps remain new through scans/restart until explicitly reviewed.
    await refresh(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    container =
        AppContainer.inMemory(apps: apps, keyValueStore: kv, database: db);
    await pumpApps(tester, container);
    await choose(tester, 'New apps to review');
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);

    // Acknowledge only New; Extra must survive a restart as new.
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'New');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_mark_reviewed')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    apps.remove(b); // uninstall a reviewed app
    container =
        AppContainer.inMemory(apps: apps, keyValueStore: kv, database: db);
    await pumpApps(tester, container);
    apps.add(
        b.copyWith(versionName: '3')); // reinstall retains package identity
    await refresh(tester);
    await choose(tester, 'New apps to review');
    expect(find.text('New'), findsNothing);
    expect(find.text('Extra'), findsOneWidget);
    apps.remove(c); // unreviewed uninstall then reinstall remains new
    await refresh(tester);
    expect(find.text('Extra'), findsNothing);
    apps.add(c);
    await refresh(tester);
    expect(find.text('Extra'), findsOneWidget);
    expect((await container.protectedApps.getProtectedApps()).valueOrNull,
        isEmpty);
  });

  testWidgets('review uses existing single and bulk protect actions only',
      (tester) async {
    final apps = <AppEntry>[a];
    final container = AppContainer.inMemory(apps: apps);
    await pumpApps(tester, container);
    apps.addAll([b, c]);
    await refresh(tester);
    await choose(tester, 'New apps to review');
    expect((await container.protectedApps.count()).valueOrNull, 0);
    await tester.tap(find.byKey(const Key('app_toggle_com.new')));
    await tester.pumpAndSettle();
    expect((await container.protectedApps.isProtected('com.new')).valueOrNull,
        isTrue);
    expect((await container.protectedApps.isProtected('com.extra')).valueOrNull,
        isFalse);
    // Dismiss the protection confirmation before interacting with the bulk bar.
    ScaffoldMessenger.of(tester.element(find.byType(AppsScreen)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    // Explicit protection does not silently mark either item reviewed.
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Extra'), findsOneWidget);
    await tester.tap(find.byKey(const Key('apps_select_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_select_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_bulk_protect')));
    await tester.pumpAndSettle();
    expect((await container.protectedApps.count()).valueOrNull, 2);
    expect((await container.protectedApps.isProtected('com.extra')).valueOrNull,
        isTrue);
    expect((await container.protectedApps.isProtected('com.old')).valueOrNull,
        isFalse);
  });

  testWidgets('failed and unverified scans cannot establish or alter baseline',
      (tester) async {
    const channel = MethodChannel('test.apps.review.scan');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Object? reply = <Object>[
      <String, Object>{
        'packageName': 'com.old',
        'label': 'Old',
        'isSystemApp': false
      },
      'malformed row',
    ];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getInstalledApps') return reply;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final kv = InMemoryKeyValueStore();
    final container = AppContainer.inMemory(
      keyValueStore: kv,
      installedAppsService: MethodChannelInstalledAppsService(channel: channel),
    );
    await pumpApps(tester, container);
    expect(find.text(AppsScreen.errorTitle), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);

    reply = <Object>[
      <String, Object>{
        'packageName': 'com.old',
        'label': 'Old',
        'isSystemApp': false
      },
      <String, Object>{
        'packageName': 'com.new',
        'label': 'New',
        'isSystemApp': false
      },
    ];
    await tester.tap(find.text(AppsScreen.retryLabel));
    await tester.pumpAndSettle();
    await choose(tester, 'New apps to review');
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
    // Simulate a previously saved baseline; a failed refresh must not alter it.
    await container.preferences.reviewedApps(<String>{'com.old'});
    final baseline = await kv.getString(AppPrefKeys.reviewedApps);
    expect(baseline, isNotNull);
    reply = null;
    await refresh(tester);
    expect(find.text(AppsScreen.errorTitle), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), baseline);
    expect((await container.protectedApps.getProtectedApps()).valueOrNull,
        isEmpty);
  });

  testWidgets(
      'all saved level filters are read-only, searchable and persistent',
      (tester) async {
    final kv = InMemoryKeyValueStore();
    final db = _WriteCountingDatabase();
    var container = AppContainer.inMemory(
        apps: [a, b, c, u], keyValueStore: kv, database: db);
    for (final pair in <(AppEntry, AppSecurityLevel)>[
      (a, AppSecurityLevel.standard),
      (b, AppSecurityLevel.sensitive),
      (c, AppSecurityLevel.critical),
    ]) {
      await container.protectedApps.add(ProtectedApp(
        packageName: pair.$1.packageName,
        label: pair.$1.label,
        addedAt: DateTime(2026),
        securityLevel: pair.$2,
      ));
    }
    await pumpApps(tester, container);
    final int initialProtectionWrites = db.protectionWrites;
    final int initialLevelWrites = db.levelWrites;
    for (final pair in [
      ('Saved level: Standard', 'Old'),
      ('Saved level: Sensitive', 'New'),
      ('Saved level: Critical', 'Extra')
    ]) {
      await choose(tester, pair.$1);
      expect(find.text(pair.$2), findsOneWidget);
      expect(find.text('Free'), findsNothing);
      expect((await container.protectedApps.count()).valueOrNull, 3);
    }
    await tester.enterText(find.byKey(const Key('apps_search_field')), 'New');
    await tester.pumpAndSettle();
    expect(find.text(AppsScreen.noMatchTitle), findsOneWidget);
    await choose(tester, 'Saved level: Sensitive');
    expect(find.byKey(const Key('app_tile_com.new')), findsOneWidget);
    await tester.tap(find.byKey(const Key('apps_search_clear')));
    await tester.pumpAndSettle();
    expect(db.protectionWrites, initialProtectionWrites);
    expect(db.levelWrites, initialLevelWrites);
    final before =
        (await container.protectedApps.getProtectedApps()).valueOrNull!;
    expect({
      for (final app in before) app.packageName: app.securityLevel
    }, {
      'com.old': AppSecurityLevel.standard,
      'com.new': AppSecurityLevel.sensitive,
      'com.extra': AppSecurityLevel.critical,
    });
    await tester.pumpWidget(const SizedBox.shrink());
    container = AppContainer.inMemory(
        apps: [a, b, c, u], keyValueStore: kv, database: db);
    await pumpApps(tester, container);
    await choose(tester, 'Saved level: Critical');
    expect(find.text('Extra'), findsOneWidget);
    expect(find.text('Free'), findsNothing);
    expect((await container.protectedApps.count()).valueOrNull, 3);
  });

  testWidgets('level upgrade recomputes current filter after confirmed save',
      (tester) async {
    final container = AppContainer.inMemory(apps: [a, u]);
    await container.protectedApps.add(ProtectedApp(
      packageName: a.packageName,
      label: a.label,
      addedAt: DateTime(2026),
      securityLevel: AppSecurityLevel.standard,
    ));
    await pumpApps(tester, container);
    await choose(tester, 'Saved level: Standard');
    await tester.tap(find.byKey(const Key('app_tile_com.old')));
    await tester.pumpAndSettle();
    await tester.tap(
        find.byKey(SecurityLevelSheet.optionKey(AppSecurityLevel.critical)));
    await tester.pumpAndSettle();
    expect(find.text('No apps at this saved level'), findsOneWidget);
    expect(
        (await container.protectedApps.getProtectedApps())
            .valueOrNull!
            .single
            .securityLevel,
        AppSecurityLevel.critical);
    await choose(tester, 'Saved level: Critical');
    expect(find.text('Old'), findsOneWidget);
    expect((await container.protectedApps.count()).valueOrNull, 1);
  });
}
