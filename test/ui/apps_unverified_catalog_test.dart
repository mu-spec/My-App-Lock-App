import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_key_value_store.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_local_database.dart';
import 'package:smart_app_lock/data/storage/preferences_store.dart';
import 'package:smart_app_lock/services/impl/method_channel_installed_apps_service.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

class _ReviewWriteCountingStore extends InMemoryKeyValueStore {
  int reviewWrites = 0;

  @override
  Future<void> setString(String key, String value) async {
    if (key == AppPrefKeys.reviewedApps) reviewWrites++;
    await super.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    if (key == AppPrefKeys.reviewedApps) reviewWrites++;
    await super.remove(key);
  }
}

void main() {
  const channel = MethodChannel('test.apps.unverified.catalog');
  const old = <String, Object>{
    'packageName': 'com.old',
    'label': 'Old',
    'isSystemApp': false
  };
  const newApp = <String, Object>{
    'packageName': 'com.new',
    'label': 'New',
    'isSystemApp': false
  };

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const Key('apps_extra_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'missing-activity omission, empty, and valid replies never baseline',
      (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // Simulates native silently skipping a resolve row with no activityInfo;
    // on the Dart side the result is indistinguishable from a complete list.
    Object reply = <Object>[old];
    messenger.setMockMethodCallHandler(channel,
        (call) async => call.method == 'getInstalledApps' ? reply : null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final kv = _ReviewWriteCountingStore();
    final container = AppContainer.inMemory(
      keyValueStore: kv,
      installedAppsService: MethodChannelInstalledAppsService(channel: channel),
    );
    await tester.pumpWidget(AppScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: AppsScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Old'), findsOneWidget); // regular selection still works
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
    expect(kv.reviewWrites, 0);
    await choose(tester, 'New apps to review');
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect(
        find.textContaining('cannot be verified as complete'), findsOneWidget);
    expect(find.byKey(const Key('apps_mark_reviewed')), findsNothing);

    for (final catalog in <Object>[
      <Object>[],
      <Object>[old, newApp]
    ]) {
      reply = catalog;
      await tester.tap(find.byKey(const Key('apps_refresh')));
      await tester.pumpAndSettle();
      expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
      expect(kv.reviewWrites, 0);
      expect(find.text('New apps unavailable'), findsOneWidget);
      expect(find.byKey(const Key('apps_mark_reviewed')), findsNothing);
    }
  });

  testWidgets(
      'unverified scans preserve stored review; protection remains usable',
      (tester) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Object? reply = <Object>[old, newApp];
    bool fail = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'getInstalledApps') return null;
      if (fail) throw PlatformException(code: 'installed_apps_error');
      return reply;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final kv = _ReviewWriteCountingStore();
    final db = InMemoryLocalDatabase();
    final container = AppContainer.inMemory(
      keyValueStore: kv,
      database: db,
      installedAppsService: MethodChannelInstalledAppsService(channel: channel),
    );
    await container.preferences.reviewedApps(<String>{'com.old'});
    final saved = await kv.getString(AppPrefKeys.reviewedApps);
    final savedWriteCount = kv.reviewWrites;
    await container.protectedApps.add(ProtectedApp(
      packageName: 'com.old',
      label: 'Old',
      addedAt: DateTime(2026),
      securityLevel: AppSecurityLevel.sensitive,
    ));
    await tester.pumpWidget(AppScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: AppsScreen())),
    ));
    await tester.pumpAndSettle();
    await choose(tester, 'New apps to review');
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect(find.byKey(const Key('apps_mark_reviewed')), findsNothing);
    expect(await kv.getString(AppPrefKeys.reviewedApps), saved);
    await choose(tester, 'Saved level: Sensitive');
    expect(find.text('Old'), findsOneWidget);
    expect(find.text('New'), findsNothing);
    await choose(tester, 'All apps');
    await tester.tap(find.byKey(const Key('app_toggle_com.new')));
    await tester.pumpAndSettle();
    expect((await container.protectedApps.isProtected('com.new')).valueOrNull,
        isTrue);
    ScaffoldMessenger.of(tester.element(find.byType(AppsScreen)))
        .hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_select_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_select_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_bulk_protect')));
    await tester.pumpAndSettle();
    expect((await container.protectedApps.count()).valueOrNull, 2);
    expect(await kv.getString(AppPrefKeys.reviewedApps), saved);

    // Duplicate bridge rows and platform failures must not touch persisted data.
    reply = <Object>[old, old];
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    expect(find.text(AppsScreen.errorTitle), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), saved);
    fail = true;
    await tester.tap(find.text(AppsScreen.retryLabel));
    await tester.pumpAndSettle();
    expect(find.text(AppsScreen.errorTitle), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), saved);
    expect(kv.reviewWrites, savedWriteCount);

    // Process recreation retains both review data and independently saved locks.
    await tester.pumpWidget(const SizedBox.shrink());
    fail = false;
    reply = <Object>[old, newApp];
    final restarted = AppContainer.inMemory(
      keyValueStore: kv,
      database: db,
      installedAppsService: MethodChannelInstalledAppsService(channel: channel),
    );
    await tester.pumpWidget(AppScope(
      container: restarted,
      child: const MaterialApp(home: Scaffold(body: AppsScreen())),
    ));
    await tester.pumpAndSettle();
    await choose(tester, 'New apps to review');
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect(await kv.getString(AppPrefKeys.reviewedApps), saved);
    expect(kv.reviewWrites, savedWriteCount);
    expect((await restarted.protectedApps.count()).valueOrNull, 2);
  });

  testWidgets('unverified review message fits 320dp at 2x text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'getInstalledApps' ? <Object>[old] : null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final container = AppContainer.inMemory(
      installedAppsService: MethodChannelInstalledAppsService(channel: channel),
    );
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
          home: Builder(
              builder: (context) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: const TextScaler.linear(2)),
                    child: const Scaffold(body: AppsScreen()),
                  ))),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('apps_extra_filter')));
    await tester.pumpAndSettle();
    await choose(tester, 'New apps to review');
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect(
        find.textContaining('cannot be verified as complete'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
