import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/apps/apps_screen.dart';
import '../screens/home/home_palette.dart';
import '../screens/home/home_screen.dart';
import '../screens/security/security_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/smart/smart_screen.dart';

/// Main application shell: hosts the five top-level sections behind a
/// Material 3 bottom [NavigationBar].
///
/// Tabs are kept alive with an [IndexedStack] so switching never loses
/// scroll positions or in-progress state. Future screens (PIN setup, lock
/// challenge, onboarding) are pushed as full-screen routes on top of this
/// shell — the bottom bar belongs to the top-level sections only.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  // Rebuilt with the shell so Home (Phase 7 / M2), the Security Center
  // (Phase 9 / M1) and Apps (Phase 9 / M3: dismissed suggestions) learn when
  // their tab becomes visible. Same types and order keep every tab's state.
  List<Widget> get _screens => <Widget>[
        HomeScreen(onNavigate: _selectTab, isActive: _selectedIndex == 0),
        AppsScreen(isActive: _selectedIndex == 1),
        SmartScreen(isActive: _selectedIndex == 2),
        SecurityScreen(onNavigate: _selectTab, isActive: _selectedIndex == 3),
        const SettingsScreen(),
      ];

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      return;
    }
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final bool brandedDark = Theme.of(context).brightness == Brightness.dark;
    // Phase 1 (final): every shell surface resolves the active HomePalette
    // variant (Obsidian dark default, neutral white/graphite light).
    final HomePalette p = HomePalette.of(context);
    // Phase 1 (Obsidian & Sapphire): Home renders its own branded
    // header, so the shell carries no AppBar; the other four screens
    // keep their own titles untouched. Exactly ONE active indicator —
    // the rounded-square sapphire tile behind the selected glyph, white
    // selected icon/label, soft-gray `#A7B1C0` inactive states, on the
    // approved obsidian bar with a subtle `#303844` top hairline.
    final Color inactive = p.textSecondary;
    final Color activeLabel = p.textPrimary;
    // Stage 2 — Android system-bar integration (Phase 1 final): icon
    // contrast is set against the ACTUAL rendered background of the
    // active palette variant — light icons on Obsidian, dark icons on
    // white/graphite — including the navigation-bar icons. The status-bar
    // colour is left untouched (platform-controlled) while its icon
    // brightness is pinned to the rendered surface. Splash/onboarding
    // keep their own approved AnnotatedRegion values.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness:
            brandedDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: brandedDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: p.background,
        systemNavigationBarIconBrightness:
            brandedDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        body: IndexedStack(index: _selectedIndex, children: _screens),
        // NavigationBar has no iconTheme/navigationBarTheme parameters; icon
        // styling is scoped through the NavigationBarTheme wrapper widget
        // (closest NavigationBarThemeData wins over ThemeData's).
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: p.background,
              indicatorColor: p.primary,
              // Approved compact rounded-square tile behind the selected
              // glyph — not the default 64x32 horizontal pill.
              indicatorShape: const _CompactNavIndicator(),
              iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
                (Set<WidgetState> states) => IconThemeData(
                  size: 24,
                  color: states.contains(WidgetState.selected)
                      ? Colors.white
                      : inactive,
                ),
              ),
            ),
            child: NavigationBar(
              elevation: 0,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
                (Set<WidgetState> states) => TextStyle(
                  // Typography role: navigation labels are 11-12sp / w500;
                  // selection is conveyed by the tile and foreground color.
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: states.contains(WidgetState.selected)
                      ? activeLabel
                      : inactive,
                ),
              ),
              selectedIndex: _selectedIndex,
              onDestinationSelected: _selectTab,
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  key: Key('nav_home'),
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  key: Key('nav_apps'),
                  icon: Icon(Icons.apps_outlined),
                  selectedIcon: Icon(Icons.apps),
                  label: 'Apps',
                ),
                NavigationDestination(
                  key: Key('nav_smart'),
                  icon: Icon(Icons.schedule_outlined),
                  selectedIcon: Icon(Icons.schedule),
                  label: 'Smart',
                ),
                NavigationDestination(
                  key: Key('nav_security'),
                  icon: Icon(Icons.shield_outlined),
                  selectedIcon: Icon(Icons.shield),
                  label: 'Security',
                ),
                NavigationDestination(
                  key: Key('nav_settings'),
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Approved compact rounded-square selection tile for the bottom
/// navigation. The platform paints the indicator inside the standard
/// 64x32 destination box; this shape draws a centered square limited by
/// the box height (32x32, r10) so the selected treatment reads as a
/// compact tile behind the glyph instead of a wide horizontal pill.
class _CompactNavIndicator extends ShapeBorder {
  const _CompactNavIndicator({this.radius = 10});

  final double radius;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final double side = math.min(rect.width, rect.height);
    final Rect square = Rect.fromCenter(
      center: rect.center,
      width: side,
      height: side,
    );
    // dart:ui RRect has no toPath(); addRRect is the supported constructor.
    return Path()
      ..addRRect(RRect.fromRectAndRadius(square, Radius.circular(radius)));
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  ShapeBorder scale(double t) => _CompactNavIndicator(radius: radius * t);

  /// Paints the approved Sapphire finish for the selected tile: the
  /// surrounding `Ink`/`ShapeDecoration` supplies the solid `#3978F5`
  /// base fill through [getOuterPath], and this adds the reference's
  /// subtle #3978F5 → #2F66D8 gradient clipped to the same rounded
  /// square. No outline is drawn — [dimensions] stays zero.
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final double side = math.min(rect.width, rect.height);
    final Rect square = Rect.fromCenter(
      center: rect.center,
      width: side,
      height: side,
    );
    // Not const: `HomePalette.dark.*` are instance-field reads on a const
    // object, which constant evaluation rejects (const_eval_property_access).
    // The indicator keeps the theme-independent reference Sapphire finish
    // in every theme; only the const-ness changes, never the stops.
    final Paint paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          HomePalette.dark.primary,
          HomePalette.dark.primaryDeep,
        ],
      ).createShader(square);
    canvas.drawPath(
      Path()
        ..addRRect(RRect.fromRectAndRadius(square, Radius.circular(radius))),
      paint,
    );
  }
}
