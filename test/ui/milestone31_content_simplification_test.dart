import 'package:flutter_test/flutter_test.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_apps_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_health_step.dart';
import 'package:smart_app_lock/ui/screens/onboarding/onboarding_permissions_step.dart';
import 'package:smart_app_lock/ui/screens/permissions/accessibility_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/overlay_setup_screen.dart';
import 'package:smart_app_lock/ui/screens/permissions/usage_access_screen.dart';

void main() {
  test('visible onboarding disclosure preserves each material privacy fact',
      () {
    final body = AccessibilitySetupScreen.onboardingDisclosureBody;
    final privacy = AccessibilitySetupScreen.onboardingDisclosurePrivacy;
    for (final phrase in <String>[
      'Android Accessibility service',
      'lock apps you choose',
      'app window opens',
      'app name (package name)',
      'window type',
      'even when Smart App Lock is closed',
      'on this phone',
      'checked against protected apps',
      'lock screen',
      'Usage access is slower',
    ]) {
      expect(body.toLowerCase(), contains(phrase.toLowerCase()),
          reason: phrase);
    }
    for (final phrase in <String>[
      'No screen text or other content is read',
      'no list of apps you open is kept',
      'does not tap, type or act for you',
      'never leaves your phone',
      'not shared',
      'After a failed unlock',
      'app name may be saved',
      'encrypted security records',
      'on this phone',
    ]) {
      expect(privacy.toLowerCase(), contains(phrase.toLowerCase()),
          reason: phrase);
    }
    expect(AccessibilitySetupScreen.notUsedElsewhere,
        'Not used for anything else.');
    expect(AccessibilitySetupScreen.consentQuestion, contains('agree'));
    expect(AccessibilitySetupScreen.openSettingsLabel, 'Agree');
    expect(AccessibilitySetupScreen.declineLabel, 'Not now');
    final note = AccessibilitySetupScreen.onboardingSettingsNote;
    for (final phrase in [
      'Agree opens Android settings',
      'Smart App Lock',
      'return',
      'warning',
      'turn it off later',
      'Not now leaves it off'
    ]) {
      expect(note, contains(phrase));
    }
  });

  test('required overlay and recommended usage preserve safety limitations',
      () {
    final overlay = OverlaySetupScreen.onboardingDisclosureBody;
    final shield = OverlaySetupScreen.onboardingDisclosureNever;
    for (final phrase in [
      'opaque shield',
      'immediately covers',
      'protected apps',
      'PIN',
      'pattern',
      'biometric'
    ]) {
      expect(overlay, contains(phrase));
    }
    for (final phrase in [
      'accepts no credentials',
      'disappears',
      'authentication screen is ready'
    ]) {
      expect(shield, contains(phrase));
    }
    final usage = UsageAccessScreen.onboardingNotGrantedMessage;
    for (final phrase in [
      'backup',
      'Android usage history',
      'slower than Accessibility',
      'may not hide the first frame',
      'protected app'
    ]) {
      expect(usage, contains(phrase));
    }
    expect(
        OnboardingPermissionsStep.permissions
            .firstWhere((p) => p.id == 'overlay')
            .required,
        isTrue);
    expect(
        OnboardingPermissionsStep.permissions
            .firstWhere((p) => p.id == 'usage')
            .required,
        isFalse);
  });

  test('concise onboarding guidance retains fail-closed qualifications', () {
    expect(OnboardingPermissionsStep.incompleteNote, contains('will not lock'));
    expect(OnboardingPermissionsStep.incompleteNote, contains('Accessibility'));
    expect(OnboardingPermissionsStep.incompleteNote, contains('lock shield'));
    expect(OnboardingPermissionsStep.notificationsWhy,
        contains('miss protection failures'));
    expect(OnboardingPermissionsStep.notificationsWhy,
        contains('app locking still works'));
    expect(OnboardingAppsStep.subtitle, contains('tap Protect'));
    expect(OnboardingAppsStep.subtitle, contains('skip'));
    expect(OnboardingAppsStep.loadFailedText, contains('No apps were added'));
    expect(OnboardingHealthStep.activeMessage,
        contains('PIN, pattern or biometrics'));
    expect(OnboardingHealthStep.activeScopeSummary, contains('last check'));
    expect(
        OnboardingHealthStep.activeScopeSummary, contains('not a guarantee'));
    expect(
        OnboardingHealthStep.activeScopeSummary, contains('cannot be checked'));
    expect(OnboardingHealthStep.unableMessage, contains('Do not assume'));
    expect(OnboardingHealthStep.incompleteMessage, contains('may not lock'));
    expect(OnboardingHealthStep.notificationsOnlyMessage,
        contains('App locking still works'));
    expect(OnboardingHealthStep.notificationsOnlyMessage,
        contains('miss a failure'));
    expect(OnboardingHealthStep.notificationsOnlyMessage,
        contains('status is hidden'));
  });
}
