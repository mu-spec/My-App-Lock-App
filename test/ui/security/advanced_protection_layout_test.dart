import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/security/intruder/intruder_defense_settings.dart';
import 'package:smart_app_lock/ui/screens/security/security_screen.dart';
import 'package:smart_app_lock/ui/screens/security/advanced_protection_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in <double>[1, 2]) {
      testWidgets('advanced controls at 320dp, $scale x, $brightness',
          (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final container = AppContainer.inMemory();
        addTearDown(container.capabilityMonitor.dispose);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(AppScope(
          container: container,
          child: MaterialApp(
            theme:
                brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const Scaffold(body: SecurityScreen()),
          ),
        ));
        await tester.pumpAndSettle();
        final shortcut = find.byKey(const Key('security_shortcut_advanced'));
        await tester.ensureVisible(shortcut);
        await tester.pumpAndSettle();
        await tester.tap(shortcut);
        await tester.pumpAndSettle();
        expect(find.text('Advanced protection'), findsOneWidget);
        for (final row in <(String, String)>[
          ('intruder_photo_switch', SecurityScreen.intruderPhotoTitle),
          ('intruder_alarm_switch', SecurityScreen.intruderAlarmTitle),
        ]) {
          final card = find.byKey(Key(row.$1));
          await tester.scrollUntilVisible(card, 160,
              scrollable: find.byType(Scrollable).last);
          await tester.pumpAndSettle();
          final toggle =
              find.descendant(of: card, matching: find.byType(Switch));
          expect(toggle, findsOneWidget);
          final data = tester.getSemantics(toggle).getSemanticsData();
          expect(data.label, contains(row.$2));
          expect(data.flagsCollection.isToggled, isNot(Tristate.none));
          expect(tester.getSize(toggle).shortestSide, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
        }
        for (final key in <String>[
          'intruder_settings_row',
          'security_timeline_row',
          'notification_privacy_row'
        ]) {
          final card = find.byKey(Key(key));
          await tester.scrollUntilVisible(card, 160,
              scrollable: find.byType(Scrollable).last);
          await tester.pumpAndSettle();
          expect(card, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('security_shortcut_advanced')),
            findsOneWidget);
        expect(find.byType(AdvancedProtectionScreen), findsNothing);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }

  testWidgets('advanced state refreshes after app resumes', (tester) async {
    final container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await tester.pumpWidget(AppScope(
        container: container,
        child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: SecurityScreen()))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('security_shortcut_advanced')));
    await tester.pumpAndSettle();
    final photo = find.descendant(
        of: find.byKey(const Key('intruder_photo_switch')),
        matching: find.byType(Switch));
    expect(tester.widget<Switch>(photo).value, isFalse);
    expect(
        await container.intruderDefenseSettings
            .write(const IntruderDefenseSettings(evidenceEnabled: true)),
        isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(photo).value, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('disposed owner makes advanced actions safe', (tester) async {
    final container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    final showOwner = ValueNotifier<bool>(true);
    addTearDown(showOwner.dispose);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        home: ValueListenableBuilder<bool>(
          valueListenable: showOwner,
          builder: (_, show, __) => Scaffold(
            body: show ? const SecurityScreen() : const SizedBox(),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('security_shortcut_advanced')));
    await tester.pumpAndSettle();
    showOwner.value = false;
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    final photo = find.descendant(
      of: find.byKey(const Key('intruder_photo_switch')),
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(photo).onChanged, isNull);
    expect(tester.takeException(), isNull);
    expect(
        (await container.intruderDefenseSettings.read())
            .settings
            .evidenceEnabled,
        isFalse);
  });
}
