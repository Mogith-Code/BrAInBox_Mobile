import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// A borderless status pill: a small coloured dot and a word on a soft tint.
/// The one shape and text size for every status label in the student app.
///
/// ```dart
/// const StatusDotPill(
///   label: 'Weak',
///   dot: AppColors.error,
///   background: AppColors.errorSoft,
///   foreground: AppColors.errorDark,
/// )
/// ```
class StatusDotPill extends StatelessWidget {
  const StatusDotPill({
    super.key,
    required this.label,
    required this.dot,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color dot;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
