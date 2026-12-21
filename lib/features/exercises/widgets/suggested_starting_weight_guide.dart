import 'package:flutter/material.dart';

import '../models/exercise.dart';

class SuggestedStartingWeightGuide extends StatelessWidget {
  final Exercise exercise;
  final String? difficulty;

  const SuggestedStartingWeightGuide({
    super.key,
    required this.exercise,
    required this.difficulty,
  });

  bool get _isBodyweight {
    final equipment = exercise.equipment.map((item) => item.toLowerCase());
    if (equipment.any(
      (item) =>
          item.contains('bodyweight') ||
          item.contains('body weight') ||
          item == 'none' ||
          item.contains('no equipment'),
    )) {
      return true;
    }

    final name = exercise.name.toLowerCase();
    return RegExp(
      r'\b(push[- ]?up|pull[- ]?up|chin[- ]?up|plank|burpee|mountain climber|air squat|bodyweight (squat|dip|lunge)|bench dip|triceps dip|inverted row)\b',
    ).hasMatch(name);
  }

  String get _difficultyLabel {
    final level = difficulty?.trim();
    if (level == null || level.isEmpty) return 'General';
    return '${level[0].toUpperCase()}${level.substring(1)}';
  }

  String get _intensityGuidance {
    if (_isBodyweight) {
      return switch (difficulty?.toLowerCase()) {
        'beginner' => 'Focus on controlled technique and a comfortable range.',
        'intermediate' => 'Maintain control through the full range of motion.',
        'advanced' =>
          'Use a harder variation only while maintaining strict form.',
        _ => 'Choose a variation you can perform with control.',
      };
    }
    return switch (difficulty?.toLowerCase()) {
      'beginner' => 'Start conservatively and focus on controlled technique.',
      'intermediate' =>
        'Choose a manageable load that leaves 2–3 controlled reps in reserve.',
      'advanced' => 'Choose a challenging load while maintaining proper form.',
      _ => 'Choose a comfortable starting weight and adjust gradually.',
    };
  }

  String get _weightGuidance {
    if (_isBodyweight) return 'Bodyweight — no additional weight needed.';
    return 'Choose a comfortable starting weight (kg or lb).';
  }

  String? get _equipmentGuidance {
    final equipment = exercise.equipment.join(' ').toLowerCase();
    if (equipment.contains('band')) {
      return 'Select a band resistance that allows smooth, controlled reps.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      color: colorScheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.fitness_center, size: 20, color: colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suggested Starting Weight · $_difficultyLabel',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _weightGuidance,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(_intensityGuidance, style: textTheme.bodySmall),
                  if (_equipmentGuidance case final guidance?) ...[
                    const SizedBox(height: 3),
                    Text(guidance, style: textTheme.bodySmall),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    'The last 2–3 reps should feel challenging while maintaining proper form.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
