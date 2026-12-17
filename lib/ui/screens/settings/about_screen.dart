import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appBuildName, appBuildNumber;

import '../../../design_system/design_system.dart';
import '../../widgets/premium_icon_tile.dart';

/// Settings module: About Smart App Lock.
///
/// The version and build number are the values the Flutter tool compiled
/// into this build (`FLUTTER_BUILD_NAME` / `FLUTTER_BUILD_NUMBER`, the same
/// values Gradle uses as `versionName` / `versionCode`), so they match the
/// installed APK. When a build does not provide them, "Not available" is
/// shown. Privacy Policy and Support links are intentionally absent until
/// the owner provides real destinations.
class AboutScreen extends StatelessWidget {
  const AboutScreen({
    super.key,
    this.version = appBuildName,
    this.buildNumber = appBuildNumber,
  });

  static const String routeName = '/settings/about';
  static const String appName = 'Smart App Lock';
  static const String notAvailable = 'Not available';

  static Route<void> route() => MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => const AboutScreen(),
      );

  /// Test seams; default to the compiled build values.
  final String? version;
  final String? buildNumber;

  static String _orNotAvailable(String? v) =>
      (v == null || v.trim().isEmpty) ? notAvailable : v;

  @override
  Widget build(BuildContext context) {
    final String shownVersion = _orNotAvailable(version);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color surface = dark ? const Color(0xFF0A1D43) : Colors.white;
    final Color border =
        dark ? const Color(0xFF183A70) : const Color(0xFFC5D6EC);
    return Scaffold(
      appBar: AppBar(
          title: const Text('About'),
          backgroundColor: dark ? const Color(0xFF061638) : null),
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
                    : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)])),
        child: ListView(padding: DsInsets.screen, children: <Widget>[
          Column(
              key: const Key('about_info_card'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 12),
                // Established application brand mark (the launcher glyph
                // used on Home), presented as a premium hero.
                Center(
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF0A1D43) : Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                          color:
                              context.dsColors.primary.withValues(alpha: .45)),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color:
                              context.dsColors.primary.withValues(alpha: .30),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: ExcludeSemantics(
                        child: Image.asset(
                          'assets/branding/launcher_foreground.png',
                          width: 76,
                          height: 76,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(appName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('App lock for Android.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: context.dsColors.textSecondary)),
                const SizedBox(height: 26),
                Text('App details',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                DsCard(
                    color: surface,
                    borderColor: border,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(children: <Widget>[
                      _InfoRow(
                          key: const Key('about_version'),
                          label: 'Version',
                          value: shownVersion),
                      Divider(height: 1, color: border),
                      _InfoRow(
                          key: const Key('about_build'),
                          label: 'Build number',
                          value: _orNotAvailable(buildNumber)),
                      Divider(height: 1, color: border),
                      const _InfoRow(label: 'Platform', value: 'Android'),
                    ])),
              ]),
          const SizedBox(height: DsSpacing.lg),
          Text('Legal',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          DsCard(
              key: const Key('about_licenses'),
              color: surface,
              borderColor: border,
              padding: const EdgeInsets.all(14),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: appName,
                  applicationVersion:
                      shownVersion == notAvailable ? null : shownVersion),
              child: Row(children: <Widget>[
                PremiumIconTile(
                    icon: Icons.description_rounded,
                    size: 44,
                    accent: context.dsColors.primary),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                      Text('Open-source licenses',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('Licenses of the libraries this app uses.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                  color: context.dsColors.textSecondary)),
                    ])),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded,
                    color: context.dsColors.textSecondary),
              ])),
        ]),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: DsInsets.row,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.dsColors.textSecondary,
                  ),
            ),
          ),
          Expanded(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
