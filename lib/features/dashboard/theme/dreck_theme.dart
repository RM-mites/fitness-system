import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class DreckColors {
  static const primary = AppColors.primary;
  static const primarySoft = Color(0xFFEDE9FE);
  static const secondary = AppColors.secondary;
  static const success = AppColors.success;
  static const protein = AppColors.protein;
  static const carbs = AppColors.carbs;
  static const fats = AppColors.fats;
  static const water = AppColors.water;
  static const steps = AppColors.steps;
  static const weight = AppColors.primary;
  static const calories = AppColors.calories;
}

class DreckText {
  static const title = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);
  static const big = TextStyle(fontSize: 26, fontWeight: FontWeight.w800);
  static const value = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
  static const body = TextStyle(fontSize: 14);
  static TextStyle muted(BuildContext context) =>
      TextStyle(fontSize: 12, color: AppColors.of(context).muted);
}
