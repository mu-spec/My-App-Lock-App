import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/splash/startup_gate.dart';

/// Phase 1 visual deliverables: full-resolution golden renders of the
/// premium Splash and Welcome, produced from the implemented Flutter
/// widgets (not concept mockups).
///
/// Run with `flutter test --update-goldens test/ui/premium_screenshots_test.dart`
/// to regenerate the PNGs in `test/goldens/`. The suite itself compares,
/// so the renders stay verified on every full test run.
///
/// FONT LOADING (reproducible across supported environments): plain widget
/// tests render with the blocky test font unless a real typeface is
/// registered, so this harness loads Roboto — the app's platform font —
/// from the local Flutter SDK, where it ships for every install
/// (`bin/cache/artifacts/material_fonts`). Resolution is deterministic, in
/// order: the FLUTTER_ROOT environment variable, the Flutter SDK that owns
/// the running `flutter_tester` binary (derived from
/// Platform.resolvedExecutable), the `flutter` executable on PATH, and a
/// sibling SDK directory. If Roboto still cannot be resolved the test file
/// fails its preflight with actionable instructions — it never silently
/// skips, never regenerates baselines to pass, and never compares against
/// a substitute typeface. Golden baselines change only through an
/// explicit, reviewable `flutter test --update-goldens` run.
void main() {
  setUpAll(() async {
    final List<String> files = _robotoFonts;
    if (files.isEmpty) {
      // Explicit environment preflight failure: goldens require the exact
      // typeface they were captured with. Skipping would hide a broken
      // environment; substituting a font would corrupt the comparison.
      fail(<String>[
        'Roboto golden-font preflight failed: no Roboto weights found.',
        'Searched, in order: \$FLUTTER_ROOT, the Flutter SDK that owns',
        'the running flutter_tester, the flutter executable on PATH, and',
        'sibling directories of the working directory. Expected files at',
        '<flutter-sdk>/bin/cache/artifacts/material_fonts/Roboto-{Regular,Medium,Bold,Black}.ttf.',
        'Fix: set FLUTTER_ROOT to the Flutter SDK used to run this test',
        '(e.g. FLUTTER_ROOT=\$(dirname \$(dirname \$(command -v flutter))) on',
        'macOS/Linux, or setx FLUTTER_ROOT C:\\flutter on Windows), or put',
        'that SDK on PATH, then re-run. Do NOT regenerate golden baselines',
        'to work around a missing font.',
      ].join('\n'));
    }
    final FontLoader loader = FontLoader('Roboto');
    for (final String path in files) {
      final Uint8List bytes = await File(path).readAsBytes();
      // Offset/length-exact view: a plain view of a pooled buffer can
      // hand the engine garbage and the font silently fails to parse.
      loader.addFont(Future<ByteData>.value(ByteData.view(
          bytes.buffer, bytes.offsetInBytes, bytes.length)));
    }
    await loader.load();
    // The engine installs registered fonts slightly after load() acks;
    // give it real time before the first layout caches text styles.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _robotoLoaded = true;
  });

  /// Golden comparison needs the exact typeface the baselines were
  /// captured with; without it the test fails loudly — never a silent
  /// skip, a baseline regeneration, or a substitute-font pass.
  void requireRoboto() {
    if (!_robotoLoaded) {
      fail('Roboto golden-font preflight did not run; see the failure '
          'message from setUpAll for resolution steps.');
    }
  }

  /// Premium splash at the 390 × 844 reference viewport (1170 × 2532 @3x).
  testWidgets('premium splash at 390x844', (tester) async {
    requireRoboto();
    if (!_robotoLoaded) return;
    await _pumpSplash(tester,
        physicalSize: const Size(1170, 2532), dpr: 3);
    await _expectSplashReady(tester);
    await expectLater(find.byType(SplashScreen),
        matchesGoldenFile('../goldens/premium_splash_390x844.png'));
  });

  /// Premium welcome at the 390 × 844 reference viewport (1170 × 2532 @3x).
  testWidgets('premium welcome at 390x844', (tester) async {
    requireRoboto();
    if (!_robotoLoaded) return;
    await _pumpWelcome(tester,
        physicalSize: const Size(1170, 2532), dpr: 3);
    await expectLater(find.byType(OnboardingScreen),
        matchesGoldenFile('../goldens/premium_welcome_390x844.png'));
  });

  /// Compact splash at 320 × 568 (960 × 1704 @3x).
  testWidgets('compact splash at 320x568', (tester) async {
    requireRoboto();
    if (!_robotoLoaded) return;
    await _pumpSplash(tester,
        physicalSize: const Size(960, 1704), dpr: 3);
    await _expectSplashReady(tester);
    await expectLater(find.byType(SplashScreen),
        matchesGoldenFile('../goldens/compact_splash_320x568.png'));
  });

  /// Compact welcome at 320 × 568 (960 × 1704 @3x).
  testWidgets('compact welcome at 320x568', (tester) async {
    requireRoboto();
    if (!_robotoLoaded) return;
    await _pumpWelcome(tester,
        physicalSize: const Size(960, 1704), dpr: 3);
    await expectLater(find.byType(OnboardingScreen),
        matchesGoldenFile('../goldens/compact_welcome_320x568.png'));
  });

  /// Large-text (2×) welcome at the reference viewport.
  testWidgets('large text welcome at 390x844 2x', (tester) async {
    requireRoboto();
    if (!_robotoLoaded) return;
    await _pumpWelcome(tester,
        physicalSize: const Size(1170, 2532),
        dpr: 3,
        textScale: 2);
    await expectLater(find.byType(OnboardingScreen),
        matchesGoldenFile('../goldens/large_text_welcome_390x844.png'));
  });
}

bool _robotoLoaded = false;

/// Flutter SDK root derived from the running flutter_tester executable
/// (`<sdk>/bin/cache/dart-sdk/bin/flutter_tester` → `<sdk>`).
String? get _testerSdkRoot {
  try {
    final String exe = Platform.resolvedExecutable;
    final Match? m = RegExp(
            r'([\\/])bin[\\/]cache[\\/]dart-sdk[\\/]bin[\\/]flutter_tester(?:\.exe)?$')
        .firstMatch(exe);
    if (m == null) return null;
    return exe.substring(0, m.start);
  } on Object {
    return null;
  }
}

/// All Roboto weights the baselines were captured with, or empty when the
/// local Flutter SDK cannot be located.
List<String> get _robotoFonts {
  final List<String> roots = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      Platform.environment['FLUTTER_ROOT']!,
    // The SDK that owns the running flutter_tester binary — deterministic
    // even when FLUTTER_ROOT is unset and flutter is not on PATH.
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

/// SDK roots derived from every `flutter` executable on PATH.
Iterable<String> _flutterRootsFromPath() sync* {
  final String? path = Platform.environment['PATH'];
  if (path == null) {
    return;
  }
  for (final String entry in path.split(Platform.pathSeparator)) {
    if (entry.isEmpty) {
      continue;
    }
    try {
      final String resolved =
          File('$entry/flutter').resolveSymbolicLinksSync();
      final String root = resolved.replaceFirst(RegExp(r'/bin/flutter$'), '');
      if (root.isNotEmpty && root != resolved) {
        yield root;
      }
    } on FileSystemException {
      // Not a flutter executable — keep scanning PATH.
    }
  }
}

Future<void> _pumpSplash(
  WidgetTester tester, {
  required Size physicalSize,
  required double dpr,
}) async {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  // The gate never completes: the splash stays mounted for the capture.
  await tester.pumpWidget(
      StartupGate(initialize: () => Completer<Widget>().future));
  await tester.pump(const Duration(milliseconds: 50));
  // Real image decoding runs outside the test fake-async zone; precache
  // under runAsync so the emblem is painted in the golden.
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/illustrations/shield_padlock_hero.png'),
      tester.element(find.byType(SplashScreen)),
    );
  });
  // Deterministic frames: image decode + a fixed point of the float/pulse
  // loops (the splash intentionally never settles while visible).
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _expectSplashReady(WidgetTester tester) async {
  expect(find.byKey(const Key('splash_title')), findsOneWidget);
  expect(find.text('Your Privacy. Protected.'), findsOneWidget);
  expect(find.byKey(const Key('splash_loading')), findsOneWidget);
  // One frame of grace for async image decode, then the emblem must be
  // painted without layout exceptions (overflow fails the test outright).
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _pumpWelcome(
  WidgetTester tester, {
  required Size physicalSize,
  required double dpr,
  double textScale = 1,
}) async {
  tester.view.physicalSize = physicalSize;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: AppContainer.inMemory(),
    child: MaterialApp(
      theme: DsThemes.build(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const OnboardingScreen(),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/illustrations/welcome_isometric_phone.png'),
      tester.element(find.byType(OnboardingScreen)),
    );
  });
  await tester.pumpAndSettle();
  expect(find.text(OnboardingScreen.welcomeTitle), findsOneWidget);
  expect(find.text(OnboardingScreen.getStartedLabel), findsOneWidget);
}
