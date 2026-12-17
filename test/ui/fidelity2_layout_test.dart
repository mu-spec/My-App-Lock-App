// Second physical-device fidelity pass — widget-layout assertions for the
// unresolved defects recorded on device:
//   * selected-filter foreground contrast (white on electric blue),
//   * full filter visibility at ordinary 360/390dp widths,
//   * compact Security Center overview structure,
//   * navigation from the overview to the detailed controls.
//
// Prepared (not executed) during this pass; run on the maintainer's
// machine with:
//   flutter test test\ui\fidelity2_layout_test.dart
//
// Presentation only — no security behaviour, classification, health
// engine, persistence or score assertion is changed or weakened here.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/data/models/app_entry.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/services/impl/static_watcher_service.dart';
import 'package:smart_app_lock/ui/screens/apps/apps_screen.dart';
import 'package:smart_app_lock/ui/screens/security/security_screen.dart';

void main() {
  group('Apps filters (device defects)', () {
    const List<AppEntry> seed = <AppEntry>[
      AppEntry(packageName: 'com.whatsapp', label: 'WhatsApp'),
      AppEntry(packageName: 'com.instagram', label: 'Instagram'),
      AppEntry(packageName: 'com.gmail', label: 'Gmail'),
    ];

    Future<void> pumpApps(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: AppContainer.inMemory(apps: seed),
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: AppsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
        '360dp: All, Protected and Unprotected (with counts) are fully '
        'visible without horizontal scrolling', (WidgetTester tester) async {
      await pumpApps(tester, const Size(360, 900));
      for (final String label in <String>['All', 'Protected', 'Unprotected']) {
        final Finder f = find.text(label);
        expect(f, findsOneWidget, reason: label);
        final Rect rect = tester.getRect(f);
        expect(rect.left, greaterThanOrEqualTo(0), reason: label);
        expect(rect.right, lessThanOrEqualTo(360), reason: label);
      }
      // Count nodes render beside their labels.
      expect(find.text('(3)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('390dp: all three filters fully visible',
        (WidgetTester tester) async {
      await pumpApps(tester, const Size(390, 900));
      for (final String label in <String>['All', 'Protected', 'Unprotected']) {
        final Finder f = find.text(label);
        expect(f, findsOneWidget, reason: label);
        final Rect rect = tester.getRect(f);
        expect(rect.left, greaterThanOrEqualTo(0), reason: label);
        expect(rect.right, lessThanOrEqualTo(390), reason: label);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'selected filter foreground is white on the solid electric-blue '
        'fill (never blue-on-blue)', (WidgetTester tester) async {
      // Wide surface keeps the segmented control in play.
      await pumpApps(tester, const Size(800, 900));
      final Finder seg = find.byType(DsSegmented<AppsFilter>);
      expect(seg, findsOneWidget);

      // Resolve the style the way SegmentButton does: widget style wins.
      final DsSegmented<AppsFilter> widget = tester.widget(seg);
      final ButtonStyle style = widget.style!;
      final Color? selectedFg =
          style.foregroundColor?.resolve(<WidgetState>{WidgetState.selected});
      final Color? selectedBg =
          style.backgroundColor?.resolve(<WidgetState>{WidgetState.selected});
      expect(selectedFg, isNotNull);
      expect(selectedFg, Colors.white,
          reason: 'selected segment label must be readable white');
      expect(selectedBg, isNotNull);
      // Solid electric blue (allow exact #0B48E8 or the palette primary).
      expect(
        selectedBg!.toARGB32(),
        0xFF0B48E8,
        reason: 'selected segment fill must be the solid approved blue',
      );
      // Unselected label uses readable icy ink, not deep blue.
      final Color? idleFg = style.foregroundColor?.resolve(<WidgetState>{});
      expect(idleFg, isNot(equals(const Color(0xFF0B48E8))));
    });
  });

  group('Security Center compact overview + destinations', () {
    Future<AppContainer> pumpSecurity(WidgetTester tester) async {
      final AppContainer container = AppContainer.inMemory();
      addTearDown(container.capabilityMonitor.dispose);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: SecurityScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets(
        'overview shows hero + grouped rows + recommendation only — no '
        'stacked score/apps/critical controls', (WidgetTester tester) async {
      await pumpSecurity(tester);
      expect(find.byKey(const Key('security_overview_hero')), findsOneWidget);
      expect(find.byKey(const Key('security_shortcuts')), findsOneWidget);
      expect(
        find.byKey(const Key('security_center_recommendations')),
        findsOneWidget,
      );
      // The full-length assessment stack is NOT on the overview.
      expect(find.byKey(const Key('security_center_score')), findsNothing);
      expect(find.byKey(const Key('security_center_apps')), findsNothing);
      expect(find.byKey(const Key('grace_selector')), findsNothing);
      // Board rows present.
      expect(find.text('Protection Health'), findsOneWidget);
      expect(find.text('App Lock Permissions'), findsOneWidget);
      expect(find.text('Lock Timing'), findsOneWidget);
      expect(find.text('Authentication'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'rows navigate to the dedicated detail destinations and back '
        'returns to the overview', (WidgetTester tester) async {
      final AppContainer container = await pumpSecurity(tester);

      await tester.tap(find.byKey(const Key('security_shortcut_unlock')));
      await tester.pumpAndSettle();
      expect(find.text('Authentication'), findsOneWidget); // route title
      expect(
        find.widgetWithText(SecurityStatusItem, SecurityScreen.changePinTitle),
        findsOneWidget,
      );
      expect(
          (container.watcher as StaticWatcherService).authorizePackageCalls, 0);
      // Back to the overview.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('security_overview_hero')), findsOneWidget);

      await tester.tap(find.byKey(const Key('security_shortcut_relock')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('grace_selector')), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('security_shortcut_permissions')));
      await tester.pumpAndSettle();
      expect(find.text('App lock permissions'), findsOneWidget);
      expect(find.text('Usage access'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
