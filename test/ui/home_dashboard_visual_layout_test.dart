import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/health/health_presentation.dart';
import 'package:smart_app_lock/ui/screens/home/home_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('home remains usable at 320dp and 2x text in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final navigation = <int>[];
      await tester.pumpWidget(MaterialApp(
        theme: DsThemes.build(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(body: HomeScreen(onNavigate: navigation.add)),
      ));
      await tester.pumpAndSettle();
      expect(find.text(HealthPresentation.unavailableTitle), findsOneWidget);
      expect(find.text(HealthPresentation.secureTitle), findsNothing);
      expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
      expect(find.byKey(const Key('home_check_again')), findsNothing);
      expect(find.text('Coming in the next phases'), findsNothing);
      for (final entry in <(String, int)>[
        ('quick_access_apps', 1),
        ('quick_access_smart', 2),
        ('quick_access_security', 3),
        ('quick_access_settings', 4),
      ]) {
        final target = find.byKey(Key(entry.$1));
        await tester.scrollUntilVisible(target, 160,
            scrollable: find.descendant(
                of: find.byKey(const Key('home_dashboard_scroll')),
                matching: find.byType(Scrollable)));
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(navigation.last, entry.$2);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
