import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in <double>[1, 2]) {
      testWidgets(
          'focused selection preserves filtering and saved state at ${scale}x in $brightness',
          (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final c = AppContainer.inMemory(apps: const [
          AppEntry(packageName: 'example.alpha', label: 'Alpha'),
          AppEntry(packageName: 'example.beta', label: 'Beta'),
        ]);
        addTearDown(c.capabilityMonitor.dispose);
        await tester.pumpWidget(AppScope(
          container: c,
          child: MaterialApp(
            theme:
                brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: const Scaffold(body: AppsScreen()),
          ),
        ));
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.byKey(const Key('apps_select_button')));
        expect(find.text('0 selected'), findsOneWidget);
        expect(find.byKey(const Key('apps_search_field')), findsNothing);
        await tap(find.byKey(const Key('app_check_example.alpha')));
        expect(find.text('1 selected'), findsOneWidget);
        await tap(find.byKey(const Key('apps_selection_filters')));
        expect(find.byKey(const Key('apps_search_field')), findsOneWidget);
        await tester.enterText(
            find.byKey(const Key('apps_search_field')), 'Beta');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('app_check_example.beta')), findsOneWidget);
        expect(find.text('1 selected'), findsOneWidget);
        expect((await c.protectedApps.count()).valueOrNull, 0);
        await tap(find.byKey(const Key('apps_selection_filters')));
        expect(find.byKey(const Key('apps_search_field')), findsNothing);
        expect(find.text('1 selected'), findsOneWidget);
        expect(find.text('Filters active · 1 of 2 shown'), findsOneWidget);
        expect(find.text('Select shown'), findsOneWidget);
        await tap(find.byKey(const Key('apps_select_button')));
        expect((await c.protectedApps.count()).valueOrNull, 0);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
