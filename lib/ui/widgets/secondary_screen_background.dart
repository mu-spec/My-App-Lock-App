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
              ? const <Color>[Color(0xFF061638), Color(0xFF030D27)]
              : const <Color>[Color(0xFFF2F6FC), Color(0xFFECEFF8)],
        ),
      ),
      child: child,
    );
  }
}
