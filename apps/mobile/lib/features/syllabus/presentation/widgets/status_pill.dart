import 'package:brainbox_core/brainbox_core.dart';
import 'package:flutter/material.dart';

import '../../domain/syllabus_models.dart';

/// Dot colour + label + tint for a status. Never colour alone.
class StatusStyle {
  const StatusStyle(this.label, this.dot, this.background, this.foreground);

  final String label;
  final Color dot;
  final Color background;
  final Color foreground;
}

extension MasteryLevelStyle on MasteryLevel {
  StatusStyle get style => switch (this) {
    MasteryLevel.weak => const StatusStyle(
      'Weak',
      AppColors.error,
      AppColors.errorSoft,
      AppColors.errorDark,
    ),
    MasteryLevel.improving => const StatusStyle(
      'Improving',
      AppColors.warning,
      AppColors.streakSoft,
      AppColors.streakDark,
    ),
    MasteryLevel.strong => const StatusStyle(
      'Strong',
      AppColors.secondary,
      AppColors.secondarySoft,
      AppColors.secondaryDark,
    ),
    MasteryLevel.mastered => const StatusStyle(
      'Mastered',
      AppColors.success,
      AppColors.successSoft,
      AppColors.successDark,
    ),
  };

  String get label => style.label;
}

extension TopicStatusStyle on TopicStatus {
  StatusStyle get style => switch (this) {
    TopicStatus.notStarted => const StatusStyle(
      'Not started',
      AppColors.mutedLight,
      AppColors.surfaceMuted,
      Color(0xFF475569), // slate-600: 4.5:1 on slate-100
    ),
    TopicStatus.inProgress => const StatusStyle(
      'In progress',
      AppColors.primary,
      AppColors.primarySoft,
      AppColors.primaryDark,
    ),
    TopicStatus.mastered => const StatusStyle(
      'Mastered',
      AppColors.success,
      AppColors.successSoft,
      AppColors.successDark,
    ),
  };

  String get label => style.label;
}

/// A small fully rounded chip: coloured dot + label on a tint.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.style});

  StatusPill.topic(TopicStatus status, {Key? key})
    : this(key: key, style: status.style);

  final StatusStyle style;

  @override
  Widget build(BuildContext context) => StatusDotPill(
    label: style.label,
    dot: style.dot,
    background: style.background,
    foreground: style.foreground,
  );
}

/// Weak / Improving / Strong / Mastered.
class MasteryChip extends StatelessWidget {
  const MasteryChip({super.key, required this.level});

  final MasteryLevel level;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mastery: ${level.label}',
    child: ExcludeSemantics(child: StatusPill(style: level.style)),
  );
}
