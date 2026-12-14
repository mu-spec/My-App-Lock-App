import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/security/credentials/auth_result.dart';
import 'package:smart_app_lock/security/credentials/credential_change_authorization.dart';
import 'package:smart_app_lock/security/credentials/credential_manager.dart';
import 'package:smart_app_lock/security/pin_policy.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/premium_setup.dart';
import 'package:smart_app_lock/ui/screens/onboarding/group_one_artwork.dart';
import 'package:smart_app_lock/ui/screens/pin/pin_setup_screen.dart';
import 'package:smart_app_lock/utilities/result.dart';

class _PendingPinManager implements CredentialManager {
  final Completer<Result<void>> pending = Completer<Result<void>>();
  int calls = 0;

  @override
  Future<Result<void>> enrollPin(String pin,
      {PinPolicy policy = PinPolicy.defaults,
      CredentialChangeAuthorization? authorization}) {
    calls++;
    return pending.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> digits(WidgetTester tester, String value) async {
    for (final digit in value.split('')) {
      await tester.ensureVisible(find.byKey(Key('pin_key_$digit')));
      await tester.tap(find.byKey(Key('pin_key_$digit')));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('lock choices use the shared vector family without preselecting',
      (tester) async {
    final c = AppContainer.inMemory();
    await tester.pumpWidget(AppScope(
        container: c,
        child: MaterialApp(
          home: const OnboardingScreen(),
        )));
    await tester.tap(find.text(OnboardingScreen.getStartedLabel));
    await tester.pumpAndSettle();
    final glyphs = tester
        .widgetList<GroupOneIcon>(find.byType(GroupOneIcon))
        .map((icon) => icon.glyph)
        .toSet();
    expect(
        glyphs,
        containsAll(<GroupOneGlyph>[
          GroupOneGlyph.pin,
          GroupOneGlyph.pattern,
          GroupOneGlyph.biometric,
        ]));
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    final info = find.byKey(const Key('onboarding_biometrics_information'));
    expect(find.descendant(of: info, matching: find.byType(InkWell)),
        findsNothing);
    expect(
        find.descendant(
            of: info,
            matching: find
                .text('You can also set up biometrics next, if available.')),
        findsOneWidget);
    expect((tester.widget<Container>(info).decoration! as BoxDecoration).color,
        PremiumSetup.palette.surface);
    await tester.tap(find.text(OnboardingScreen.pinOptionTitle));
    await tester.pumpAndSettle();
    final pinGlyphs = tester
        .widgetList<GroupOneIcon>(find.byType(GroupOneIcon))
        .map((icon) => icon.glyph)
        .toSet();
    expect(
        pinGlyphs,
        containsAll(<GroupOneGlyph>[
          GroupOneGlyph.pinFour,
          GroupOneGlyph.pinSix,
        ]));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'PIN setup highlights the current stage without claiming completion',
      (tester) async {
    final c = AppContainer.inMemory();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: PinSetupScreen(
          credentialManager: c.auth, initialLength: 4, onboardingStyle: true),
    ));
    Text label(String name) =>
        tester.widget<Text>(find.byKey(Key('pin_stage_${name}_label')));
    expect(label('create').style!.color, PremiumSetup.palette.primary);
    expect(label('confirm').style!.color, isNot(PremiumSetup.palette.primary));
    await digits(tester, '1234');
    expect(label('confirm').style!.color, PremiumSetup.palette.primary);
    expect(label('create').style!.color, isNot(PremiumSetup.palette.primary));
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding PIN requires both complete matching entries',
      (tester) async {
    final c = AppContainer.inMemory();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: PinSetupScreen(credentialManager: c.auth, onboardingStyle: true),
    ));
    await tester.tap(find.text('6-digit PIN'));
    await tester.pumpAndSettle();
    expect(find.text('6-digit PIN'), findsOneWidget);
    expect(
        tester.getSize(find.byKey(const Key('pin_key_1'))), const Size(84, 72));
    await digits(tester, '24681');
    expect(find.text(PinSetupScreen.enterPinTitle), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await digits(tester, '0');
    expect(find.text(PinSetupScreen.confirmPinTitle), findsOneWidget);
    expect(find.text('Enter the same 6-digit PIN again'), findsOneWidget);
    await digits(tester, '999999');
    expect(find.text(PinSetupScreen.mismatchTitle), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await tester.tap(find.text(PinSetupScreen.reconfirmLabel));
    await tester.pumpAndSettle();
    await digits(tester, '246810');
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);
    expect((await c.auth.authenticatePin('246810')).valueOrNull,
        isA<AuthSuccess>());
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'onboarding backspace and start over preserve the original retry behavior',
      (tester) async {
    final c = AppContainer.inMemory();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: PinSetupScreen(
          credentialManager: c.auth, initialLength: 4, onboardingStyle: true),
    ));
    await digits(tester, '12');
    expect(tester.widget<DsPinDots>(find.byType(DsPinDots)).filled, 2);
    await tester.tap(find.byKey(const Key('pin_key_backspace')));
    await tester.pump();
    expect(tester.widget<DsPinDots>(find.byType(DsPinDots)).filled, 1);
    await tester.longPress(find.byKey(const Key('pin_key_backspace')));
    await tester.pump();
    expect(tester.widget<DsPinDots>(find.byType(DsPinDots)).filled, 0);
    await digits(tester, '1234');
    await digits(tester, '9999');
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await tester.tap(find.text(PinSetupScreen.startOverLabel));
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.enterPinTitle), findsOneWidget);
    await digits(tester, '5678');
    await digits(tester, '5678');
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);
    expect(
        (await c.auth.authenticatePin('5678')).valueOrNull, isA<AuthSuccess>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('saving disables keys and failure does not show success',
      (tester) async {
    final manager = _PendingPinManager();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      home: PinSetupScreen(
          credentialManager: manager, initialLength: 4, onboardingStyle: true),
    ));
    await digits(tester, '1234');
    for (final digit in '1234'.split('')) {
      await tester.tap(find.byKey(Key('pin_key_$digit')));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(manager.calls, 1);
    expect(tester.widget<DsPinPad>(find.byType(DsPinPad)).enabled, isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(PinSetupScreen.successTitle), findsNothing);
    manager.pending.complete(Result.failure(StateError('storage unavailable')));
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.saveFailedMessage), findsOneWidget);
    expect(find.text(PinSetupScreen.successTitle), findsNothing);
    expect(tester.widget<DsPinPad>(find.byType(DsPinPad)).enabled, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PIN length and keypad remain reachable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: PinSetupScreen(credentialManager: c.auth, onboardingStyle: true),
    ));
    expect(tester.takeException(), isNull, reason: 'length initial layout');
    await tester.ensureVisible(find.text('6-digit PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6-digit PIN'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'entry layout');
    await tester.ensureVisible(find.byKey(const Key('pin_key_0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pin_key_0')));
    await tester.pump();
    expect(tester.widget<DsPinDots>(find.byType(DsPinDots)).filled, 1);
    await tester.ensureVisible(find.text('Change PIN length'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change PIN length'));
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.chooseLengthTitle), findsOneWidget);
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    expect(tester.takeException(), isNull);
  });
  testWidgets('mismatch and success remain reachable at 2x on 320dp',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = AppContainer.inMemory();
    await tester.pumpWidget(MaterialApp(
      theme: onboardingTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: PinSetupScreen(
          credentialManager: c.auth, initialLength: 4, onboardingStyle: true),
    ));
    Future<void> enter(String value) async {
      for (final digit in value.split('')) {
        final key = find.byKey(Key('pin_key_$digit'));
        await tester.ensureVisible(key);
        await tester.pumpAndSettle();
        await tester.tap(key);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
    }

    await enter('1234');
    await enter('9999');
    expect((await c.auth.status()).valueOrNull!.hasAnyCredential, isFalse);
    await tester.ensureVisible(find.text(PinSetupScreen.reconfirmLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(PinSetupScreen.reconfirmLabel));
    await tester.pumpAndSettle();
    await enter('1234');
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text(PinSetupScreen.successTitle), findsOneWidget);
    expect(
        (await c.auth.authenticatePin('1234')).valueOrNull, isA<AuthSuccess>());
    expect(tester.takeException(), isNull);
  });
}
