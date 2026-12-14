import 'package:flutter/material.dart';

import '../onboarding/onboarding_visuals.dart';
import '../onboarding/premium_setup.dart';
import '../onboarding/group_one_artwork.dart';
import '../../../app/app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../../security/credentials/credential_manager.dart';
import '../../widgets/entry_shake.dart';
import '../../widgets/premium_icon_tile.dart';

/// Steps of the PIN setup flow.
enum PinSetupStep {
  chooseLength,
  enter,
  confirm,

  /// Confirmation did not match (Phase 2C): the user decides whether to
  /// re-enter only the confirmation or start the PIN over. Nothing is
  /// saved at this point.
  mismatch,
  success,
}

/// Initial PIN setup screen.
///
/// **Confirmation is mandatory** — enrollment runs only after the second
/// entry matches the first (Phase 2C). Mismatches land on a dedicated
/// retry state with two clean choices:
///
///  * **Re-confirm PIN** — keeps the first entry and re-asks only the
///    confirmation (the user suspects a typo in the second entry);
///  * **Start over** — clears everything and restarts at the first entry.
///
/// A shake animation and red error dots make a mismatch impossible to miss,
/// and no partial credential is ever saved.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({
    super.key,
    this.credentialManager,
    this.initialLength,
    this.title = 'Set up PIN',
    this.onboardingStyle = false,
  }) : assert(
            initialLength == null || initialLength == 4 || initialLength == 6);

  /// Overrides the manager resolved from [AppScope] (tests/previews).
  final CredentialManager? credentialManager;

  /// Skips the length step when a length is already known
  /// (used by the change-PIN flow, Phase 2K).
  final int? initialLength;

  /// App-bar title (the change-PIN flow passes a different one).
  final String title;

  /// Visual styling only; enrollment and verification are unchanged.
  final bool onboardingStyle;

  static const String chooseLengthTitle = 'Choose PIN length';
  static const String enterPinTitle = 'Enter your new PIN';
  static const String confirmPinTitle = 'Confirm your PIN';
  static const String successTitle = 'PIN is set';

  static const String mismatchTitle = "PINs don't match";
  static const String mismatchMessage =
      'The confirmation did not match the PIN you entered. '
      'Nothing was saved.';
  static const String reconfirmLabel = 'Re-confirm PIN';
  static const String startOverLabel = 'Start over';
  static const String saveFailedMessage =
      'Could not save your PIN. Please try again.';

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen>
    with SingleTickerProviderStateMixin, EntryShakeMixin {
  PinSetupStep _step = PinSetupStep.chooseLength;
  int? _length;
  String _entered = '';
  String? _firstPin;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    initShake();

    final int? initial = widget.initialLength;
    if (initial != null) {
      _length = initial;
      _step = PinSetupStep.enter;
    }
  }

  @override
  void dispose() {
    disposeShake();
    super.dispose();
  }

  CredentialManager get _manager =>
      widget.credentialManager ?? AppScope.read(context)!.auth;

  void _chooseLength(int length) {
    setState(() {
      _length = length;
      _step = PinSetupStep.enter;
      _entered = '';
      _firstPin = null;
      _error = null;
    });
  }

  void _goBackToLengthChoice() {
    setState(() {
      _step = PinSetupStep.chooseLength;
      _entered = '';
      _firstPin = null;
      _error = null;
    });
  }

  /// Phase 2C: keep the first PIN, only redo the confirmation.
  void _reconfirm() {
    setState(() {
      _step = PinSetupStep.confirm;
      _entered = '';
      _error = null;
    });
  }

  /// Phase 2C: drop everything and restart from the first entry.
  void _startOver() {
    setState(() {
      _step = PinSetupStep.enter;
      _entered = '';
      _firstPin = null;
      _error = null;
    });
  }

  void _onDigit(String digit) {
    final int? length = _length;
    if (_saving || length == null) {
      return;
    }
    if (_step != PinSetupStep.enter && _step != PinSetupStep.confirm) {
      return;
    }
    if (_entered.length >= length) {
      return;
    }
    setState(() {
      _entered += digit;
      _error = null;
    });
    if (_entered.length == length) {
      _onCompleted();
    }
  }

  void _onDelete() {
    if (_saving || _entered.isEmpty) {
      return;
    }
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  void _onDeleteAll() {
    if (_saving) {
      return;
    }
    setState(() => _entered = '');
  }

  /// Fires automatically when the entry reaches the target length.
  Future<void> _onCompleted() async {
    // Let the last dot paint before switching steps.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!mounted || _saving) {
      return;
    }

    if (_step == PinSetupStep.enter) {
      setState(() {
        _firstPin = _entered;
        _step = PinSetupStep.confirm;
        _entered = '';
      });
      return;
    }

    // Confirmation step: nothing is saved unless it matches (Phase 2C).
    if (_entered == _firstPin) {
      await _enroll(_entered);
    } else {
      shake();
      setState(() {
        _step = PinSetupStep.mismatch;
        _entered = '';
      });
    }
  }

  Future<void> _enroll(String pin) async {
    setState(() => _saving = true);
    final result = await _manager.enrollPin(pin);
    if (!mounted) {
      return;
    }

    if (result.isSuccess) {
      // Best-effort: the initial setup is now complete.
      final prefs = AppScope.read(context)?.preferences;
      if (prefs != null) {
        try {
          await prefs.setOnboardingCompleted(true);
        } catch (_) {
          // Non-critical — just a hint for later phases.
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _step = PinSetupStep.success;
        // Phase 2D hygiene: drop the raw PIN from widget state the moment
        // enrollment completes — only the derived hash exists in storage.
        _entered = '';
        _firstPin = null;
      });
    } else {
      setState(() {
        _saving = false;
        _error = PinSetupScreen.saveFailedMessage;
        _step = PinSetupStep.enter;
        _entered = '';
        _firstPin = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        backgroundColor: widget.onboardingStyle
            ? PremiumTokens.background
            : Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF071222)
                : null,
      ),
      body: DecoratedBox(
        decoration: widget.onboardingStyle
            // Premium midnight setup surface (onboarding only).
            ? const BoxDecoration(color: PremiumTokens.background)
            : BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: Theme.of(context).brightness == Brightness.dark
                        ? const <Color>[Color(0xFF0B2234), Color(0xFF071222)]
                        : const <Color>[Color(0xFFF2F8FA), Color(0xFFF3F5FB)])),
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: switch (_step) {
              PinSetupStep.chooseLength => _buildChooseLength(),
              PinSetupStep.enter => _buildEntry(confirming: false),
              PinSetupStep.confirm => _buildEntry(confirming: true),
              PinSetupStep.mismatch => _buildMismatch(),
              PinSetupStep.success => _buildSuccess(),
            },
          ),
        ),
      ),
    );
  }

  // -- steps ---------------------------------------------------------------

  Widget _buildChooseLength() {
    if (widget.onboardingStyle) return _buildOnboardingLength();
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('choose_length'),
      padding: DsInsets.screen,
      children: <Widget>[
        const SizedBox(height: DsSpacing.sm),
        Text(
          PinSetupScreen.chooseLengthTitle,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: DsSpacing.sm),
        Text(
          'Pick the length of the PIN you will enter to unlock '
          'protected apps.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: DsSpacing.xl),
        _LengthCard(
          length: 4,
          subtitle: 'Quickest to enter',
          selected: _length == 4,
          onTap: () => _chooseLength(4),
        ),
        const SizedBox(height: DsSpacing.md),
        _LengthCard(
          length: 6,
          subtitle: 'More combinations',
          selected: _length == 6,
          onTap: () => _chooseLength(6),
        ),
      ],
    );
  }

  Widget _buildEntry({required bool confirming}) {
    if (widget.onboardingStyle) {
      return _buildOnboardingEntry(confirming: confirming);
    }
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final int length = _length!;
    return ListView(
      key: ValueKey<String>(confirming ? 'confirm' : 'enter'),
      padding: DsInsets.screen,
      children: <Widget>[
        const SizedBox(height: DsSpacing.sm),
        Center(
            child: Text(
                confirming ? 'STEP 2 OF 2 · CONFIRM' : 'STEP 1 OF 2 · CREATE',
                style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6))),
        const SizedBox(height: DsSpacing.md),
        Center(
          child: Text(
            confirming
                ? PinSetupScreen.confirmPinTitle
                : PinSetupScreen.enterPinTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: DsSpacing.xs),
        Center(
          child: Text(
            widget.onboardingStyle
                ? (confirming ? 'Enter it again' : '$length-digit PIN')
                : (confirming
                    ? 'Re-enter your $length-digit PIN'
                    : 'Enter your new $length-digit PIN'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          _ErrorBanner(message: _error!),
        ],
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: shakeWrap(DsPinDots(filled: _entered.length, total: length)),
        ),
        const SizedBox(height: DsSpacing.xl),
        DsPinPad(
          onDigit: _onDigit,
          onDelete: _onDelete,
          onDeleteAll: _onDeleteAll,
          enabled: !_saving,
          showKeyBackground: widget.onboardingStyle,
        ),
        if (_saving) ...<Widget>[
          const SizedBox(height: DsSpacing.lg),
          const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        ],
        const SizedBox(height: DsSpacing.lg),
        Center(
          child: DsButton(
            label: 'Change PIN length',
            variant: DsButtonVariant.ghost,
            size: DsButtonSize.small,
            onPressed: _saving ? null : _goBackToLengthChoice,
          ),
        ),
      ],
    );
  }

  /// Phase 2C: dedicated mismatch state — nothing was saved.
  Widget _buildMismatch() {
    if (widget.onboardingStyle) return _buildOnboardingResult(success: false);
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    final int length = _length!;
    return ListView(
      key: const ValueKey<String>('mismatch'),
      padding: DsInsets.screen,
      children: <Widget>[
        const SizedBox(height: DsSpacing.lg),
        if (widget.onboardingStyle)
          Center(
              child: OnboardingStatusArtwork(
                  icon: Icons.sync_problem_rounded, color: palette.danger))
        else
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: palette.danger.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border:
                    Border.all(color: palette.danger.withValues(alpha: 0.4)),
              ),
              child: Icon(Icons.sync_problem, size: 36, color: palette.danger),
            ),
          ),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: Text(
            PinSetupScreen.mismatchTitle,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DsSpacing.sm),
        Center(
          child: Text(
            PinSetupScreen.mismatchMessage,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: shakeWrap(DsPinDots(filled: 0, total: length, error: true)),
        ),
        const SizedBox(height: DsSpacing.xxl),
        DsButton(
          label: PinSetupScreen.reconfirmLabel,
          expand: true,
          onPressed: _reconfirm,
        ),
        const SizedBox(height: DsSpacing.md),
        DsButton(
          label: PinSetupScreen.startOverLabel,
          variant: DsButtonVariant.outline,
          expand: true,
          onPressed: _startOver,
        ),
      ],
    );
  }

  Widget _buildSuccess() {
    if (widget.onboardingStyle) return _buildOnboardingResult(success: true);
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('success'),
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      children: <Widget>[
        if (widget.onboardingStyle)
          Center(
              child: OnboardingStatusArtwork(
                  icon: Icons.check_rounded, color: palette.success))
        else
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: palette.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.success.withValues(alpha: 0.4),
                ),
              ),
              child:
                  Icon(Icons.check_rounded, size: 44, color: palette.success),
            ),
          ),
        const SizedBox(height: DsSpacing.xl),
        Center(
          child: Text(
            PinSetupScreen.successTitle,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: DsSpacing.sm),
        Center(
          child: Text(
            widget.onboardingStyle
                ? 'Next, finish setting up protection.'
                : 'Your $_length-digit PIN protects your apps from now on.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: DsSpacing.xxl),
        DsButton(
          label: 'Done',
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }

  // These first-run layouts reuse the same state, callbacks and enrollment path.
  Widget _buildOnboardingLength() {
    final text = Theme.of(context).textTheme;
    final palette = context.dsColors;
    return ListView(
      key: const ValueKey<String>('choose_length'),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: <Widget>[
        Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 10),
                const SetupIllustration(
                  asset: 'assets/illustrations/onboarding/pin_length.png',
                  height: 150,
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            PremiumSetup.accent,
                            PremiumSetup.deepPrimary,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: GroupOneIcon(
                        glyph: GroupOneGlyph.pin,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(PinSetupScreen.chooseLengthTitle,
                          style: text.headlineSmall?.copyWith(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.4,
                          )),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Pick a PIN length for your protected apps.',
                    style: text.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                        fontSize: 16,
                        height: 1.4)),
                const SizedBox(height: 32),
                _OnboardingLengthOption(
                    length: 4,
                    subtitle: 'Quick to enter',
                    onTap: () => _chooseLength(4)),
                const SizedBox(height: 14),
                _OnboardingLengthOption(
                    length: 6,
                    subtitle: 'More combinations',
                    onTap: () => _chooseLength(6)),
              ]),
        )),
      ],
    );
  }

  Widget _buildOnboardingEntry({required bool confirming}) {
    final text = Theme.of(context).textTheme;
    final palette = context.dsColors;
    final int length = _length!;
    // Tall phones get the security artwork; compact heights keep the
    // keypad and dots in immediate reach (320x568, accessibility scales).
    final bool tall = MediaQuery.sizeOf(context).height >= 700;
    return ListView(
      key: ValueKey<String>(confirming ? 'confirm' : 'enter'),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
      children: <Widget>[
        if (tall) ...<Widget>[
          const SetupIllustration(
            asset: 'assets/illustrations/onboarding/pin_security.png',
            height: 88,
          ),
          const SizedBox(height: 10),
        ],
        Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PinStage(confirming: confirming),
                const SizedBox(height: 26),
                Text(
                    confirming
                        ? PinSetupScreen.confirmPinTitle
                        : PinSetupScreen.enterPinTitle,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.4)),
                const SizedBox(height: 8),
                Text(
                    confirming
                        ? 'Enter the same $length-digit PIN again'
                        : '$length-digit PIN',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                        fontSize: 16,
                        height: 1.4)),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _ErrorBanner(message: _error!)
                ],
                const SizedBox(height: 28),
                Center(
                    child: shakeWrap(DsPinDots(
                        filled: _entered.length,
                        total: length,
                        dotSize: 20,
                        dotSpacing: 19))),
                const SizedBox(height: 26),
                Center(
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: DsPinPad(
                      onDigit: _onDigit,
                      onDelete: _onDelete,
                      onDeleteAll: _onDeleteAll,
                      enabled: !_saving,
                      showKeyBackground: true),
                )),
                if (_saving) ...<Widget>[
                  const SizedBox(height: 16),
                  const Center(
                      child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5))),
                ],
                const SizedBox(height: 16),
                Center(
                    child: DsButton(
                        label: 'Change PIN length',
                        wrapLabel: true,
                        variant: DsButtonVariant.ghost,
                        size: DsButtonSize.small,
                        onPressed: _saving ? null : _goBackToLengthChoice)),
              ]),
        )),
      ],
    );
  }

  Widget _buildOnboardingResult({required bool success}) {
    final text = Theme.of(context).textTheme;
    final palette = context.dsColors;
    return ListView(
      key: ValueKey<String>(success ? 'success' : 'mismatch'),
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 32),
      children: <Widget>[
        Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(child: PinResultArtwork(success: success)),
                const SizedBox(height: 24),
                Text(
                    success
                        ? PinSetupScreen.successTitle
                        : PinSetupScreen.mismatchTitle,
                    textAlign: TextAlign.center,
                    style: text.headlineSmall?.copyWith(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.4)),
                const SizedBox(height: 12),
                Text(
                    success
                        ? 'Next, finish setting up protection.'
                        : PinSetupScreen.mismatchMessage,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                        fontSize: 16,
                        height: 1.4)),
                if (!success) ...<Widget>[
                  const SizedBox(height: 22),
                  Center(
                      child: shakeWrap(DsPinDots(
                          filled: 0,
                          total: _length!,
                          error: true,
                          dotSize: 18,
                          dotSpacing: 16))),
                ],
                const SizedBox(height: 32),
                if (success)
                  DsButton(
                      label: 'Done',
                      expand: true,
                      wrapLabel: true,
                      onPressed: () => Navigator.of(context).pop(true))
                else ...<Widget>[
                  DsButton(
                      label: PinSetupScreen.reconfirmLabel,
                      expand: true,
                      wrapLabel: true,
                      onPressed: _reconfirm),
                  const SizedBox(height: 12),
                  DsButton(
                      label: PinSetupScreen.startOverLabel,
                      variant: DsButtonVariant.outline,
                      expand: true,
                      wrapLabel: true,
                      onPressed: _startOver),
                ],
              ]),
        )),
      ],
    );
  }
}

/// A direct choice, not a pre-selected credential. Tapping still advances immediately.
class _OnboardingLengthOption extends StatelessWidget {
  const _OnboardingLengthOption(
      {required this.length, required this.subtitle, required this.onTap});
  final int length;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dsColors;
    final text = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: palette.border.withValues(alpha: .42)),
          boxShadow: [
            BoxShadow(
                color: palette.textPrimary.withValues(alpha: .045),
                blurRadius: 14,
                offset: const Offset(0, 5))
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(children: <Widget>[
              Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: palette.border.withValues(alpha: .25))),
                  child: GroupOneIcon(
                      glyph: length == 4
                          ? GroupOneGlyph.pinFour
                          : GroupOneGlyph.pinSix,
                      size: 36,
                      color: palette.primary)),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                    Text('$length-digit PIN',
                        style: text.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: text.bodyMedium
                            ?.copyWith(color: palette.textSecondary)),
                  ])),
              const SizedBox(width: 8),
              Icon(Icons.arrow_forward_rounded,
                  size: 22, color: palette.primary),
            ]),
          ),
        ),
      ),
    );
  }
}

class _PinStage extends StatelessWidget {
  const _PinStage({required this.confirming});
  final bool confirming;
  @override
  Widget build(BuildContext context) {
    final palette = context.dsColors;
    final text = Theme.of(context).textTheme.labelMedium;
    return Column(children: <Widget>[
      Row(children: <Widget>[
        Expanded(
            child: Text('1  CREATE',
                key: const Key('pin_stage_create_label'),
                style: text?.copyWith(
                    color: !confirming
                        ? palette.primary
                        : palette.textSecondary.withValues(alpha: .7),
                    fontWeight: FontWeight.w800))),
        Text('2  CONFIRM',
            key: const Key('pin_stage_confirm_label'),
            style: text?.copyWith(
                color: confirming
                    ? palette.primary
                    : palette.textSecondary.withValues(alpha: .7),
                fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 8),
      Row(children: <Widget>[
        Expanded(
            child: Container(
                height: 5,
                decoration: BoxDecoration(
                    gradient: !confirming
                        ? const LinearGradient(
                            colors: <Color>[
                              PremiumSetup.accent,
                              PremiumSetup.cyan,
                            ],
                          )
                        : null,
                    color: !confirming ? null : palette.border,
                    borderRadius: BorderRadius.circular(4)))),
        const SizedBox(width: 6),
        Expanded(
            child: Container(
                height: 5,
                decoration: BoxDecoration(
                    gradient: confirming
                        ? const LinearGradient(
                            colors: <Color>[
                              PremiumSetup.accent,
                              PremiumSetup.cyan,
                            ],
                          )
                        : null,
                    color: confirming ? null : palette.border,
                    borderRadius: BorderRadius.circular(4)))),
      ]),
    ]);
  }
}

/// Length selection card (4 or 6 digits).
class _LengthCard extends StatelessWidget {
  const _LengthCard({
    required this.length,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final int length;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsPalette palette = context.dsColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DsCard(
      color: selected
          ? palette.primary.withValues(alpha: 0.12)
          : dark
              ? const Color(0xFF102C40)
              : Colors.white,
      borderColor: selected
          ? palette.primary
          : dark
              ? const Color(0xFF315263)
              : const Color(0xFFD3E2E8),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(children: <Widget>[
        PremiumIconTile(
            icon: length == 4 ? Icons.pin_rounded : Icons.password_rounded,
            size: 48),
        const SizedBox(width: DsSpacing.md),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text('$length-digit PIN',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: palette.textSecondary)),
            ])),
        const SizedBox(width: DsSpacing.sm),
        Icon(selected ? Icons.check_circle : Icons.chevron_right_rounded,
            color: selected ? palette.primary : palette.textSecondary),
      ]),
    );
  }
}

/// Inline error banner shown above the dots.
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsPalette palette = context.dsColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.danger.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(DsRadii.md),
        border: Border.all(color: palette.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline, size: 18, color: palette.danger),
          const SizedBox(width: DsSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(color: palette.danger),
            ),
          ),
        ],
      ),
    );
  }
}
