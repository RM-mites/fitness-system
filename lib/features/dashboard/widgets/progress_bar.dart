import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';

class DreckProgressBar extends StatelessWidget {
  const DreckProgressBar({
    super.key,
    required this.value,
    this.color = DreckColors.primary,
    this.height = 8,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        color: color,
        backgroundColor: AppColors.of(context).border,
      ),
    );
  }
}
