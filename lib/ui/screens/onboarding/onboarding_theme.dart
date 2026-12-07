import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// Theme used only by the first-run flow and its permission detail routes.
final ThemeData onboardingTheme = DsThemes.build(Brightness.dark).copyWith(
  scaffoldBackgroundColor: const Color(0xFF071222),
);
