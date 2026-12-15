import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/design_system/ds_palette_override.dart';
import 'package:smart_app_lock/protection/health/protection_health_engine.dart';
import 'package:smart_app_lock/protection/health/protection_health_monitor.dart';
import 'package:smart_app_lock/services/accessibility_lock_service.dart';
import 'package:smart_app_lock/security/credentials/biometric_options.dart';
import 'package:smart_app_lock/services/biometric_service.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_health_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/pattern/pattern_unlock_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/overlay_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/usage_access_screen.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_unlock_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

/// Phase 2 onboarding screenshot CAPTURE harness — an explicitly invoked
/// capture operation, kept separate from ordinary test runs.
///
/// * Ordinary `flutter test` (full suite or this file alone): runs the
///   deterministic state assertions below and writes NO files. Phase 1
///   golden baselines are never read, written or compared here — this file
///   does not touch `goldenFileComparator` at all.
/// * Capture mode (writes full-screen PNGs to `test/goldens_onboarding/`):
///
///     flutter test test/ui/premium_onboarding_screenshots_test.dart --dart-define=CAPTURE_ONBOARDING_SCREENSHOTS=true
///
/// Windows/macOS/Linux all work: output paths are project-relative and
/// Roboto resolution handles `FLUTTER_ROOT`, the running `flutter_tester`'s
/// SDK (`.exe`-aware) and `PATH`. If fonts cannot be resolved in capture
/// mode the run FAILS with actionable instructions — never a silent skip.
void main() {
  const bool captureMode =
      bool.fromEnvironment('CAPTURE_ONBOARDING_SCREENSHOTS');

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

  Future<void> standardPhone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532); // 390x844 @3x
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Writes the framed tree to `test/goldens_onboarding/<name>.png` at the
  /// logical-size × device-pixel-ratio (1170×2532 on the standard phone).
  /// No-op unless capture mode is enabled.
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
          final File out = File('test/goldens_onboarding/$name.png');
          await out.parent.create(recursive: true);
          await out.writeAsBytes(data.buffer.asUint8List(), flush: true);
          return data.lengthInBytes;
        })) ??
        0;
    expect(written, greaterThan(0),
        reason: 'PNG capture of $name must be written to disk');
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> tapDigits(WidgetTester tester, String digits) async {
    for (final String d in digits.split('')) {
      await tester.ensureVisible(find.byKey(Key('pin_key_$d')));
      await tester.tap(find.byKey(Key('pin_key_$d')));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
  }

  /// Draws a pattern through the given 1-based node ids (same gesture
  /// sequence the passing group-two suite uses).
  Future<void> drawPattern(WidgetTester tester, List<int> nodes) async {
    await tester.ensureVisible(find.byType(DsPatternGrid));
    await tester.pumpAndSettle();
    final Rect rect = tester.getRect(find.byType(DsPatternGrid));
    Offset point(int n) =>
        rect.topLeft + DsPatternGrid.nodeCenter(n, rect.size);
    final TestGesture g = await tester.startGesture(point(nodes.first));
    await tester.pump();
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    Offset current = point(nodes.first).translate(20, 0);
    for (final int n in nodes.skip(1)) {
      final Offset end = point(n);
      for (int i = 1; i <= 6; i++) {
        await g.moveTo(Offset.lerp(current, end, i / 6)!);
        await tester.pump();
      }
      current = end;
    }
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> pumpOnboarding(WidgetTester tester, AppContainer c) async {
    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: DsThemes.build(Brightness.light),
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Enrolls a fresh 4-digit PIN through the real production flow and
  /// leaves the tester on the biometric step.
  Future<void> enrollPinToBiometric(WidgetTester tester, AppContainer c) async {
    await pumpOnboarding(tester, c);
    await tapText(tester, OnboardingScreen.getStartedLabel);
    await tapText(tester, OnboardingScreen.pinOptionTitle);
    await tapText(tester, '4-digit PIN');
    await tapDigits(tester, '1234');
    expect(find.byKey(const Key('pin_stage_confirm_label')), findsOneWidget);
    await tapDigits(tester, '1234');
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);
    await tapText(tester, 'Done');
    await tester.pumpAndSettle();
  }

  // The fixture classes (_Bio, _Accessibility, _CannedHealthMonitor,
  // _PendingHealthMonitor) and buildHealthReport() are declared at the
  // library level after main(): Dart does not permit local class
  // declarations inside a function body.

  // ------------------------------------------------------------ A · unlock

  testWidgets('capture: unlock method selection', (tester) async {
    await standardPhone(tester);
    await pumpOnboarding(tester, AppContainer.inMemory());
    await tapText(tester, OnboardingScreen.getStartedLabel);
    expect(find.byKey(const ValueKey<String>('onboarding_authentication')),
        findsOneWidget);
    await capture(tester, '01_unlock_method_selection');
  });

  // -------------------------------------------------------------- B · PIN

  testWidgets('capture: PIN length, creation, confirmation, success',
      (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: PinSetupScreen(credentialManager: c.auth, onboardingStyle: true),
      ),
    );
    await tester.pumpAndSettle();

    // Length selection.
    expect(find.text(PinSetupScreen.chooseLengthTitle), findsOneWidget);
    await capture(tester, '02_pin_length_selection');

    // Creation stage with partial input.
    await tapText(tester, '4-digit PIN');
    expect(find.byKey(const Key('pin_stage_create_label')), findsOneWidget);
    await tapDigits(tester, '12');
    expect(find.byKey(const Key('pin_stage_create_label')), findsOneWidget);
    await capture(tester, '03_pin_creation');

    // Confirm stage (wrong confirmation is the same stage — the wrong-pin
    // message is asserted by the preserved group-one suite).
    await tapDigits(tester, '34');
    expect(find.byKey(const Key('pin_stage_confirm_label')), findsOneWidget);
    await capture(tester, '04_pin_confirmation');

    // Success.
    await tapDigits(tester, '1234');
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);
    await capture(tester, '05_pin_success');
  });

  // ------------------------------------------------------------ C · pattern

  testWidgets('capture: pattern creation, confirmation, success',
      (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: PatternSetupScreen(
            credentialManager: c.auth, onboardingStyle: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(PatternSetupScreen.enterTitle), findsOneWidget);
    expect(find.byType(DsPatternGrid), findsOneWidget);
    await capture(tester, '06_pattern_creation');

    await drawPattern(tester, <int>[1, 2, 3, 6, 9]);
    expect(find.text(PatternSetupScreen.confirmTitle), findsOneWidget);
    await capture(tester, '07_pattern_confirmation');

    await drawPattern(tester, <int>[1, 2, 3, 6, 9]);
    expect(find.text(PatternSetupScreen.successTitle), findsOneWidget);
    await capture(tester, '08_pattern_success');
  });

  // ---------------------------------------------------------- D · biometric

  testWidgets('capture: biometric unavailable (genuine)', (tester) async {
    await standardPhone(tester);
    // Deterministic fixture: supported=false with no enrolled kinds drives
    // the real availability logic to its unsupported branch — never the
    // host machine's platform biometric APIs.
    await enrollPinToBiometric(
      tester,
      AppContainer.inMemory(
        biometrics: _Bio(
          Future<Result<bool>>.value(Result.success(false)),
          <BiometricKind>{},
        ),
      ),
    );
    expect(
        find.text(OnboardingScreen.biometricUnavailableText), findsOneWidget);
    await capture(tester, '09_biometric_unavailable');
  });

  testWidgets('capture: biometric available (genuine)', (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory(
      biometrics: _Bio(
        Future<Result<bool>>.value(Result.success(true)),
        <BiometricKind>{BiometricKind.strong},
      ),
    );
    await enrollPinToBiometric(tester, c);
    expect(find.text(OnboardingScreen.enableBiometricLabel), findsOneWidget);
    expect(find.text(OnboardingScreen.notNowLabel), findsOneWidget);
    await capture(tester, '10_biometric_available');
  });

  // -------------------------------------------------------- E · permissions

  testWidgets('capture: permissions hub (genuine partial grants)',
      (tester) async {
    await standardPhone(tester);
    // Deterministic partial fixture through the step's existing probe seam:
    // Usage access granted, Accessibility confirmed disabled, Overlay
    // explicitly probed and confirmed missing — never left unknown.
    // Notifications have no Android read under a probe override and remain
    // a genuine unknown, so unknown-state coverage stays here.
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: Scaffold(
          body: OnboardingPermissionsStep(
            onContinue: _noop,
            probes: <String, OnboardingPermissionProbe>{
              'accessibility': () async => Result.success(false),
              'overlay': () async => Result.success(false),
              'usage': () async => Result.success(true),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('onboarding_permissions')),
        findsOneWidget);
    // Scoped state assertions before capture.
    expect(
        find.byKey(const Key('onboarding_perm_usage_status')), findsOneWidget);
    expect(find.byKey(const Key('onboarding_perm_accessibility_status')),
        findsOneWidget);
    expect(find.byKey(const Key('onboarding_perm_overlay_status')),
        findsOneWidget);
    expect(find.byKey(const Key('onboarding_perm_accessibility_state')),
        findsOneWidget);
    expect(
        find.byKey(const Key('onboarding_perm_overlay_state')), findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.enabledLabel), findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.unknownLabel), findsOneWidget);
    await capture(tester, '11_permissions_hub');
  });

  testWidgets('capture: permissions hub (all granted)', (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: Scaffold(
          body: OnboardingPermissionsStep(
            onContinue: _noop,
            probes: <String, OnboardingPermissionProbe>{
              'accessibility': () async => Result.success(true),
              'overlay': () async => Result.success(true),
              'usage': () async => Result.success(true),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('onboarding_permissions')),
        findsOneWidget);
    await capture(tester, '12_permissions_all_granted');
  });

  testWidgets('capture: accessibility detail with disclosure', (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: AccessibilitySetupScreen(
          service: _Accessibility(false),
          onboardingStyle: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('not_enabled')), findsOneWidget);
    // Onboarding style uses the prominent disclosure headings; the classic
    // DsCard title is not rendered in this style.
    expect(find.text('Why we use it'), findsOneWidget);
    // The disclosure is long and lazily built: scroll until the decline
    // control is on screen so the full content is verified and captured.
    await tester.scrollUntilVisible(
      find.byKey(const Key('accessibility_decline')),
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Your privacy'), findsOneWidget);
    expect(find.text(AccessibilitySetupScreen.disclosureBody), findsOneWidget);
    expect(find.byKey(const Key('accessibility_consent_question')),
        findsOneWidget);
    expect(
        find.byKey(const Key('accessibility_open_settings')), findsOneWidget);
    expect(find.byKey(const Key('accessibility_decline')), findsOneWidget);
    await capture(tester, '13_accessibility_disclosure');
  });

  testWidgets('capture: accessibility detail (granted)', (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: AccessibilitySetupScreen(
          service: _Accessibility(true),
          onboardingStyle: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('enabled')), findsOneWidget);
    await capture(tester, '14_accessibility_granted');
  });

  testWidgets('capture: overlay permission detail (not granted)',
      (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      AppScope(
        container: AppContainer.inMemory(),
        child: MaterialApp(
          theme: onboardingTheme,
          home: const OverlaySetupScreen(onboardingStyle: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('not_granted')), findsOneWidget);
    await capture(tester, '15_overlay_detail_not_granted');
  });

  testWidgets('capture: usage access detail (granted)', (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      AppScope(
        container: AppContainer.inMemory(usageAccessGranted: true),
        child: MaterialApp(
          theme: onboardingTheme,
          home: const UsageAccessScreen(onboardingStyle: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('granted')), findsOneWidget);
    await capture(tester, '16_usage_access_granted');
  });

  // --------------------------------------------------------------- F · apps

  testWidgets('capture: choose apps (real inventory)', (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory(apps: const <AppEntry>[
      AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
      AppEntry(packageName: 'com.x8bit.bitwarden', label: 'Bitwarden'),
      AppEntry(packageName: 'pk.com.telenor.phoenix', label: 'Easypaisa'),
    ]);
    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: onboardingTheme,
          home: const OnboardingAppsStep(onDone: _noop),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('onboarding_apps')), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    await capture(tester, '17_choose_apps');
  });

  // ------------------------------------------------------- G · protection

  Future<void> pumpHealth(WidgetTester tester, AppContainer? c,
      {ProtectionHealthMonitor? monitor}) async {
    await frame(
      tester,
      c == null
          ? MaterialApp(
              theme: onboardingTheme,
              home: Scaffold(
                body: OnboardingHealthStep(
                  onFinish: _noop,
                  onReviewSetup: _noop,
                  debugMonitor: monitor,
                ),
              ),
            )
          : AppScope(
              container: c,
              child: MaterialApp(
                theme: onboardingTheme,
                home: Scaffold(
                  body: OnboardingHealthStep(
                    onFinish: _noop,
                    onReviewSetup: _noop,
                    debugMonitor: monitor,
                  ),
                ),
              ),
            ),
    );
  }

  testWidgets('capture: protection checking', (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await pumpHealth(tester, c, monitor: _PendingHealthMonitor(c));
    // One frame: the post-frame refresh starts and never settles — capture
    // the genuine in-progress state without pumpAndSettle (spinner loops).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(OnboardingHealthStep.checkingTitle), findsOneWidget);
    await capture(tester, '18_protection_checking');
  });

  testWidgets('capture: protection verified', (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await pumpHealth(tester, c,
        monitor: _CannedHealthMonitor(c, buildHealthReport()));
    await tester.pumpAndSettle();
    expect(
        find.byKey(
            const ValueKey<String>('onboarding_health_protectionActive')),
        findsOneWidget);
    await capture(tester, '19_protection_verified');
  });

  testWidgets('capture: protection incomplete', (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await pumpHealth(tester, c,
        monitor:
            _CannedHealthMonitor(c, buildHealthReport(accessibility: false)));
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('onboarding_health_setupIncomplete')),
        findsOneWidget);
    await capture(tester, '20_protection_incomplete');
  });

  testWidgets('capture: unable to verify', (tester) async {
    await standardPhone(tester);
    await pumpHealth(tester, null); // no monitor available → genuine unknown
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey<String>('onboarding_health_unableToVerify')),
        findsOneWidget);
    await capture(tester, '21_unable_to_verify');
  });

  // -------------------------------------------------- responsive samples

  testWidgets('capture: compact 320x568 PIN length', (tester) async {
    tester.view.physicalSize = const Size(640, 1136); // 320x568 @2x
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        home: PinSetupScreen(
            credentialManager: AppContainer.inMemory().auth,
            onboardingStyle: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.chooseLengthTitle), findsOneWidget);
    await capture(tester, '22_compact_320x568_pin_length');
  });

  testWidgets('capture: 2x text scale permissions hub', (tester) async {
    await standardPhone(tester);
    await frame(
      tester,
      MaterialApp(
        theme: onboardingTheme,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: OnboardingPermissionsStep(
            onContinue: _noop,
            probes: <String, OnboardingPermissionProbe>{
              'accessibility': () async => Result.success(false),
              'overlay': () async => Result.success(false),
              'usage': () async => Result.success(true),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('onboarding_permissions')),
        findsOneWidget);
    await capture(tester, '23_textscale_2x_permissions');
  });

  // ------------------------------------- operational auth (isolation)

  testWidgets('capture: operational PIN unlock (unchanged styling)',
      (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    // Enroll through the setup screen, then switch to the operational
    // unlock screen rendered with the real application theme.
    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          home: PinSetupScreen(credentialManager: c.auth, initialLength: 4),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapDigits(tester, '1234');
    await tapDigits(tester, '1234');
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);

    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          home: PinUnlockScreen(credentialManager: c.auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pin_key_1')), findsOneWidget);
    // Isolation: the operational screen carries NO onboarding palette
    // override — the premium theme cannot leak into real authentication.
    expect(
        Theme.of(tester.element(find.byType(PinUnlockScreen)))
            .extension<DsPaletteOverride>(),
        isNull);
    await capture(tester, '24_operational_pin_unlock');
  });

  testWidgets('capture: operational pattern unlock (unchanged styling)',
      (tester) async {
    await standardPhone(tester);
    final AppContainer c = AppContainer.inMemory();
    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          home: PatternSetupScreen(credentialManager: c.auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await drawPattern(tester, <int>[1, 2, 3, 6, 9]);
    await drawPattern(tester, <int>[1, 2, 3, 6, 9]);
    expect(find.text(PatternSetupScreen.successTitle), findsOneWidget);

    await frame(
      tester,
      AppScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light,
          home: PatternUnlockScreen(credentialManager: c.auth),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DsPatternGrid), findsOneWidget);
    expect(
        Theme.of(tester.element(find.byType(PatternUnlockScreen)))
            .extension<DsPaletteOverride>(),
        isNull);
    await capture(tester, '25_operational_pattern_unlock');
  });
}

void _noop() {}

// -- Test fixtures (library level; Dart forbids local class declarations) --

class _Bio implements BiometricService {
  _Bio(this.supported, this.kinds);
  final Future<Result<bool>> supported;
  final Set<BiometricKind> kinds;
  @override
  Future<Result<bool>> isSupported() => supported;
  @override
  Future<Result<Set<BiometricKind>>> availableKinds() async =>
      Result.success(kinds);
  @override
  Future<Result<bool>> authenticate(
          {required String reason, BiometricOptions? options}) async =>
      Result.success(false);
}

class _Accessibility implements AccessibilityLockService {
  _Accessibility(this.enabled);
  final bool enabled;
  @override
  Future<Result<bool>> isServiceEnabled() async => Result.success(enabled);
  @override
  Future<Result<void>> requestServiceEnable() async => Result.success(null);
  @override
  Stream<Result<String>> get foregroundPackages =>
      const Stream<Result<String>>.empty();
}

/// Canned genuine health report: real `HealthSignals` through the real
/// `ProtectionHealthEngine.evaluate` — never a production state override.
///
/// Observation and evaluation share ONE clock captured at call time, so
/// the report's age is exactly zero wherever it is later compared against
/// wall time: verified protection can never become stale in these fixtures.
ProtectionHealthReport buildHealthReport({bool accessibility = true}) {
  final DateTime clock = DateTime.now();
  return ProtectionHealthEngine.evaluate(
    HealthSignals(
      observedAt: clock,
      protectionConfigured: true,
      credentialConfigured: true,
      hasProtectedApps: true,
      nativeProtectionEnabled: true,
      overlayGranted: true,
      overlayEverGranted: true,
      accessibilityEnabled: accessibility,
      accessibilityEverGranted: true,
      accessibilityConnected: accessibility,
      usageAccessGranted: true,
      usageAccessEverGranted: true,
      nativeHealthAvailable: true,
      watcherRunning: true,
      watcherLastError: null,
      shieldArmed: true,
      notificationsGranted: true,
      backgroundRestricted: false,
      sdkInt: 34,
      powerSaveMode: false,
      biometricUnlockEnabled: false,
      biometricHardwarePresent: true,
      biometricEnrolled: true,
    ),
    now: clock,
  );
}

class _CannedHealthMonitor extends ProtectionHealthMonitor {
  _CannedHealthMonitor(AppContainer c, this._report)
      : super(
          protectedApps: c.protectedApps,
          credentials: c.auth,
          installedApps: c.installedAppsService,
          accessibility: c.accessibility,
          overlay: c.overlay,
          watcher: c.watcher,
          preferences: c.preferences,
          biometrics: c.biometrics,
        );
  final ProtectionHealthReport? _report;
  @override
  Future<ProtectionHealthReport> refresh({bool afterChange = false}) async =>
      _report!;
  @override
  ProtectionHealthReport? latest() => _report;
}

/// Refresh never settles -> the genuine "Checking..." state stays put.
class _PendingHealthMonitor extends ProtectionHealthMonitor {
  _PendingHealthMonitor(AppContainer c)
      : super(
          protectedApps: c.protectedApps,
          credentials: c.auth,
          installedApps: c.installedAppsService,
          accessibility: c.accessibility,
          overlay: c.overlay,
          watcher: c.watcher,
          preferences: c.preferences,
          biometrics: c.biometrics,
        );
  @override
  Future<ProtectionHealthReport> refresh({bool afterChange = false}) =>
      Completer<ProtectionHealthReport>().future;
  @override
  ProtectionHealthReport? latest() => null;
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
