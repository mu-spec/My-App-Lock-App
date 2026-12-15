// Phase 3B — Home screenshot CAPTURE harness (both themes, the genuine
// protection states, and the responsive viewports), kept separate from
// ordinary test runs.
//
// * Ordinary `flutter test` (full suite or this file alone): runs the
//   deterministic state assertions below and writes NO files. It does not
//   touch `goldenFileComparator` and never reads or writes goldens.
// * Capture mode (writes full-screen PNGs to `build/screenshots/home/`):
//
//     flutter test test\ui\home_screenshots_capture_test.dart --dart-define=CAPTURE_HOME_SCREENSHOTS=true
//
// Viewport configuration (logical content dimensions, not image pixels):
//   * Primary:   360 × 800 logical @ DPR 3.0  → 1080 × 2400 px PNG
//   * Standard:  390 × 844 logical @ DPR 3.0  → 1170 × 2532 px PNG
//   * Compact:   320 × 568 logical @ DPR 2.0  →  640 × 1136 px PNG
//   * Compact+2× text: 320 × 568 @ DPR 2.0 with TextScaler.linear(2)
// Realistic system insets: status bar 24dp top, gesture nav 16dp bottom
// (FakeViewPadding). Rasterization uses `toImage(pixelRatio: view DPR)`
// — the view DPR is applied exactly once (physicalSize = logical × DPR
// defines the view; toImage multiplies back), so no double scaling.
// All view settings are restored via `tester.view.reset` in teardown.
//
// SIMULATED: production widgets, router, Phase 7 health engine + monitor
// and the in-memory container's static services — no Android services are
// observed. Captures are real Flutter renders, not design previews.
//
// Arena workflow note: written (not executed) during the Phase 3B
// checkpoint; execution happens on the maintainer's machine.

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/router.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/security/credentials/biometric_options.dart';
import 'package:smart_app_lock/services/biometric_service.dart';
import 'package:smart_app_lock/services/impl/static_overlay_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_watcher_service.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

const String _pkg = 'com.example.private';

class _Bio implements BiometricService {
  @override
  Future<Result<bool>> isSupported() async => Result.success(true);

  @override
  Future<Result<Set<BiometricKind>>> availableKinds() async =>
      Result.success(<BiometricKind>{BiometricKind.strong});

  @override
  Future<Result<bool>> authenticate({
    required String reason,
    BiometricOptions? options,
  }) async =>
      Result.success(false);
}

class _Fx {
  _Fx(this.container);

  final AppContainer container;

  StaticWatcherService get watcher => container.watcher as StaticWatcherService;
  StaticOverlayLockService get overlay =>
      container.overlay as StaticOverlayLockService;

  /// A healthy simulated device; [pin]/[app] control configuration.
  static Future<_Fx> create({bool pin = true, bool app = true}) async {
    final AppContainer c = AppContainer.inMemory(
      biometrics: _Bio(),
      accessibilityEnabled: true,
      overlayGranted: true,
    );
    if (pin) await c.auth.enrollPin('2468');
    if (app) {
      await c.protectedApps.add(
        ProtectedApp(
          packageName: _pkg,
          label: 'Private',
          addedAt: DateTime(2026, 11, 1),
        ),
      );
    }
    (c.watcher as StaticWatcherService)
      ..protectionConfigured = pin && app
      ..running = true
      ..accessibilityServiceConnected = true
      ..shieldArmed = true
      ..challengePending = false
      ..backgroundRestricted = false
      ..powerSaveMode = false
      ..ignoringBatteryOptimizations = false
      ..sdkInt = 34;
    return _Fx(c);
  }
}

void main() {
  const bool captureMode = bool.fromEnvironment('CAPTURE_HOME_SCREENSHOTS');

  setUpAll(() async {
    if (!captureMode) {
      return; // Suite mode: assertions only, no files, no font preflight.
    }
    final List<String> files = _robotoFonts;
    if (files.isEmpty) {
      fail(<String>[
        'Roboto render-font preflight failed (screenshot capture mode).',
        'Searched, in order: \$FLUTTER_ROOT, the Flutter SDK that owns the',
        'running flutter_tester, the flutter executable on PATH, and sibling',
        'directories of the working directory. Expected files at',
        '<flutter-sdk>/bin/cache/artifacts/material_fonts/Roboto-{Regular,Medium,Bold,Black}.ttf.',
        'Fix: set FLUTTER_ROOT to the SDK used to run this test, or put that',
        'SDK on PATH, then re-run the capture command.',
      ].join('\n'));
    }
    final FontLoader loader = FontLoader('Roboto');
    for (final String path in files) {
      final Uint8List bytes = await File(path).readAsBytes();
      loader.addFont(Future<ByteData>.value(
          ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.length)));
    }
    await loader.load();
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });

  final GlobalKey captureFrameKey = GlobalKey(debugLabel: 'captureFrame');

  /// Pumps [app] inside a dedicated RepaintBoundary used only for capture.
  Future<void> frame(WidgetTester tester, Widget app) async {
    await tester.pumpWidget(RepaintBoundary(key: captureFrameKey, child: app));
  }

  /// Viewport setup: logical size × DPR = physical pixels. Realistic
  /// system insets (status bar / gesture navigation). Restored on teardown.
  Future<void> viewport(
    WidgetTester tester,
    Size logical,
    double dpr,
  ) async {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = Size(
      logical.width * dpr,
      logical.height * dpr,
    );
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);
  }

  /// Writes the framed tree to `build/screenshots/home/<name>.png` at the
  /// view's DPR (single scaling pass). No-op unless capture mode is on.
  Future<void> capture(WidgetTester tester, String name) async {
    if (!captureMode) {
      return;
    }
    final RenderRepaintBoundary boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(captureFrameKey));
    // Rasterization, PNG encoding and file I/O are real asynchronous work;
    // widget tests run inside a FakeAsync zone where those futures never
    // settle, so perform them through tester.runAsync.
    final int written = (await tester.runAsync<int>(() async {
          final ui.Image image =
              await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
          final ByteData? data =
              await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          if (data == null) {
            return 0;
          }
          final File out = File('build/screenshots/home/$name.png');
          await out.parent.create(recursive: true);
          await out.writeAsBytes(data.buffer.asUint8List(), flush: true);
          return data.lengthInBytes;
        })) ??
        0;
    expect(written, greaterThan(0),
        reason: 'PNG capture of $name must be written to disk');
  }

  /// Full shell (router + bottom nav) with the in-memory container.
  ///
  /// [scaler] applies an accessibility text scale via the MaterialApp
  /// builder (logical layout breakpoints stay in logical pixels — the
  /// scaler changes text metrics, not the view geometry).
  /// [settle] is false for states whose animations never settle (the
  /// genuine checking state drives an indeterminate spinner).
  Future<void> pumpShell(
    WidgetTester tester,
    AppContainer? container, {
    Brightness brightness = Brightness.light,
    Size logical = const Size(360, 800),
    double dpr = 3.0,
    TextScaler scaler = TextScaler.noScaling,
    bool settle = true,
  }) async {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await viewport(tester, logical, dpr);
    final Widget app = MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      builder: identical(scaler, TextScaler.noScaling)
          ? null
          : (BuildContext context, Widget? child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: scaler),
                child: child!,
              ),
      onGenerateRoute: AppRouter.onGenerateRoute,
      onGenerateInitialRoutes: AppRouter.onGenerateInitialRoutes,
    );
    await frame(
      tester,
      container == null ? app : AppScope(container: container, child: app),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  Finder inStatus(Finder matching) => find.descendant(
        of: find.byKey(const Key('home_protection_status')),
        matching: matching,
      );

  Finder heroAsset(String asset) => find.descendant(
        of: find.byKey(const Key('home_protection_status')),
        matching: find.byWidgetPredicate(
          (Widget w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == asset,
        ),
      );

  // -- Suite-mode assertions (run in BOTH modes; no files written) --------

  testWidgets('suite: secure state, genuine art and scheduling nav icon',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(tester, fx.container);

    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    expect(heroAsset('assets/home_status/hero_secure.png'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    final NavigationBar nav =
        tester.widget<NavigationBar>(find.byType(NavigationBar));
    final NavigationDestination smart =
        nav.destinations[2] as NavigationDestination;
    expect((smart.selectedIcon as Icon).icon, Icons.schedule);
    expect((smart.icon as Icon).icon, Icons.schedule_outlined);
    expect(find.byIcon(Icons.auto_awesome), findsNothing);
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
  });

  // -- Primary viewport (360 × 800 @ 3× → 1080 × 2400) -------------------

  testWidgets('capture: secure — dark (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(tester, fx.container, brightness: Brightness.dark);
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    await capture(tester, 'home_secure_dark');
  });

  testWidgets('capture: secure — light (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(tester, fx.container, brightness: Brightness.light);
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    await capture(tester, 'home_secure_light');
  });

  testWidgets('capture: attention — dark (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    // Background restriction is an attention-severity health issue while
    // protection keeps running (engine: HealthIssueCode.backgroundRestricted).
    fx.watcher.backgroundRestricted = true;
    await pumpShell(tester, fx.container, brightness: Brightness.dark);
    expect(
        inStatus(find.text(HealthPresentation.attentionTitle)), findsOneWidget);
    await capture(tester, 'home_attention_dark');
  });

  testWidgets('capture: offline (overlay missing) — light (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    fx.overlay.overlayGranted = false;
    await pumpShell(tester, fx.container, brightness: Brightness.light);
    expect(
        inStatus(find.text(HealthPresentation.offlineTitle)), findsOneWidget);
    await capture(tester, 'home_offline_light');
  });

  testWidgets('capture: empty protected-apps state — dark (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create(app: false);
    await pumpShell(tester, fx.container, brightness: Brightness.dark);
    expect(find.byKey(const Key('home_apps_empty')), findsOneWidget);
    expect(find.text('Choose apps'), findsOneWidget);
    await capture(tester, 'home_empty_dark');
  });

  testWidgets('capture: unavailable (no container) — dark (primary 360dp)',
      (WidgetTester tester) async {
    await viewport(tester, const Size(360, 800), 3.0);
    await frame(
      tester,
      MaterialApp(
        theme: AppTheme.dark,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(inStatus(find.text(HealthPresentation.unavailableTitle)),
        findsOneWidget);
    await capture(tester, 'home_unavailable_dark');
  });

  testWidgets('capture: quick actions scrolled into view — dark',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(tester, fx.container, brightness: Brightness.dark);
    await tester.drag(
      find.byKey(const Key('home_dashboard_scroll')),
      const Offset(0, -1400),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quick_access_security')), findsOneWidget);
    await capture(tester, 'home_quick_actions_dark');
  });

  // -- Genuine checking state (controlled pumping, no settle) -------------

  testWidgets('capture: genuine checking state — dark (primary 360dp)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    // Boot normally first so a genuine SECURE report exists…
    await pumpShell(tester, fx.container, brightness: Brightness.dark);
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);

    // …then hold the health bridge open (test seam on the static service)
    // and trigger an explicit re-check: the controller hides the previous
    // SECURE while the after-change refresh is in flight, so Home shows
    // the genuine checking state (title + spinner + "Checking…" button).
    fx.watcher.getHealthGate = Completer<void>();
    await tester.ensureVisible(find.byKey(const Key('home_check_again')));
    await tester.tap(find.byKey(const Key('home_check_again')));
    // Controlled pumping instead of pumpAndSettle: the indeterminate
    // spinner never settles while the probe is gated. Fake-async time
    // stays far below the monitor's 3s probe timeout.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(
        inStatus(find.text(HealthPresentation.checkingTitle)), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final TextButton checkAgain =
        tester.widget<TextButton>(find.byKey(const Key('home_check_again')));
    expect((checkAgain.child as Text).data, 'Checking…');
    expect(checkAgain.onPressed, isNull, reason: 'disabled while checking');
    await capture(tester, 'home_checking_dark');

    // Release the gate so the probe completes and no timer outlives the
    // test (the monitor bounds every read with a 3s timeout).
    fx.watcher.getHealthGate!.complete();
    fx.watcher.getHealthGate = null;
    await tester.pumpAndSettle();
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
  });

  // -- Additional responsive viewports ------------------------------------

  testWidgets('capture: standard 390dp phone — dark (secure)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(
      tester,
      fx.container,
      brightness: Brightness.dark,
      logical: const Size(390, 844),
      dpr: 3.0,
    );
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, 'home_secure_dark_390');
  });

  testWidgets('capture: compact 320×568 — dark (secure)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(
      tester,
      fx.container,
      brightness: Brightness.dark,
      logical: const Size(320, 568),
      dpr: 2.0,
    );
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, 'home_compact_dark_320');
  });

  testWidgets('capture: compact 320×568 at 2× text — dark (secure)',
      (WidgetTester tester) async {
    final _Fx fx = await _Fx.create();
    await pumpShell(
      tester,
      fx.container,
      brightness: Brightness.dark,
      logical: const Size(320, 568),
      dpr: 2.0,
      scaler: const TextScaler.linear(2),
    );
    expect(inStatus(find.text(HealthPresentation.secureTitle)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await capture(tester, 'home_compact_dark_320_2x_text');
  });
}

// -- Roboto resolution (deterministic, Windows-compatible) -----------------

List<String> get _robotoFonts {
  final String? envRoot = Platform.environment['FLUTTER_ROOT'];
  final List<String> roots = <String>[
    if (envRoot != null && envRoot.trim().isNotEmpty)
      envRoot.trim().replaceFirst(RegExp(r'[/\\]+$'), ''),
    if (_testerSdkRoot != null) _testerSdkRoot!,
    ..._flutterRootsFromPath(),
    Directory.current.parent.path,
    Directory.current.path,
  ];
  const List<String> weights = <String>[
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ];
  for (final String base in roots) {
    for (final String sdk in <String>[base, '$base/flutter']) {
      final String dir = '$sdk/bin/cache/artifacts/material_fonts';
      if (File('$dir/Roboto-Regular.ttf').existsSync()) {
        return weights.map<String>((String w) => '$dir/$w').toList();
      }
    }
  }
  return <String>[];
}

String? get _testerSdkRoot {
  try {
    final String exe = Platform.resolvedExecutable;
    final Match? m = RegExp(
            r'([\\/])bin[\\/]cache[\\/]dart-sdk[\\/]bin[\\/]flutter_tester(?:\.exe)?$')
        .firstMatch(exe);
    if (m == null) {
      return null;
    }
    return exe.substring(0, m.start);
  } on Object {
    return null;
  }
}

Iterable<String> _flutterRootsFromPath() sync* {
  final String? path = Platform.environment['PATH'];
  if (path == null) {
    return;
  }
  // Windows installs expose flutter.bat / flutter.cmd / flutter.exe in
  // <sdk>\bin next to the extensionless POSIX script; accept all four so
  // PATH resolution works on every host layout.
  const List<String> names = <String>[
    'flutter',
    'flutter.bat',
    'flutter.cmd',
    'flutter.exe',
  ];
  for (final String entry in path.split(Platform.pathSeparator)) {
    if (entry.isEmpty) {
      continue;
    }
    for (final String name in names) {
      final File script = File('$entry${Platform.pathSeparator}$name');
      if (!script.existsSync()) {
        continue;
      }
      String resolved;
      try {
        resolved = script.resolveSymbolicLinksSync();
      } on FileSystemException {
        resolved = script.absolute.path;
      }
      resolved = resolved.replaceAll('/', Platform.pathSeparator);
      final String suffix =
          '${Platform.pathSeparator}bin${Platform.pathSeparator}$name';
      if (resolved.endsWith(suffix)) {
        final String root =
            resolved.substring(0, resolved.length - suffix.length);
        if (root.isNotEmpty) {
          yield root;
        }
      }
      break;
    }
  }
}
