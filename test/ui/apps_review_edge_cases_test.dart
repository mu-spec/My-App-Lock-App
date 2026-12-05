import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_key_value_store.dart';
import 'package:smart_app_lock/data/storage/preferences_store.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

class _ReviewFailure extends InMemoryKeyValueStore {
  bool fail = false;
  @override
  Future<void> setString(String key, String value) async {
    await super.setString(key, value);
    if (fail && key == AppPrefKeys.reviewedApps) {
      throw StateError('save failed');
    }
  }
}

void main() {
  const old = AppEntry(packageName: 'com.old', label: 'Old App');
  const added = AppEntry(packageName: 'com.new', label: 'New App');

  Future<void> pumpScreen(WidgetTester tester, AppContainer c,
      {bool active = true, double textScale = 1}) async {
    await tester.pumpWidget(AppScope(
      container: c,
      child: MaterialApp(
        home: Builder(
            builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(textScale),
                  ),
                  child: Scaffold(body: AppsScreen(isActive: active)),
                )),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openNew(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('apps_extra_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_extra_filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New apps to review').last);
    await tester.pumpAndSettle();
  }

  testWidgets('returning to the tab refreshes the catalog', (tester) async {
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpScreen(tester, c, active: false);
    apps.add(added);
    await pumpScreen(tester, c, active: true);
    expect(find.byKey(const Key('apps_new_badge')), findsOneWidget);
    await tester.tap(find.byKey(const Key('apps_new_badge')));
    await tester.pumpAndSettle();
    expect(find.text('New App'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
  });

  testWidgets('failed review save keeps app visible and protection unchanged',
      (tester) async {
    final apps = <AppEntry>[old];
    final kv = _ReviewFailure();
    final c = AppContainer.inMemory(apps: apps, keyValueStore: kv);
    await pumpScreen(tester, c);
    apps.add(added);
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await openNew(tester);
    kv.fail = true;
    await tester.tap(find.byKey(const Key('apps_mark_reviewed')));
    await tester.pumpAndSettle();
    expect(find.text('Could not save review status. Please try again.'),
        findsOneWidget);
    expect(find.text('New App'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
    kv.fail = false;
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    expect(find.text('New App'), findsOneWidget);
  });

  testWidgets('review storage failure leaves normal app list usable',
      (tester) async {
    final kv = _ReviewFailure()..fail = true;
    final c = AppContainer.inMemory(apps: [old], keyValueStore: kv);
    await pumpScreen(tester, c);
    expect(find.text('Old App'), findsOneWidget);
    await openNew(tester);
    expect(find.text('New apps unavailable'), findsOneWidget);
    expect((await c.protectedApps.getProtectedApps()).valueOrNull, isEmpty);
  });

  testWidgets('new app controls fit with larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpScreen(tester, c, textScale: 1.5);
    apps.add(added);
    await tester.ensureVisible(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await openNew(tester);
    expect(find.byKey(const Key('apps_mark_reviewed')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp phone supports review controls at 2x text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpScreen(tester, c, textScale: 2);
    apps.add(added);
    await tester.ensureVisible(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await openNew(tester);
    expect(find.byKey(const Key('apps_mark_reviewed')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters and review controls fit a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final apps = <AppEntry>[old];
    final c = AppContainer.inMemory(apps: apps);
    await pumpScreen(tester, c);
    apps.add(added);
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await openNew(tester);
    expect(find.text('New App'), findsOneWidget);
    expect(find.text('Mark shown reviewed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
