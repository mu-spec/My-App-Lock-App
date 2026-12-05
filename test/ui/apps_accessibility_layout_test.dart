import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';

void main() {
  const old =
      AppEntry(packageName: 'com.old', label: 'A long protected application');
  const added =
      AppEntry(packageName: 'com.new', label: 'A newly installed application');

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final scenario in <(Size, double)>[
    (const Size(280, 560), 2),
    (const Size(320, 480), 2),
    (const Size(320, 640), 2),
    (const Size(360, 780), 2),
    (const Size(320, 480), 1.5),
  ]) {
    final Size size = scenario.$1;
    final double scale = scenario.$2;
    testWidgets(
        '${size.width.toInt()}x${size.height.toInt()}dp controls, rows, review and bulk at ${scale}x',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final wasFatal = WidgetController.hitTestWarningShouldBeFatal;
      WidgetController.hitTestWarningShouldBeFatal = true;
      addTearDown(
          () => WidgetController.hitTestWarningShouldBeFatal = wasFatal);
      final apps = <AppEntry>[old];
      final container = AppContainer.inMemory(apps: apps);
      await container.protectedApps.add(ProtectedApp(
        packageName: old.packageName,
        label: old.label,
        addedAt: DateTime(2026),
        securityLevel: AppSecurityLevel.critical,
      ));
      await tester.pumpWidget(AppScope(
        container: container,
        child: MaterialApp(
            home: Builder(
                builder: (context) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(scale)),
                      child: const Scaffold(body: AppsScreen()),
                    ))),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('apps_controls_scroll')), findsOneWidget);
      expect(find.byKey(const Key('app_tile_com.old')), findsOneWidget);
      expect(tester.widget<Text>(find.text(old.label)).maxLines, isNull);
      apps.add(added);
      await tapVisible(tester, find.byKey(const Key('apps_refresh')));
      await tapVisible(tester, find.byKey(const Key('apps_new_badge')));
      expect(find.byKey(const Key('app_tile_com.new')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('apps_mark_reviewed')));
      expect(find.text('No new apps to review'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Empty state, status filters, and all of a long level-filter label
      // remain operable at the enlarged system text size.
      await tapVisible(tester, find.byKey(const Key('apps_status_protected')));
      await tapVisible(tester, find.byKey(const Key('apps_status_all')));
      await tapVisible(tester, find.byKey(const Key('apps_extra_filter')));
      await tapVisible(tester, find.text('Saved level: Critical').last);
      expect(find.byKey(const Key('app_tile_com.old')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapVisible(tester, find.byKey(const Key('apps_extra_filter')));
      await tapVisible(tester, find.text('All apps').last);
      await tapVisible(tester, find.byKey(const Key('apps_select_button')));
      await tapVisible(tester, find.byKey(const Key('apps_select_all')));
      // Avoid the review snackbar obscuring the confirmation buttons.
      ScaffoldMessenger.of(tester.element(find.byType(AppsScreen)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const Key('apps_bulk_protect')));
      expect((await container.protectedApps.count()).valueOrNull, 2);
      expect(tester.takeException(), isNull);
    });
  }
}
