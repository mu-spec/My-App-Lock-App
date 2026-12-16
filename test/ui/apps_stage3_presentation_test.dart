// Stage 3 — approved premium Apps management presentation coverage.
// Presentation-only: no security behaviour, classification, review or
// bulk-operation assertions are changed or weakened here; the existing
// Apps behavioural tests remain the source of truth.
//
// SIMULATED: production widgets only. No Android services are observed.
//
// Arena workflow note: written (not executed) during the Stage 3
// implementation pass — execution happens on the maintainer's machine:
//   flutter test test\ui\apps_stage3_presentation_test.dart

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/data/models/app_security_level.dart';
import 'package:smart_app_lock/data/models/protected_app.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/design_system/security/app_level_colors.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';
import 'package:smart_app_lock/ui/screens/apps/security_level_sheet.dart';

void main() {
  const List<AppEntry> seed = <AppEntry>[
    AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
    AppEntry(packageName: 'com.instagram', label: 'Instagram'),
    AppEntry(packageName: 'com.gmail', label: 'Gmail'),
  ];

  Future<AppContainer> pumpApps(
    WidgetTester tester, {
    List<AppEntry> apps = seed,
    bool protectWhatsApp = false,
  }) async {
    final AppContainer container =
        AppContainer.inMemory(apps: apps, appIcons: <String, Uint8List>{});
    if (protectWhatsApp) {
      await container.protectedApps.add(
        ProtectedApp(
          packageName: 'com.whatsapp',
          label: 'WhatsApp',
          addedAt: DateTime(2026),
        ),
      );
    }
    await tester.pumpWidget(
      AppScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: AppsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('Stage 3 approved organization', () {
    testWidgets('header, description, search, filters and list in order',
        (WidgetTester tester) async {
      await pumpApps(tester);

      final double headerY = tester.getTopLeft(find.text(AppsScreen.title)).dy;
      final double descriptionY =
          tester.getTopLeft(find.text(AppsScreen.description)).dy;
      final double searchY =
          tester.getTopLeft(find.byKey(const Key('apps_search_field'))).dy;
      final double segmentsY =
          tester.getTopLeft(find.byType(DsSegmented<AppsFilter>)).dy;
      final double yourAppsY = tester.getTopLeft(find.text('Your apps')).dy;
      final double listY =
          tester.getTopLeft(find.byKey(const Key('apps_catalog_list'))).dy;

      expect(headerY, lessThan(descriptionY));
      expect(descriptionY, lessThan(searchY));
      expect(searchY, lessThan(segmentsY));
      expect(segmentsY, lessThan(yourAppsY));
      expect(yourAppsY, lessThan(listY));
      expect(tester.takeException(), isNull);
    });

    testWidgets('approved midnight-navy background (dark theme)',
        (WidgetTester tester) async {
      await pumpApps(tester);

      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient is LinearGradient &&
              ((w.decoration as BoxDecoration).gradient as LinearGradient)
                  .colors
                  .contains(const Color(0xFF030D27)),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'filter segments show genuine counts without losing their '
        'exact labels', (WidgetTester tester) async {
      await pumpApps(tester, protectWhatsApp: true);

      final Finder segmented = find.byType(DsSegmented<AppsFilter>);
      expect(segmented, findsOneWidget);
      // Exact label nodes stay intact (existing tests tap these).
      expect(
        find.descendant(of: segmented, matching: find.text('All')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('Protected')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('Unprotected')),
        findsOneWidget,
      );
      // Genuine counts beside them (1 of 3 protected).
      expect(
        find.descendant(of: segmented, matching: find.text('(3)')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('(1)')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: segmented, matching: find.text('(2)')),
        findsOneWidget,
      );
    });

    testWidgets('active filters are communicated outside selection mode',
        (WidgetTester tester) async {
      await pumpApps(tester);
      expect(find.byKey(const Key('apps_filter_summary')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('apps_search_field')),
        'WhatsApp',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('apps_filter_summary')), findsOneWidget);
      expect(find.text('Filters active · 1 of 3 shown'), findsOneWidget);
    });
  });

  group('Stage 3 rows and levels', () {
    testWidgets(
        'protected row keeps its state text and uses the '
        'centralized level ink', (WidgetTester tester) async {
      await pumpApps(tester, protectWhatsApp: true);

      final Finder levelText = find.byKey(
        const Key('app_level_com.whatsapp'),
      );
      expect(levelText, findsOneWidget);
      expect(
        tester.widget<Text>(levelText).data,
        AppsScreen.levelSuffix(AppSecurityLevel.standard),
      );
      expect(
        tester.widget<Text>(levelText).style?.color,
        AppLevelColors.ink(AppSecurityLevel.standard, Brightness.dark),
      );
      expect(find.text(AppsScreen.protectedLabel), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(3));
      final Switch toggle = tester
          .widget<Switch>(find.byKey(const Key('app_toggle_com.whatsapp')));
      expect(toggle.value, isTrue);
      expect(toggle.trackColor, isNotNull);
    });

    testWidgets('unprotected rows read Unlocked with an off switch',
        (WidgetTester tester) async {
      await pumpApps(tester, protectWhatsApp: true);

      expect(find.text(AppsScreen.unlockedLabel), findsNWidgets(2));
      expect(
        tester
            .widget<Switch>(find.byKey(const Key('app_toggle_com.gmail')))
            .value,
        isFalse,
      );
    });
  });

  group('Stage 3 New Apps to Review', () {
    testWidgets(
        'compact section shows genuine counts and opens the '
        'existing review filter', (WidgetTester tester) async {
      await pumpApps(tester);

      expect(find.byKey(const Key('apps_review_section')), findsOneWidget);
      expect(find.text('New Apps to Review'), findsOneWidget);
      expect(find.text('3 apps waiting for review'), findsOneWidget);

      await tester.tap(find.byKey(const Key('apps_review_section_action')));
      await tester.pumpAndSettle();

      // Same behavior as the header badge: the list switches to the
      // genuine review filter and the bulk review action appears.
      expect(find.byKey(const Key('apps_review_section')), findsNothing);
      expect(find.text('Mark shown reviewed'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
    });
  });

  group('Stage 3 security-level sheet', () {
    testWidgets('premium options, explanations and artwork are present',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: SecurityLevelSheet(
              appLabel: 'WhatsApp',
              current: AppSecurityLevel.standard,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(SecurityLevelSheet.title('WhatsApp')), findsOneWidget);
      expect(find.byKey(const Key('security_level_notice')), findsOneWidget);
      expect(find.text('Standard (current)'), findsOneWidget);
      for (final AppSecurityLevel level in AppSecurityLevel.values) {
        expect(find.byKey(SecurityLevelSheet.optionKey(level)), findsOneWidget);
      }
      // Corrected Stage-2 shield artwork in the sheet header.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/premium_3d/art_advanced.png',
        ),
        findsOneWidget,
      );
      // Option titles use the centralized level ink.
      final Finder standardTitle = find.descendant(
        of: find.byKey(SecurityLevelSheet.optionKey(AppSecurityLevel.standard)),
        matching: find.text('Standard (current)'),
      );
      expect(
        tester.widget<Text>(standardTitle).style?.color,
        AppLevelColors.ink(AppSecurityLevel.standard, Brightness.dark),
      );
    });
  });

  group('Stage 3 states', () {
    testWidgets('empty inventory reuses the corrected open-box artwork',
        (WidgetTester tester) async {
      final AppContainer container =
          AppContainer.inMemory(apps: const <AppEntry>[]);
      await tester.pumpWidget(
        AppScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: AppsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppsScreen.emptyTitle), findsOneWidget);
      expect(find.text(AppsScreen.emptyMessage), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/premium_3d/art_empty_apps.png',
        ),
        findsOneWidget,
      );
    });
  });
}
