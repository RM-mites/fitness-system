import 'package:flutter/material.dart';

// Shared look for the Exercises feature, using the app-wide palette.
import '../../core/theme/app_theme.dart';

const kExAccent = AppColors.primary;
const kExInk = Color(0xFF1B1B2F);
const kExMuted = Color(0xFF8A8AA3);
const kExSurface = Color(0xFFF5F5FA);
const kExBorder = Color(0xFFE6E6F0);
const kExFav = AppColors.favorite;

String capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

Color difficultyColor(String? difficulty) {
  switch (difficulty) {
    case 'beginner':
      return AppColors.beginner;
    case 'intermediate':
      return AppColors.intermediate;
    case 'advanced':
      return AppColors.error;
    default:
      return kExMuted;
  }
}
