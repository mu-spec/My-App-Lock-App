import 'dart:convert';

import 'package:flutter/services.dart';

import '../../data/models/app_entry.dart';
import '../../utilities/result.dart';
import '../installed_apps_service.dart';

/// Production [InstalledAppsService] backed by the native PackageManager.
///
/// Wire format (channel `smart_app_lock/apps`):
///  * method `getInstalledApps`, arguments `{includeSystemApps: bool}`
///  * result: a list of maps with keys
///    `packageName` (String), `label` (String), `isSystemApp` (bool),
///    `versionName` (String?)
///
/// The native side returns only **launchable** applications (those with a
/// MAIN/LAUNCHER intent) — i.e. exactly the apps that are appropriate for
/// App Lock selection — and never returns this app's own package.
///
/// Usage-access methods are declared by the contract but deliberately not
/// wired yet: they fail closed until the usage-stats phase implements the
/// native side, so callers can safely feature-gate on the failure.
class MethodChannelInstalledAppsService implements InstalledAppsService {
  MethodChannelInstalledAppsService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('smart_app_lock/apps');

  static const String _channelName = 'smart_app_lock/apps';

  final MethodChannel _channel;

  /// Decoded icon bytes per package so icons are fetched once per session.
  final Map<String, Uint8List?> _iconCache = <String, Uint8List?>{};

  @override
  Future<Result<Uint8List?>> getAppIcon(String packageName) async {
    if (_iconCache.containsKey(packageName)) {
      return Result.success(_iconCache[packageName]);
    }
    try {
      final String? base64 =
          await _channel.invokeMethod<String>('getAppIcon', <String, dynamic>{
        'packageName': packageName,
      });
      final Uint8List? bytes = base64 == null ? null : base64Decode(base64);
      _iconCache[packageName] = bytes;
      return Result.success(bytes);
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      return Result.failure(e);
    }
  }

  @override
  Future<Result<List<AppEntry>>> getInstalledApps({
    bool includeSystemApps = false,
  }) async {
    try {
      final List<dynamic>? raw = await _channel
          .invokeMethod<List<dynamic>>('getInstalledApps', <String, dynamic>{
        'includeSystemApps': includeSystemApps,
      });
      // A null or malformed reply is not a complete scan. In particular,
      // never silently drop an invalid row and establish a partial baseline.
      if (raw == null) {
        return Result.failure(const FormatException('Missing app catalog'));
      }
      final List<AppEntry> apps = <AppEntry>[];
      final Set<String> packages = <String>{};
      for (final dynamic item in raw) {
        if (item is! Map ||
            item['packageName'] is! String ||
            (item['packageName'] as String).isEmpty ||
            item['label'] is! String ||
            item['isSystemApp'] is! bool ||
            (item['versionName'] != null && item['versionName'] is! String)) {
          throw const FormatException('Invalid app catalog entry');
        }
        final AppEntry app = AppEntry.fromJson(item.cast<String, dynamic>());
        if (!packages.add(app.packageName)) {
          throw const FormatException('Duplicate app catalog entry');
        }
        apps.add(app);
      }
      return Result.success(apps);
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      // No native handler (e.g. running on a host without the plugin) —
      // fail closed, never fabricate an app list.
      return Result.failure(e);
    } on FormatException catch (e) {
      return Result.failure(e);
    } on TypeError catch (e) {
      return Result.failure(e);
    }
  }

  @override
  Future<Result<List<AppEntry>>> getRecentlyUsedApps({int limit = 10}) async {
    // Usage-stats enumeration arrives in the watcher phase; the
    // capability itself is exposed via hasUsageAccess/requestUsageAccess.
    return Result.failure(
      StateError('Usage enumeration is not implemented yet.'),
    );
  }

  @override
  Future<Result<bool>> hasUsageAccess() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('hasUsageAccess');
      return Result.success(granted ?? false);
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      return Result.failure(e);
    }
  }

  @override
  Future<Result<void>> requestUsageAccess() async {
    try {
      final bool? opened =
          await _channel.invokeMethod<bool>('requestUsageAccess');
      if (opened == true) {
        return Result.success(null);
      }
      return Result.failure(
        StateError('Could not open the usage access settings screen.'),
      );
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      return Result.failure(e);
    }
  }

  @override
  Future<Result<String?>> getForegroundPackage() async {
    try {
      final String? package =
          await _channel.invokeMethod<String>('getForegroundPackage');
      // null = unknown (no usage access or backend failure) — the native
      // check is total, so a null result is a legitimate answer, not an
      // error.
      return Result.success(package);
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      return Result.failure(e);
    }
  }

  @override
  Future<Result<void>> launchApp(String packageName) async {
    try {
      final bool? launched = await _channel.invokeMethod<bool>(
        'launchApp',
        <String, dynamic>{'packageName': packageName},
      );
      if (launched == true) {
        return Result.success(null);
      }
      return Result.failure(
        StateError('Could not open the application.'),
      );
    } on PlatformException catch (e) {
      return Result.failure(e);
    } on MissingPluginException catch (e) {
      return Result.failure(e);
    }
  }

  /// The channel name, exported for tests.
  static String get channelName => _channelName;
}
