import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_key_value_store.dart';
import 'package:smart_app_lock/data/storage/impl/preferences_store_impl.dart';
import 'package:smart_app_lock/data/storage/preferences_store.dart';

class _FailingWrites extends InMemoryKeyValueStore {
  bool fail = false;
  @override
  Future<void> setString(String key, String value) async {
    await super.setString(key, value); // mimic a cached write before failure
    if (fail) throw StateError('write failed');
  }
}

void main() {
  test('first catalog is the baseline; later apps stay new until reviewed',
      () async {
    final kv = InMemoryKeyValueStore();
    final prefs = PreferencesStoreImpl(kv);
    expect(await prefs.reviewedApps({'com.old'}), {'com.old'});
    expect(await prefs.reviewedApps({'com.old', 'com.new'}), {'com.old'});
    final restarted = PreferencesStoreImpl(kv);
    expect(await restarted.reviewedApps({'com.old', 'com.new'}), {'com.old'});
    await restarted.markAppsReviewed({'com.new'});
    expect(await prefs.reviewedApps({}), {'com.old', 'com.new'});
  });

  test('concurrent review writes preserve both sets', () async {
    final prefs = PreferencesStoreImpl(InMemoryKeyValueStore());
    await prefs.reviewedApps({'com.old'});
    await Future.wait([
      prefs.markAppsReviewed({'com.one'}),
      prefs.markAppsReviewed({'com.two'}),
    ]);
    expect(await prefs.reviewedApps({}), {'com.old', 'com.one', 'com.two'});
  });

  test('corrupt or future records are not silently overwritten', () async {
    final kv = InMemoryKeyValueStore();
    final prefs = PreferencesStoreImpl(kv);
    for (final raw in ['bad json', '{"v":2,"apps":[]}', '{"v":1,"apps":[7]}']) {
      await kv.setString(AppPrefKeys.reviewedApps, raw);
      await expectLater(prefs.reviewedApps({'com.old'}), throwsFormatException);
      await expectLater(
          prefs.markAppsReviewed({'com.new'}), throwsFormatException);
      expect(await kv.getString(AppPrefKeys.reviewedApps), raw);
    }
  });

  test('failed writes do not report review and restore cached state', () async {
    final kv = _FailingWrites();
    final prefs = PreferencesStoreImpl(kv);
    await prefs.reviewedApps({'com.old'});
    kv.fail = true;
    await expectLater(prefs.markAppsReviewed({'com.new'}), throwsStateError);
    expect(await prefs.reviewedApps({}), {'com.old'});
  });

  test('failed baseline initialization never claims success', () async {
    final kv = _FailingWrites()..fail = true;
    final prefs = PreferencesStoreImpl(kv);
    await expectLater(prefs.reviewedApps({'com.old'}), throwsStateError);
    expect(await kv.getString(AppPrefKeys.reviewedApps), isNull);
  });
}
