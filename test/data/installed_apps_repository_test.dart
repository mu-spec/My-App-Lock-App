import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/repositories/impl/installed_apps_repository_impl.dart';
import 'package:smart_app_lock/data/repositories/installed_apps_repository.dart';
import 'package:smart_app_lock/services/impl/static_installed_apps_service.dart';
import 'package:smart_app_lock/services/installed_apps_service.dart';
import 'package:smart_app_lock/utilities/result.dart';

/// Phase 3A: the discovery repository filters, sorts, caches and refreshes
/// exactly as the App Lock selection list needs.
void main() {
  const List<AppEntry> seed = <AppEntry>[
    AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
    AppEntry(packageName: 'com.smartapplock.app', label: 'Smart App Lock'),
    AppEntry(
        packageName: 'com.android.settings',
        label: 'Settings',
        isSystemApp: true),
    AppEntry(packageName: 'com.broken', label: ''),
    AppEntry(packageName: 'com.gmail', label: 'Gmail'),
  ];

  group('InstalledAppsRepositoryImpl', () {
    test('excludes the app locker itself', () async {
      final InstalledAppsRepository repo = InstalledAppsRepositoryImpl(
        StaticInstalledAppsService(seed),
      );
      final List<AppEntry> apps =
          (await repo.getInstalledApps(includeSystemApps: true)).valueOrNull!;
      expect(
        apps.map((AppEntry a) => a.packageName),
        isNot(contains('com.smartapplock.app')),
      );
    });

    test('filters system apps unless requested', () async {
      final InstalledAppsRepository repo = InstalledAppsRepositoryImpl(
        StaticInstalledAppsService(seed),
      );
      final List<AppEntry> user = (await repo.getInstalledApps()).valueOrNull!;
      expect(user.map((AppEntry a) => a.packageName),
          isNot(contains('com.android.settings')));

      final List<AppEntry> all =
          (await repo.getInstalledApps(includeSystemApps: true)).valueOrNull!;
      expect(all.map((AppEntry a) => a.packageName),
          contains('com.android.settings'));
    });

    test('sorts by label and normalizes empty labels to the package name',
        () async {
      final InstalledAppsRepository repo = InstalledAppsRepositoryImpl(
        StaticInstalledAppsService(seed),
      );
      final List<AppEntry> apps =
          (await repo.getInstalledApps(includeSystemApps: true)).valueOrNull!;
      final List<String> labels =
          apps.map((AppEntry a) => a.label.toLowerCase()).toList();
      expect(labels, orderedEquals(labels.toList()..sort()));

      final AppEntry broken =
          apps.firstWhere((AppEntry a) => a.packageName == 'com.broken');
      expect(broken.label, 'com.broken');
    });

    test('honors additional excluded packages', () async {
      final InstalledAppsRepository repo = InstalledAppsRepositoryImpl(
        StaticInstalledAppsService(seed),
        excludedPackages: const <String>['com.gmail'],
      );
      final List<AppEntry> apps =
          (await repo.getInstalledApps(includeSystemApps: true)).valueOrNull!;
      expect(apps.map((AppEntry a) => a.packageName),
          isNot(contains('com.gmail')));
    });

    test('caches per flag and only refetches on refresh()', () async {
      final StaticInstalledAppsService service =
          StaticInstalledAppsService(seed);
      final InstalledAppsRepository repo = InstalledAppsRepositoryImpl(service);

      await repo.getInstalledApps();
      await repo.getInstalledApps();
      expect(service.getInstalledAppsCalls, 1); // second call served from cache

      await repo.getInstalledApps(includeSystemApps: true);
      expect(service.getInstalledAppsCalls, 2); // different flag -> fetch

      await repo.refresh();
      await repo.getInstalledApps();
      expect(service.getInstalledAppsCalls, 3); // refresh warmed default cache
    });

    test('older read finishing after refresh cannot replace refreshed cache',
        () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final oldRead = repo.getInstalledApps();
      final refresh = repo.refresh();
      service
          .complete(1, const [AppEntry(packageName: 'com.new', label: 'New')]);
      expect((await refresh).isSuccess, isTrue);
      service
          .complete(0, const [AppEntry(packageName: 'com.old', label: 'Old')]);
      expect((await oldRead).isSuccess, isTrue);
      expect((await repo.getInstalledApps()).valueOrNull!.single.packageName,
          'com.new');
      expect(service.requests, hasLength(2));
    });

    test(
        'newer concurrent reads and refreshes win regardless of completion order',
        () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final first = repo.getInstalledApps();
      final second = repo.getInstalledApps();
      service
          .complete(1, const [AppEntry(packageName: 'com.new', label: 'New')]);
      await second;
      service
          .complete(0, const [AppEntry(packageName: 'com.old', label: 'Old')]);
      await first;
      expect((await repo.getInstalledApps()).valueOrNull!.single.packageName,
          'com.new');
      final refreshOne = repo.refresh();
      final refreshTwo = repo.refresh();
      service.complete(
          3, const [AppEntry(packageName: 'com.latest', label: 'Latest')]);
      await refreshTwo;
      service.complete(
          2, const [AppEntry(packageName: 'com.obsolete', label: 'Obsolete')]);
      await refreshOne;
      expect((await repo.getInstalledApps()).valueOrNull!.single.packageName,
          'com.latest');
    });

    test('refresh invalidates old in-flight requests for both catalog flags',
        () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final oldUser = repo.getInstalledApps();
      final oldAll = repo.getInstalledApps(includeSystemApps: true);
      final refresh = repo.refresh();
      service.complete(
          2, const [AppEntry(packageName: 'com.fresh', label: 'Fresh')]);
      await refresh;
      service.complete(
          0, const [AppEntry(packageName: 'com.stale', label: 'Stale')]);
      service.complete(
          1, const [AppEntry(packageName: 'com.stalesystem', label: 'Stale')]);
      await oldUser;
      await oldAll;
      expect((await repo.getInstalledApps()).valueOrNull!.single.packageName,
          'com.fresh');
      final newAll = repo.getInstalledApps(includeSystemApps: true);
      expect(service.requests, hasLength(4));
      expect(service.flags, [false, true, false, true]);
      service.complete(
          3, const [AppEntry(packageName: 'com.freshsystem', label: 'Fresh')]);
      expect((await newAll).valueOrNull!.single.packageName, 'com.freshsystem');
    });

    test('failed refresh does not resurrect a prior in-flight result',
        () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final oldRead = repo.getInstalledApps();
      final refresh = repo.refresh();
      service.requests[1].complete(Result.failure(StateError('scan failed')));
      expect((await refresh).isFailure, isTrue);
      service
          .complete(0, const [AppEntry(packageName: 'com.old', label: 'Old')]);
      await oldRead;
      final next = repo.getInstalledApps();
      expect(service.requests, hasLength(3));
      service.complete(
          2, const [AppEntry(packageName: 'com.fresh', label: 'Fresh')]);
      expect((await next).valueOrNull!.single.packageName, 'com.fresh');
    });

    test('a newer read cannot be overwritten by an older refresh', () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final refresh = repo.refresh();
      final laterRead = repo.getInstalledApps();
      service
          .complete(1, const [AppEntry(packageName: 'com.new', label: 'New')]);
      expect((await laterRead).valueOrNull!.single.packageName, 'com.new');
      service
          .complete(0, const [AppEntry(packageName: 'com.old', label: 'Old')]);
      expect((await refresh).isSuccess, isTrue);
      expect((await repo.getInstalledApps()).valueOrNull!.single.packageName,
          'com.new');
    });

    test('older success is not cached after a newer read fails', () async {
      final service = _GatedAppsService();
      final repo = InstalledAppsRepositoryImpl(service);
      final oldRead = repo.getInstalledApps();
      final newerRead = repo.getInstalledApps();
      service.requests[1].complete(Result.failure(StateError('scan failed')));
      expect((await newerRead).isFailure, isTrue);
      service
          .complete(0, const [AppEntry(packageName: 'com.old', label: 'Old')]);
      expect((await oldRead).isSuccess, isTrue);
      final retry = repo.getInstalledApps();
      expect(service.requests, hasLength(3));
      service
          .complete(2, const [AppEntry(packageName: 'com.new', label: 'New')]);
      expect((await retry).valueOrNull!.single.packageName, 'com.new');
    });

    test('service failures propagate as Failures', () async {
      final InstalledAppsRepository repo =
          InstalledAppsRepositoryImpl(_FailingAppsService());
      final result = await repo.getInstalledApps();
      expect(result.isFailure, isTrue);
    });
  });

  group('AppContainer.inMemory wiring', () {
    test('installedApps repository is wired over the static service', () async {
      final AppContainer container = AppContainer.inMemory(apps: seed);
      final List<AppEntry> apps = (await container.installedApps
              .getInstalledApps(includeSystemApps: true))
          .valueOrNull!;
      expect(apps.map((AppEntry a) => a.packageName),
          isNot(contains('com.smartapplock.app')));
      expect(apps.map((AppEntry a) => a.packageName), contains('com.whatsapp'));
    });
  });
}

/// Always-failing service used to exercise failure propagation.
class _FailingAppsService implements InstalledAppsService {
  @override
  Future<Result<List<AppEntry>>> getInstalledApps({
    bool includeSystemApps = false,
  }) async =>
      Result.failure(StateError('simulated platform failure'));

  @override
  Future<Result<Uint8List?>> getAppIcon(String packageName) async =>
      Result.failure(StateError('simulated platform failure'));

  @override
  Future<Result<List<AppEntry>>> getRecentlyUsedApps({int limit = 10}) async =>
      Result.failure(StateError('n/a'));

  @override
  Future<Result<bool>> hasUsageAccess() async =>
      Result.failure(StateError('n/a'));

  @override
  Future<Result<void>> requestUsageAccess() async =>
      Result.failure(StateError('n/a'));

  @override
  Future<Result<String?>> getForegroundPackage() async =>
      Result.failure(StateError('n/a'));

  @override
  Future<Result<void>> launchApp(String packageName) async =>
      Result.failure(StateError('n/a'));
}

class _GatedAppsService extends StaticInstalledAppsService {
  _GatedAppsService() : super(const []);
  final requests = <Completer<Result<List<AppEntry>>>>[];
  final flags = <bool>[];

  @override
  Future<Result<List<AppEntry>>> getInstalledApps(
      {bool includeSystemApps = false}) {
    flags.add(includeSystemApps);
    final pending = Completer<Result<List<AppEntry>>>();
    requests.add(pending);
    return pending.future;
  }

  void complete(int i, List<AppEntry> apps) =>
      requests[i].complete(Result.success(apps));
}
