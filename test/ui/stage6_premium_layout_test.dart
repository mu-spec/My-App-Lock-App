import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/app/theme/app_theme.dart';
import 'package:smart_app_lock/app/theme/theme_preference.dart';
import 'package:smart_app_lock/data/storage/impl/in_memory_local_database.dart';
import 'package:smart_app_lock/services/impl/static_notification_privacy_service.dart';
import 'package:smart_app_lock/ui/screens/security/notification_privacy_screen.dart';
import 'package:smart_app_lock/ui/screens/settings/about_screen.dart';
import 'package:smart_app_lock/ui/screens/settings/notification_settings_screen.dart';
import 'package:smart_app_lock/ui/screens/settings/settings_screen.dart';

/// Stage 6 — prepared presentation checks for the premium Settings,
/// Notifications, Notification Privacy and About screens. Written for the
/// user to run on Windows; NOT executed in this workspace (execution
/// restrictions).
///
/// Covers: artwork registration, identity-palette adoption (and legacy
/// removal), the approved Settings organization with the three genuine
/// theme options, the grouped Notifications screen with no fictional
/// preferences, the Notification Privacy disclosures kept verbatim and
/// unique, and the genuine About destinations only.
void main() {
  final List<String> stage6Sources = <String>[
    'lib/ui/screens/settings/settings_screen.dart',
    'lib/ui/screens/settings/notification_settings_screen.dart',
    'lib/ui/screens/settings/about_screen.dart',
    'lib/ui/screens/security/notification_privacy_screen.dart',
  ];

  const List<String> legacy = <String>[
    '0xFF0B2234',
    '0xFF071222',
    '0xFFF2F8FA',
    '0xFFF3F5FB',
    '0xFF102C40',
    '0xFF315263',
    '0xFFD3E2E8',
  ];

  test('Stage 6 artwork exists and is registered in pubspec', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    for (final String asset in <String>[
      'assets/premium_3d/art_theme_appearance.png',
      'assets/premium_3d/art_settings.png',
      'assets/premium_3d/art_notification_privacy.png',
      'assets/branding/launcher_foreground.png',
    ]) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
      expect(pubspec, contains(asset), reason: '$asset must be registered');
    }
  });

  test('Stage 6 sources use the identity palette and no legacy colors', () {
    for (final String path in stage6Sources) {
      final String source = File(path).readAsStringSync();
      for (final String hex in legacy) {
        expect(source.contains(hex), isFalse,
            reason: '$path still contains legacy color $hex');
      }
      expect(source.contains('0xFF061638') || source.contains('0xFF030D27'),
          isTrue,
          reason: '$path must use the identity background');
    }
    final String settings =
        File('lib/ui/screens/settings/settings_screen.dart').readAsStringSync();
    expect(settings, contains("Key('settings_theme_toggle')"));
    final String appearance =
        File('lib/ui/screens/settings/appearance_screen.dart')
            .readAsStringSync();
    expect(appearance, contains('theme_option_'));
    expect(appearance, contains("DsSectionTitle('Theme')"));
    // Physical-device correction: the Settings composition is heading ->
    // groups only — no standalone illustration space in the tab or the
    // theme selector (the approved artwork files remain registered).
    expect(settings, isNot(contains('art_theme_appearance.png')));
    expect(settings, isNot(contains('art_settings.png')));
    final String np =
        File('lib/ui/screens/security/notification_privacy_screen.dart')
            .readAsStringSync();
    expect(np, contains('art_notification_privacy.png'));
    expect(np, contains('Important Android limitations'));
  });

  testWidgets(
      'Settings: approved organization and three genuine theme '
      'options with selected state', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ThemePreferenceController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(ThemePreferenceScope(
      controller: controller,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: SettingsScreen()),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text(SettingsScreen.description), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.byKey(const Key('settings_notifications')), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
    expect(find.byKey(const Key('settings_about')), findsOneWidget);

    final Finder toggle = find.byKey(const Key('settings_theme_toggle'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    final Finder selector = find.byKey(const Key('settings_theme_selector'));
    expect(selector, findsOneWidget);
    for (final AppThemePreference p in AppThemePreference.values) {
      final Finder option = find.byKey(Key('theme_option_${p.id}'));
      expect(find.descendant(of: selector, matching: option), findsOneWidget,
          reason: p.id);
      expect(
          tester
              .getSize(find.descendant(of: selector, matching: option))
              .height,
          greaterThanOrEqualTo(48),
          reason: '${p.id} must keep a 48 dp target');
    }
    await tester.ensureVisible(find.byKey(const Key('theme_option_dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme_option_dark')));
    await tester.pumpAndSettle();
    expect(controller.value, AppThemePreference.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Notifications screen: grouped genuine states only, no '
      'fictional preferences', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory();
    addTearDown(container.capabilityMonitor.dispose);
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const NotificationSettingsScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notif_settings_permission_card')),
        findsOneWidget);
    expect(find.byKey(const Key('notif_settings_permission_status')),
        findsOneWidget);
    expect(
        find.byKey(const Key('notif_settings_open_android')), findsOneWidget);
    expect(find.byKey(const Key('notif_settings_access_card')), findsOneWidget);
    expect(
        find.byKey(const Key('notif_settings_access_status')), findsOneWidget);
    expect(find.byKey(const Key('notif_settings_open_access')), findsOneWidget);
    expect(find.byKey(const Key('notif_settings_privacy')), findsOneWidget);

    // Spec §5: never invent notification preferences or categories.
    for (final String banned in <String>[
      'Security alerts',
      'Rule reminders',
      'App updates',
      'Sound and vibration',
      'LED light',
      'Preview',
    ]) {
      expect(find.text(banned), findsNothing, reason: banned);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Notification Privacy: artwork, sections and disclosures '
      'kept verbatim and unique', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = AppContainer.inMemory(
      database: InMemoryLocalDatabase(),
      notificationPrivacy: StaticNotificationPrivacyService(),
    );
    addTearDown(container.capabilityMonitor.dispose);
    await container.notificationPrivacyStartup;
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        home: NotificationPrivacyScreen(container: container),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text(NotificationPrivacyText.intro), findsOneWidget);
    expect(find.byKey(const Key('np_limits')), findsOneWidget);
    expect(find.text(NotificationPrivacyText.limits), findsOneWidget);
    expect(find.byKey(const Key('np_profiles_note')), findsOneWidget);
    expect(find.text(NotificationPrivacyText.profilesNote), findsOneWidget);
    expect(find.byKey(const Key('np_access_status')), findsOneWidget);
    expect(find.byKey(const Key('np_open_access')), findsOneWidget);
    expect(find.text(NotificationPrivacyText.title), findsOneWidget);
    // Disclosures must remain on screen (not hidden behind expansion).
    expect(find.text(NotificationPrivacyText.limits), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('About: genuine brand, version and licenses only',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const AboutScreen(
        version: '1.2.3',
        buildNumber: '45',
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('about_info_card')), findsOneWidget);
    expect(find.byKey(const Key('about_version')), findsOneWidget);
    expect(find.byKey(const Key('about_build')), findsOneWidget);
    expect(find.byKey(const Key('about_licenses')), findsOneWidget);
    expect(find.text('Smart App Lock'), findsOneWidget);
    expect(find.text('1.2.3'), findsOneWidget);
    expect(find.byType(Image), findsWidgets,
        reason: 'the established brand mark is shown');
    // Spec §7: no invented support/privacy destinations.
    for (final String banned in <String>[
      'Help Center',
      'Contact Support',
      'Privacy Policy',
      'Terms of Use',
      'What’s new',
      "What's new",
      'Backup & restore',
    ]) {
      expect(find.text(banned), findsNothing, reason: banned);
    }
    expect(tester.takeException(), isNull);
  });
}
