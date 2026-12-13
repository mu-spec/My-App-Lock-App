import 'package:flutter/material.dart';

/// Shared visual background for secondary pages; does not alter their state.
class SecondaryScreenBackground extends StatelessWidget {
  const SecondaryScreenBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const <Color>[Color(0xFF0B2234), Color(0xFF071222)]
              : const <Color>[Color(0xFFF2F8FA), Color(0xFFF3F5FB)],
        ),
      ),
      child: child,
    );
  }
}
