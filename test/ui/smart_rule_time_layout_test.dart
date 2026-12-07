import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_rule_editor_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in <double>[1, 2]) {
      testWidgets(
          'time fields adapt and update only the draft at ${scale}x in $brightness',
          (tester) async {
        final size = scale == 1 ? const Size(390, 844) : const Size(320, 640);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final container = AppContainer.inMemory();
        addTearDown(container.capabilityMonitor.dispose);
        final picked = <TimeOfDay>[
          const TimeOfDay(hour: 23, minute: 0),
          const TimeOfDay(hour: 5, minute: 0)
        ];
        await tester.pumpWidget(AppScope(
          container: container,
          child: MaterialApp(
            theme:
                brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!),
            home: SmartRuleEditorScreen(
                pickTime: (_, __) async => picked.removeAt(0)),
          ),
        ));
        await tester.pumpAndSettle();
        final start = find.byKey(const Key('smart_start'));
        final end = find.byKey(const Key('smart_end'));
        await tester.scrollUntilVisible(end, 200,
            scrollable: find
                .descendant(
                  of: find.byKey(const Key('smart_editor_list')),
                  matching: find.byType(Scrollable),
                )
                .first);
        await tester.pumpAndSettle();
        final startPosition = tester.getTopLeft(start);
        final endPosition = tester.getTopLeft(end);
        if (scale == 1) {
          expect(startPosition.dy, endPosition.dy);
          expect(startPosition.dx, lessThan(endPosition.dx));
        } else {
          expect(startPosition.dy, lessThan(endPosition.dy));
        }
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        await tester.tap(start);
        await tester.pumpAndSettle();
        await tester.ensureVisible(end);
        await tester.pumpAndSettle();
        await tester.tap(end);
        await tester.pumpAndSettle();
        expect(find.text('23:00'), findsOneWidget);
        expect(find.text('05:00 (next day)'), findsOneWidget);
        expect((await container.smartRules.getRules()).valueOrNull, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
