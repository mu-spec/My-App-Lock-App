import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_key_value_store.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_local_database.dart';
import 'package:smart_app_lock/data/storage/preferences_store.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

class _GatedStore extends InMemoryKeyValueStore {
  String? gatedKey;
  final gates = <Completer<void>>[];
  int reviewWrites = 0;

  @override
  Future<String?> getString(String key) async {
    if (key == gatedKey) {
      final gate = Completer<void>();
      gates.add(gate);
      await gate.future;
    }
    return super.getString(key);
  }

  @override
  Future<void> setString(String key, String value) async {
    if (key == AppPrefKeys.reviewedApps) reviewWrites++;
    await super.setString(key, value);
  }
}

class _FirstReadFails extends InMemoryLocalDatabase {
  bool fail = true;
  @override
  Future<List<ProtectedApp>> getProtectedApps() async {
    if (fail) throw StateError('initial read fails');
    return super.getProtectedApps();
  }
}

void main() {
  const old = AppEntry(packageName: 'com.old', label: 'Old');
  const added = AppEntry(packageName: 'com.new', label: 'New');

  Widget screen(AppContainer container) => AppScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: AppsScreen())),
      );

  testWidgets('disposed before dismissal read completes never initializes',
      (tester) async {
    final kv = _GatedStore()
      ..gatedKey = AppPrefKeys.dismissedSecurityRecommendations;
    final container = AppContainer.inMemory(apps: [old], keyValueStore: kv);
    await tester.pumpWidget(screen(container));
    await tester.pump();
    expect(kv.gates, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    kv.gates.single.complete();
    await tester.pumpAndSettle();
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
    expect(kv.reviewWrites, 0);
  });

  testWidgets(
      'disposed while review read is pending never starts baseline write',
      (tester) async {
    final kv = _GatedStore()..gatedKey = AppPrefKeys.reviewedApps;
    final container = AppContainer.inMemory(apps: [old], keyValueStore: kv);
    await tester.pumpWidget(screen(container));
    await tester.pump();
    expect(kv.gates, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    kv.gatedKey = null;
    kv.gates.single.complete();
    await tester.pumpAndSettle();
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
    expect(kv.reviewWrites, 0);
  });

  testWidgets('older overlapping load cannot initialize baseline',
      (tester) async {
    final kv = _GatedStore();
    final db = _FirstReadFails();
    final apps = <AppEntry>[old];
    final container =
        AppContainer.inMemory(apps: apps, keyValueStore: kv, database: db);
    await tester.pumpWidget(screen(container));
    await tester.pumpAndSettle();
    expect(find.text(AppsScreen.errorTitle), findsOneWidget);
    final retry = tester.widget<DsButton>(find.byType(DsButton)).onPressed!;
    db.fail = false;
    kv.gatedKey = AppPrefKeys.dismissedSecurityRecommendations;
    retry();
    await tester.pump();
    expect(kv.gates, hasLength(1));
    apps.add(added);
    await container.installedApps.refresh();
    retry(); // simulate a queued retry overlapping the older async request
    await tester.pump();
    expect(kv.gates, hasLength(2));
    kv.gates[0].complete();
    await tester.pump();
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
    expect(kv.reviewWrites, 0);
    kv.gates[1].complete();
    await tester.pumpAndSettle();
    final raw = await kv.getString(AppPrefKeys.reviewedApps);
    expect((jsonDecode(raw!) as Map)['apps'], ['com.new', 'com.old']);
    expect(kv.reviewWrites, 1);
  });

  testWidgets('stale load waiting in review storage cannot initialize baseline',
      (tester) async {
    final kv = _GatedStore();
    final db = _FirstReadFails();
    final apps = <AppEntry>[old];
    final container =
        AppContainer.inMemory(apps: apps, keyValueStore: kv, database: db);
    await tester.pumpWidget(screen(container));
    await tester.pumpAndSettle();
    final retry = tester.widget<DsButton>(find.byType(DsButton)).onPressed!;
    db.fail = false;
    kv.gatedKey = AppPrefKeys.reviewedApps;
    retry();
    await tester.pump();
    expect(kv.gates, hasLength(1));
    apps.add(added);
    await container.installedApps.refresh();
    retry();
    await tester.pump();
    // The second load is serialized behind the first review read.
    expect(kv.gates, hasLength(1));
    kv.gates[0].complete();
    await tester.pump();
    expect(kv.reviewWrites, 0);
    expect(kv.gates, hasLength(2));
    kv.gatedKey = null;
    kv.gates[1].complete();
    await tester.pumpAndSettle();
    final raw = await kv.getString(AppPrefKeys.reviewedApps);
    expect((jsonDecode(raw!) as Map)['apps'], ['com.new', 'com.old']);
    expect(kv.reviewWrites, 1);
  });

  testWidgets('disposed while acknowledgement read is pending never writes',
      (tester) async {
    final kv = _GatedStore();
    final apps = <AppEntry>[old];
    final container = AppContainer.inMemory(apps: apps, keyValueStore: kv);
    await tester.pumpWidget(screen(container));
    await tester.pumpAndSettle();
    final baseline = await kv.getString(AppPrefKeys.reviewedApps);
    apps.add(added);
    await tester.tap(find.byKey(const Key('apps_refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apps_new_badge')));
    await tester.pumpAndSettle();
    kv.gatedKey = AppPrefKeys.reviewedApps;
    await tester.tap(find.byKey(const Key('apps_mark_reviewed')));
    await tester.pump();
    expect(kv.gates, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    kv.gatedKey = null;
    kv.gates.single.complete();
    await tester.pumpAndSettle();
    expect(await kv.getString(AppPrefKeys.reviewedApps), baseline);
    expect(kv.reviewWrites, 1);
  });
}
