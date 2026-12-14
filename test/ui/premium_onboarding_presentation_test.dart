import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/app/app_container.dart';
import 'package:smart_app_lock/app/app_scope.dart';
import 'package:smart_app_lock/design_system/design_system.dart';
import 'package:smart_app_lock/design_system/ds_palette_override.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_screen.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_theme.dart';
import 'package:smart_app_lock/ui/screens/onboarding/premium_setup.dart';

/// Phase 2 presentation coverage: the premium midnight identity is scoped
/// to onboarding, the approved illustration assets are bundled, and the
/// setup journey keeps light status icons on every step. Behavior and
/// security assertions live in the existing onboarding suites.
void main() {
  Future<void> pumpOnboarding(WidgetTester tester) async {
    final AppContainer container = AppContainer.inMemory();
    await tester.pumpWidget(AppScope(
      container: container,
      child: MaterialApp(
        theme: DsThemes.build(Brightness.light),
        home: const OnboardingScreen(),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('premium setup theme is midnight yet stays scoped',
      (WidgetTester tester) async {
    await pumpOnboarding(tester);
    final ThemeData scoped =
        Theme.of(tester.element(find.text(OnboardingScreen.welcomeTitle)));
    // Setup keeps the light base (component metrics unchanged) with the
    // approved midnight palette applied through the scoped override.
    expect(scoped.brightness, Brightness.light);
    expect(scoped.colorScheme.primary, PremiumSetup.palette.primary);
    expect(scoped.scaffoldBackgroundColor, PremiumSetup.palette.background);
    final DsPaletteOverride? override =
        scoped.extension<DsPaletteOverride>();
    expect(override, isNotNull);
    expect(override!.palette.background, PremiumTokens.background);
    expect(override.palette.textPrimary, PremiumTokens.textPrimary);

    // The same theme applied outside onboarding carries no palette
    // override, so unrelated screens cannot pick up setup colors.
    final ThemeData outside = DsThemes.build(Brightness.light);
    expect(outside.extension<DsPaletteOverride>(), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup steps keep light status icons over midnight',
      (WidgetTester tester) async {
    await pumpOnboarding(tester);
    AnnotatedRegion<SystemUiOverlayStyle> region() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byKey(const ValueKey<String>('onboarding_status_bar')));
    expect(region().value, SystemUiOverlayStyle.light);
    await tester.tap(find.text(OnboardingScreen.getStartedLabel));
    await tester.pumpAndSettle();
    // Authentication step (premium midnight surface as well).
    expect(find.text(OnboardingScreen.authTitle), findsOneWidget);
    expect(region().value, SystemUiOverlayStyle.light);
    expect(tester.takeException(), isNull);
  });

  testWidgets('authentication step renders the bundled unlock illustration',
      (WidgetTester tester) async {
    await pumpOnboarding(tester);
    await tester.tap(find.text(OnboardingScreen.getStartedLabel));
    await tester.pumpAndSettle();
    expect(find.text(OnboardingScreen.authTitle), findsOneWidget);
    // SetupIllustration hosts the approved artwork as a real Image widget.
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  test('every approved onboarding illustration asset is bundled', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const List<String> assets = <String>[
      'assets/illustrations/onboarding/unlock_methods.png',
      'assets/illustrations/onboarding/pin_length.png',
      'assets/illustrations/onboarding/pin_security.png',
      'assets/illustrations/onboarding/pattern_security.png',
      'assets/illustrations/onboarding/fingerprint_scanner.png',
      'assets/illustrations/onboarding/permission_layers.png',
      'assets/illustrations/onboarding/permission_accessibility.png',
      'assets/illustrations/onboarding/permission_overlay.png',
      'assets/illustrations/onboarding/permission_usage.png',
      'assets/illustrations/onboarding/app_selection.png',
      'assets/illustrations/onboarding/protection_success.png',
      'assets/illustrations/onboarding/protection_incomplete.png',
      'assets/illustrations/onboarding/protection_unknown.png',
    ];
    for (final String path in assets) {
      final ByteData data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(1024),
          reason: '$path must be a real bundled illustration');
    }
  });
}
