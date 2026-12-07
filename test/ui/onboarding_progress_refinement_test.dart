import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/security/credentials/biometric_options.dart';
import 'package:smart_app_lock/services/biometric_service.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

class _UnavailableBiometrics implements BiometricService {
  @override
  Future<Result<bool>> isSupported() async => Result.success(false);
  @override
  Future<Result<Set<BiometricKind>>> availableKinds() async =>
      Result.success({});
  @override
  Future<Result<bool>> authenticate(
          {required String reason, BiometricOptions? options}) async =>
      Result.success(false);
}

Future<void> _mount(
    WidgetTester tester, AppContainer container, double scale) async {
  tester.view.physicalSize = const Size(320, 480);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: container,
    child: MaterialApp(
      theme: DsThemes.build(Brightness.light),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const OnboardingScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('unlock stage explains the choice without creating credentials',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final container = AppContainer.inMemory();
    await _mount(tester, container, 2);
    await _tap(tester, OnboardingScreen.getStartedLabel);
    expect(find.text('SETUP  1 OF 5  ·  UNLOCK'), findsOneWidget);
    expect(find.bySemanticsLabel('Setup step 1 of 5: Unlock'), findsOneWidget);
    expect(find.text('You can also set up biometrics next, if available.'),
        findsOneWidget);
    expect(
        (await container.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets(
      'stage labels follow the journey without implying skipped setup succeeded',
      (tester) async {
    final container = AppContainer.inMemory(
      biometrics: _UnavailableBiometrics(),
      apps: const [AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp')],
    );
    await container.auth.enrollPin('4829');
    await _mount(tester, container, 2);
    await _tap(tester, OnboardingScreen.getStartedLabel);
    expect(find.text('SETUP  2 OF 5  ·  BIOMETRICS'), findsOneWidget);
    expect(find.text('OPTIONAL'), findsOneWidget);
    await _tap(tester, OnboardingScreen.continueLabel);
    expect(find.text('SETUP  3 OF 5  ·  PERMISSIONS'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.text(OnboardingPermissionsStep.skipLabel), 180,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey<String>('onboarding_permissions')),
            matching: find.byType(Scrollable)));
    await _tap(tester, OnboardingPermissionsStep.skipLabel);
    expect(find.text('SETUP  4 OF 5  ·  CHOOSE APPS'), findsOneWidget);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    await tester.scrollUntilVisible(
        find.text(OnboardingAppsStep.skipLabel), 180,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey<String>('onboarding_apps')),
            matching: find.byType(Scrollable)));
    await _tap(tester, OnboardingAppsStep.skipLabel);
    expect(find.text('SETUP  5 OF 5  ·  PROTECTION CHECK'), findsOneWidget);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    expect(tester.takeException(), isNull);
  });
}
