import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/router.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/services/impl/static_accessibility_lock_service.dart';
import 'package:smart_app_lock/services/impl/static_installed_apps_service.dart';
import 'package:smart_app_lock/services/impl/static_overlay_lock_service.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/overlay_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/usage_access_screen.dart';

Future<void> _open(WidgetTester tester, AppContainer container, String route,
    {bool onboarding = true, double scale = 2}) async {
  tester.view.physicalSize = const Size(320, 480);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: container,
    child: MaterialApp(
      theme: DsThemes.build(Brightness.light),
      onGenerateRoute: AppRouter.onGenerateRoute,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                    onPressed: () => Navigator.of(context).pushNamed<Object?>(
                        route,
                        arguments: onboarding
                            ? RouteNames.returnToSetupArgument
                            : null),
                    child: const Text('Open detail'),
                  ))),
    ),
  ));
  await tester.tap(find.text('Open detail'));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 180,
      scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
}

void main() {
  test('concise disclosure retains every essential privacy and fallback fact',
      () {
    final body = AccessibilitySetupScreen.disclosureBody;
    final privacy = AccessibilitySetupScreen.disclosureNever;
    for (final phrase in <String>[
      'Accessibility service',
      'lock apps',
      'app window opens',
      'package name',
      'window type',
      'even when Smart App Lock is closed',
      'protected apps on this phone',
      'lock screen',
      'Usage access is slower',
    ]) {
      expect(body, contains(phrase));
    }
    for (final phrase in <String>[
      'does not read the text',
      'other screen content',
      'list of apps you open',
      'does not tap, type or act',
      'never leaves your phone',
      'not shared',
      'failed unlock',
      'app name',
      'encrypted security records',
      'on this phone',
    ]) {
      expect(privacy, contains(phrase));
    }
    expect(AccessibilitySetupScreen.openSettingsLabel, 'Agree');
    expect(AccessibilitySetupScreen.declineLabel, 'Not now');
    expect(UsageAccessScreen.notGrantedMessage,
        contains('slower than Accessibility'));
    expect(UsageAccessScreen.notGrantedMessage,
        contains('may not hide the first frame'));
    expect(OverlaySetupScreen.disclosureBody,
        contains('opaque shield immediately covers'));
    expect(OverlaySetupScreen.disclosureNever, contains('no credential input'));
  });

  testWidgets(
      'accessibility disclosure remains complete and decline opens nothing at 2x text',
      (tester) async {
    final c = AppContainer.inMemory();
    final service = c.accessibility as StaticAccessibilityLockService;
    await _open(tester, c, RouteNames.accessibilitySetup);
    final screen = tester.widget<AccessibilitySetupScreen>(
        find.byType(AccessibilitySetupScreen));
    expect(screen.returnToSetup, isTrue);
    expect(screen.onboardingStyle, isTrue);
    expect(
        Theme.of(tester.element(find.byType(AccessibilitySetupScreen)))
            .brightness,
        Brightness.light);
    expect(
        Theme.of(tester.element(find.byType(AccessibilitySetupScreen)))
            .colorScheme
            .primary,
        const Color(0xFF475569));
    expect(find.text('SETUP  3 OF 5  ·  PERMISSIONS'), findsOneWidget);
    expect(find.text('Accessibility Access'), findsOneWidget);
    expect(find.text(AccessibilitySetupScreen.notEnabledTitle), findsOneWidget);
    await _scrollTo(tester, find.text('Why we need this'));
    expect(find.text('Why we need this'), findsOneWidget);
    await _scrollTo(tester, find.text('Your privacy'));
    expect(find.text('Your privacy'), findsOneWidget);
    expect(service.requestServiceEnableCalls, 0);
    await _scrollTo(
        tester, find.text(AccessibilitySetupScreen.onboardingDisclosureBody));
    expect(find.text(AccessibilitySetupScreen.onboardingDisclosureBody),
        findsOneWidget);
    await _scrollTo(tester,
        find.text(AccessibilitySetupScreen.onboardingDisclosurePrivacy));
    expect(find.text(AccessibilitySetupScreen.onboardingDisclosurePrivacy),
        findsOneWidget);
    await _scrollTo(
        tester, find.text(AccessibilitySetupScreen.consentQuestion));
    expect(find.text(AccessibilitySetupScreen.consentQuestion), findsOneWidget);
    await _scrollTo(
        tester, find.text(AccessibilitySetupScreen.openSettingsLabel));
    expect(
        find.text(AccessibilitySetupScreen.openSettingsLabel), findsOneWidget);
    await _scrollTo(tester, find.byKey(const Key('accessibility_decline')));
    await tester.tap(find.byKey(const Key('accessibility_decline')));
    await tester.pumpAndSettle();
    expect(service.requestServiceEnableCalls, 0);
    expect(service.enabled, isFalse);
    expect(find.text('Open detail'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'overlay explanation and explicit settings action remain available at 2x text',
      (tester) async {
    final c = AppContainer.inMemory();
    final service = c.overlay as StaticOverlayLockService;
    await _open(tester, c, RouteNames.overlaySetup);
    expect(find.text('Draw Over Apps'), findsOneWidget);
    expect(find.text(OverlaySetupScreen.notGrantedTitle), findsOneWidget);
    await _scrollTo(
        tester, find.text(OverlaySetupScreen.onboardingDisclosureBody));
    expect(
        find.text(OverlaySetupScreen.onboardingDisclosureBody), findsOneWidget);
    await _scrollTo(
        tester, find.text(OverlaySetupScreen.onboardingDisclosureNever));
    expect(find.text(OverlaySetupScreen.onboardingDisclosureNever),
        findsOneWidget);
    expect(service.requestCalls, 0);
    await _scrollTo(tester, find.byKey(const Key('overlay_open_settings')));
    await tester.tap(find.byKey(const Key('overlay_open_settings')));
    await tester.pumpAndSettle();
    expect(service.requestCalls, 1);
    expect(service.overlayGranted, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'usage fallback warning stays intact and no permission is requested automatically',
      (tester) async {
    final c = AppContainer.inMemory(usageAccessGranted: false);
    final service = c.installedAppsService as StaticInstalledAppsService;
    await _open(tester, c, RouteNames.usageAccess);
    expect(find.text('Usage Access'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text(UsageAccessScreen.notGrantedTitle), findsOneWidget);
    await _scrollTo(
        tester, find.text(UsageAccessScreen.onboardingNotGrantedMessage));
    expect(find.text(UsageAccessScreen.onboardingNotGrantedMessage),
        findsOneWidget);
    expect(service.requestUsageAccessCalls, 0);
    await _scrollTo(
        tester, find.byKey(const Key('usage_access_open_settings')));
    await tester.tap(find.byKey(const Key('usage_access_open_settings')));
    await tester.pumpAndSettle();
    expect(service.requestUsageAccessCalls, 1);
    expect(service.usageAccessGranted, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'normal permission route retains the user theme and default presentation',
      (tester) async {
    final c = AppContainer.inMemory();
    await _open(tester, c, RouteNames.overlaySetup,
        onboarding: false, scale: 1);
    final screen =
        tester.widget<OverlaySetupScreen>(find.byType(OverlaySetupScreen));
    expect(screen.returnToSetup, isFalse);
    expect(screen.onboardingStyle, isFalse);
    expect(Theme.of(tester.element(find.byType(OverlaySetupScreen))).brightness,
        Brightness.light);
    expect(find.text('SETUP  3 OF 5  ·  PERMISSIONS'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final item in <(String, String)>[
    (RouteNames.accessibilitySetup, AccessibilitySetupScreen.enabledTitle),
    (RouteNames.overlaySetup, OverlaySetupScreen.grantedTitle),
    (RouteNames.usageAccess, UsageAccessScreen.grantedTitle),
  ]) {
    testWidgets(
        'enabled state remains readable and does not open settings: ${item.$1}',
        (tester) async {
      final c = AppContainer.inMemory(
          accessibilityEnabled: true,
          overlayGranted: true,
          usageAccessGranted: true);
      await _open(tester, c, item.$1);
      await _scrollTo(tester, find.text(item.$2));
      expect(find.text(item.$2), findsOneWidget);
      await _scrollTo(tester, find.text('Manage Settings'));
      expect(find.text('Manage Settings'), findsOneWidget);
      expect(
          (c.accessibility as StaticAccessibilityLockService)
              .requestServiceEnableCalls,
          0);
      expect((c.overlay as StaticOverlayLockService).requestCalls, 0);
      expect(
          (c.installedAppsService as StaticInstalledAppsService)
              .requestUsageAccessCalls,
          0);
      expect(tester.takeException(), isNull);
    });
  }
}
