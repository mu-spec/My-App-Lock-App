import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/widgets/app_icon.dart';

const _apps = <AppEntry>[
  AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
  AppEntry(packageName: 'pk.com.telenor.phoenix', label: 'easypaisa'),
  AppEntry(packageName: 'com.x8bit.bitwarden', label: 'Bitwarden'),
  AppEntry(
      packageName: 'com.google.android.apps.authenticator2',
      label: 'Authenticator'),
];

Future<void> _mount(WidgetTester tester, AppContainer container,
    {required Size size, double scale = 1, required VoidCallback done}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(AppScope(
    container: container,
    child: MaterialApp(
      theme: DsThemes.build(Brightness.dark),
      home: Builder(
          builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(body: OnboardingAppsStep(onDone: done)),
              )),
    ),
  ));
  await tester.pumpAndSettle();
}

Semantics _selectionSemantics(WidgetTester tester, String package) =>
    tester.widget<Semantics>(find
        .ancestor(
          of: find.byKey(Key('onboarding_app_$package')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.checked != null,
          ),
        )
        .first);

void main() {
  testWidgets('app cards show icons and selection remains explicit',
      (tester) async {
    final container = AppContainer.inMemory(apps: _apps);
    var done = false;
    await _mount(tester, container,
        size: const Size(360, 780), done: () => done = true);
    final protect = find.byKey(const Key('onboarding_protect_selected'));
    expect(tester.widget<DsButton>(protect).onPressed, isNull);
    expect(find.byType(AppIcon), findsNWidgets(4));
    expect(_selectionSemantics(tester, 'com.whatsapp').properties.checked,
        isFalse);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    await tester.tap(find.byKey(const Key('onboarding_app_com.whatsapp')));
    await tester.pumpAndSettle();
    expect(
        _selectionSemantics(tester, 'com.whatsapp').properties.checked, isTrue);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    expect(tester.getBottomLeft(protect).dy, lessThanOrEqualTo(780));
    await tester.tap(protect);
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(
        (await container.protectedApps.isProtected('com.whatsapp')).valueOrNull,
        isTrue);
    expect((await container.protectedApps.count()).valueOrNull, 1);
  });

  testWidgets('large text and short screens can scroll to both actions',
      (tester) async {
    final container = AppContainer.inMemory(apps: _apps);
    var done = false;
    await _mount(tester, container,
        size: const Size(320, 480), scale: 2, done: () => done = true);
    await tester.scrollUntilVisible(
      find.text(OnboardingAppsStep.skipLabel),
      180,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('onboarding_apps')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(OnboardingAppsStep.skipLabel));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect((await container.protectedApps.count()).valueOrNull, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('already-protected status fits large text without toggling',
      (tester) async {
    final container = AppContainer.inMemory(apps: _apps);
    await container.protectedApps.add(ProtectedApp(
      packageName: 'pk.com.telenor.phoenix',
      label: 'easypaisa',
      addedAt: DateTime(2026),
    ));
    await _mount(tester, container,
        size: const Size(320, 480), scale: 2, done: () {});
    final row = find.byKey(const Key('onboarding_app_pk.com.telenor.phoenix'));
    await tester.scrollUntilVisible(
      row,
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey<String>('onboarding_apps')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.descendant(of: row, matching: find.text('Protected')),
        findsOneWidget);
    expect(
        _selectionSemantics(tester, 'pk.com.telenor.phoenix')
            .properties
            .checked,
        isTrue);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect((await container.protectedApps.count()).valueOrNull, 1);
    expect(tester.takeException(), isNull);
  });
}
