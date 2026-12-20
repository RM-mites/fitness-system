import 'package:flutter/material.dart';

class DreckColors {
  static const primary = Color(0xFF5B3DF5);
  static const primarySoft = Color(0xFFEDE9FE);
  static const header = Color(0xFF16162A);
  static const background = Color(0xFFF5F4FB);
  static const surface = Colors.white;
  static const textDark = Color(0xFF1B1B2F);
  static const textMuted = Color(0xFF8A8AA3);
  static const track = Color(0xFFE8E6F4);
  static const success = Color(0xFF22C58B);
  static const protein = Color(0xFF2BB894);
  static const carbs = Color(0xFF5B8DEF);
  static const fats = Color(0xFFF59E42);
  static const water = Color(0xFF3B9BF5);
  static const steps = Color(0xFF7CB342);
  static const weight = Color(0xFF5B3DF5);
  static const calories = Color(0xFFFF7A45);
}

class DreckText {
  static const title = TextStyle(
      fontSize: 16, fontWeight: FontWeight.w700, color: DreckColors.textDark);
  static const big = TextStyle(
      fontSize: 26, fontWeight: FontWeight.w800, color: DreckColors.textDark);
  static const value = TextStyle(
      fontSize: 18, fontWeight: FontWeight.w800, color: DreckColors.textDark);
  static const body = TextStyle(fontSize: 14, color: DreckColors.textDark);
  static const muted = TextStyle(fontSize: 12, color: DreckColors.textMuted);
}
