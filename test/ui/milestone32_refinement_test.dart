import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/services/impl/static_accessibility_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_installed_apps_service.dart';
import 'package:smart_app_lock/services/impl/static_overlay_lock_service.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_premium_components.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/overlay_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/usage_access_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

class _UnreadableAccessibility extends StaticAccessibilityLockService {
  int reads = 0;
  @override
  Future<Result<bool>> isServiceEnabled() async {
    reads++;
    return Result.failure(StateError('unavailable'));
  }
}

class _UnreadableOverlay extends StaticOverlayLockService {
  int reads = 0;
  @override
  Future<Result<bool>> canDrawOverlays() async {
    reads++;
    return Result.failure(StateError('unavailable'));
  }
}

class _UnreadableUsage extends StaticInstalledAppsService {
  _UnreadableUsage() : super(const <AppEntry>[]);
  int reads = 0;
  @override
  Future<Result<bool>> hasUsageAccess() async {
    reads++;
    return Result.failure(StateError('unavailable'));
  }
}

void main() {
  test('manual recovery instructions retain each Android destination', () {
    for (final entry in <(String, String)>[
      (AccessibilitySetupScreen.onboardingLaunchFailedMessage, 'Accessibility'),
      (
        OverlaySetupScreen.onboardingLaunchFailedMessage,
        'Display over other apps'
      ),
      (UsageAccessScreen.onboardingLaunchFailedMessage, 'Usage access'),
    ]) {
      expect(entry.$1, contains('Settings'));
      expect(entry.$1, contains(entry.$2));
      expect(entry.$1, contains('Smart App Lock'));
      expect(entry.$1, contains('return'));
    }
    expect(AccessibilitySetupScreen.onboardingLaunchFailedMessage,
        contains('turn on'));
    expect(OverlaySetupScreen.onboardingLaunchFailedMessage, contains('allow'));
    expect(UsageAccessScreen.onboardingLaunchFailedMessage, contains('allow'));
  });

  testWidgets('required and recommended cards retain distinct roles and states',
      (tester) async {
    tester.view.physicalSize = const Size(420, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: Scaffold(
          body: OnboardingPermissionsStep(onContinue: () {}, probes: {
        for (final p in OnboardingPermissionsStep.permissions)
          p.id: () async => Result.success(false),
      })),
    ));
    await tester.pumpAndSettle();
    final required =
        tester.widget<DsCard>(find.byKey(const Key('onboarding_perm_overlay')));
    final recommended =
        tester.widget<DsCard>(find.byKey(const Key('onboarding_perm_usage')));
    expect(required.color, isNot(recommended.color));
    expect(find.text('REQUIRED FOR APP LOCKING'), findsOneWidget);
    expect(find.text('RECOMMENDED BACKUP'), findsOneWidget);
    expect(find.text(OnboardingPermissionsStep.progressLabel(0, 2)),
        findsOneWidget);
    expect(find.text('Enabled'), findsNothing);
    expect(find.byKey(const Key('onboarding_current_action')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unavailable permissions share unknown artwork and retry at 2x',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a11y = _UnreadableAccessibility();
    final overlay = _UnreadableOverlay();
    final usage = _UnreadableUsage();
    final cases = <(Widget, String, int Function())>[
      (
        AccessibilitySetupScreen(service: a11y, onboardingStyle: true),
        AccessibilitySetupScreen.unavailableTitle,
        () => a11y.reads
      ),
      (
        OverlaySetupScreen(service: overlay, onboardingStyle: true),
        OverlaySetupScreen.unavailableTitle,
        () => overlay.reads
      ),
      (
        UsageAccessScreen(service: usage, onboardingStyle: true),
        UsageAccessScreen.unavailableTitle,
        () => usage.reads
      ),
    ];
    for (final item in cases) {
      await tester.pumpWidget(MaterialApp(
        theme: onboardingTheme,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!),
        home: item.$1,
      ));
      await tester.pumpAndSettle();
      expect(find.text(item.$2), findsOneWidget);
      expect(
          tester
              .widget<ProtectionResultArtwork>(
                  find.byType(ProtectionResultArtwork))
              .state,
          ProtectionArtworkState.unknown);
      expect(find.text('Try again to check the permission.'), findsOneWidget);
      expect(find.text('Enabled'), findsNothing);
      final before = item.$3();
      await tester.scrollUntilVisible(find.text('Retry'), 100,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(item.$3(), greaterThan(before));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(a11y.requestServiceEnableCalls, 0);
    expect(overlay.requestCalls, 0);
    expect(usage.requestUsageAccessCalls, 0);
  });
}
