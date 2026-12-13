import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/ui/screens/smart/smart_rule_editor_screen.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in <double>[1, 2]) {
      testWidgets(
          'app picker retains selection and accessibility at 320dp, $scale x, $brightness',
          (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final container = AppContainer.inMemory(apps: const <AppEntry>[
          AppEntry(
              packageName: 'example.bank',
              label: 'Bank with a long accessible name'),
          AppEntry(packageName: 'example.chat', label: 'Messages'),
        ]);
        addTearDown(container.capabilityMonitor.dispose);
        for (final (pkg, label) in <(String, String)>[
          ('example.bank', 'Bank with a long accessible name'),
          ('example.chat', 'Messages'),
        ]) {
          expect(
              (await container.protectedApps.add(ProtectedApp(
                packageName: pkg,
                label: label,
                addedAt: DateTime(2026),
              )))
                  .isSuccess,
              isTrue);
        }
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(AppScope(
            container: container,
            child: MaterialApp(
              theme: brightness == Brightness.dark
                  ? AppTheme.dark
                  : AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const SmartRuleEditorScreen(),
            )));
        await tester.pumpAndSettle();
        final bank = find.byKey(const Key('smart_app_example.bank'));
        final chat = find.byKey(const Key('smart_app_example.chat'));
        await tester.ensureVisible(bank);
        await tester.pumpAndSettle();
        expect(tester.getSize(bank).shortestSide, greaterThanOrEqualTo(48));
        final nodeBefore = tester.getSemantics(bank).getSemanticsData();
        expect(nodeBefore.label, contains('Bank with a long accessible name'));
        expect(nodeBefore.flagsCollection.isChecked, CheckedState.isFalse);
        await tester.tap(bank);
        await tester.pumpAndSettle();
        expect(
            tester
                .getSemantics(bank)
                .getSemanticsData()
                .flagsCollection
                .isChecked,
            CheckedState.isTrue);
        await tester.ensureVisible(chat);
        await tester.pumpAndSettle();
        await tester.tap(chat);
        await tester.pumpAndSettle();
        expect(
            tester
                .getSemantics(chat)
                .getSemanticsData()
                .flagsCollection
                .isChecked,
            CheckedState.isTrue);
        expect((await container.smartRules.getRules()).valueOrNull, isEmpty);
        expect((await container.protectedApps.getProtectedApps()).valueOrNull,
            hasLength(2));
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }
}
