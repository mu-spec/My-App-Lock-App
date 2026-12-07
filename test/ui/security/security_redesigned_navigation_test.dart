import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/ui/screens/security/security_screen.dart';
import 'package:smart_app_lock/services/impl/static_watcher_service.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in <double>[1, 2]) {
      for (final target in <(String, String)>[
        ('unlock', 'Authentication'),
        ('permissions', 'App lock permissions'),
        ('relock', 'Re-lock'),
        ('advanced', 'Advanced protection'),
      ]) {
        testWidgets(
            '${target.$1} shortcut shows real controls at ${scale}x in $brightness',
            (tester) async {
          tester.view.physicalSize = const Size(320, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final container = AppContainer.inMemory();
          addTearDown(container.capabilityMonitor.dispose);
          await tester.pumpWidget(AppScope(
            container: container,
            child: MaterialApp(
              theme: brightness == Brightness.dark
                  ? AppTheme.dark
                  : AppTheme.light,
              home: MediaQuery(
                data: MediaQueryData(
                    size: const Size(320, 720),
                    padding: const EdgeInsets.only(top: 24),
                    textScaler: TextScaler.linear(scale)),
                child: const Scaffold(body: SecurityScreen()),
              ),
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(find.text(SecurityScreen.description)).dy,
              greaterThanOrEqualTo(24));
          expect(find.text(SecurityScreen.description), findsOneWidget);
          final before = await container.protectedApps.count();
          final shortcut = find.byKey(Key('security_shortcut_${target.$1}'));
          await tester.ensureVisible(shortcut);
          await tester.pumpAndSettle();
          await tester.tap(shortcut);
          await tester.pumpAndSettle();
          final heading = find.text(target.$2);
          expect(heading, findsOneWidget);
          expect(tester.getTopLeft(heading).dy, inInclusiveRange(0, 720));
          if (target.$1 == 'unlock') {
            expect(find.text(SecurityScreen.setPinTitle), findsOneWidget);
          }
          expect(
              (container.watcher as StaticWatcherService).authorizePackageCalls,
              0);
          expect((await container.protectedApps.count()).valueOrNull,
              before.valueOrNull);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
