import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_rule_editor_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final (width, scale) in <(double, double)>[(390, 1), (320, 2)]) {
      testWidgets('days remain selectable at $width dp, ${scale}x, $brightness',
          (tester) async {
        tester.view.physicalSize = Size(width, 640);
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
            home: const SmartRuleEditorScreen(),
          ),
        ));
        await tester.pumpAndSettle();
        final monday = find.byKey(const Key('smart_day_1'));
        final sunday = find.byKey(const Key('smart_day_7'));
        await tester.scrollUntilVisible(monday, 120,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        if (scale == 1) {
          expect(tester.getTopLeft(monday).dy, tester.getTopLeft(sunday).dy,
              reason:
                  'all seven days fit on one line without shrinking targets');
          for (var day = 1; day <= 7; day++) {
            final size = tester.getSize(find.byKey(Key('smart_day_$day')));
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
          }
        }
        expect(tester.getSemantics(monday).getSemanticsData().label, 'Monday');
        expect(
            tester
                .getSemantics(monday)
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isFalse);
        await tester.tap(monday);
        await tester.pumpAndSettle();
        expect(tester.widget<FilterChip>(monday).selected, isTrue);
        expect(
            tester
                .getSemantics(monday)
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue);
        await tester.ensureVisible(sunday);
        await tester.pumpAndSettle();
        await tester.tap(sunday);
        await tester.pumpAndSettle();
        expect(tester.widget<FilterChip>(sunday).selected, isTrue);
        expect((await container.smartRules.getRules()).valueOrNull, isEmpty,
            reason: 'editing days does not save a rule');
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }
}
