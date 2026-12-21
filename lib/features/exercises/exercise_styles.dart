import 'package:flutter/material.dart';

// Shared look for the Exercises feature (matches the light "Exercise Library"
// mockup, with the same purple accent used in the auth screens).
const kExAccent = Color(0xFF6C63FF);
const kExInk = Color(0xFF1B1B2F);
const kExMuted = Color(0xFF8A8AA3);
const kExSurface = Color(0xFFF5F5FA);
const kExBorder = Color(0xFFE6E6F0);
const kExFav = Color(0xFFFF4D6D);

String capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

Color difficultyColor(String? difficulty) {
  switch (difficulty) {
    case 'beginner':
      return const Color(0xFF2BB673);
    case 'intermediate':
      return const Color(0xFFF5A623);
    case 'advanced':
      return const Color(0xFFE5484D);
    default:
      return kExMuted;
  }
}