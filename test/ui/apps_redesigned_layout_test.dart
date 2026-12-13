import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';
import 'package:smart_app_lock/ui/widgets/app_icon.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
        'selection shows real app icon and does not change protection in $brightness',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = AppContainer.inMemory(apps: const [
        AppEntry(packageName: 'example.mail', label: 'Mail'),
      ]);
      await tester.pumpWidget(AppScope(
        container: container,
        child: MaterialApp(
          theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
          home: const Scaffold(body: AppsScreen()),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('apps_visible_count')), findsOneWidget);
      expect(find.byKey(const Key('apps_catalog_list')), findsOneWidget);
      expect(find.byType(AppIcon), findsOneWidget);
      expect((await container.protectedApps.count()).valueOrNull, 0);
      await tester.tap(find.byKey(const Key('apps_select_button')));
      await tester.pumpAndSettle();
      expect(find.byType(AppIcon), findsOneWidget);
      expect(find.byKey(const Key('app_check_example.mail')), findsOneWidget);
      await tester.tap(find.byKey(const Key('app_row_example.mail')));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect((await container.protectedApps.count()).valueOrNull, 0);
      await tester.tap(find.text(AppsScreen.cancelLabel));
      await tester.pumpAndSettle();
      expect((await container.protectedApps.count()).valueOrNull, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
