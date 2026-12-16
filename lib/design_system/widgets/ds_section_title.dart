import 'package:flutter/material.dart';

/// Section header: bold title with an optional trailing action.
class DsSectionTitle extends StatelessWidget {
  const DsSectionTitle(
    this.title, {
    super.key,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  // Section-heading role: 17-18sp, weight 600.
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}
