/// Two-level hierarchy used by the Exercise Library navigation.
///
/// The main categories are always visible; the specific muscles of the
/// selected one appear in a section directly underneath them.
///
/// Specific muscle names must match `muscle_groups.muscle_name` in Supabase
/// (see update_muscle_categories.sql). An exercise belongs to a main category
/// when one of its PRIMARY muscles is the category itself or one of its
/// specific muscles, so no exercise is ever duplicated.
class ExerciseCategory {
  final String name;

  /// Label of the "show everything in this category" chip (e.g. All Arms).
  final String allLabel;

  /// Specific muscles. Empty = no subcategory section (e.g. Glutes).
  final List<String> subcategories;

  const ExerciseCategory(
    this.name, {
    required this.allLabel,
    this.subcategories = const [],
  });

  bool get hasSubcategories => subcategories.isNotEmpty;

  /// Every muscle_name that counts as part of this category.
  Set<String> get muscleNames => {name, ...subcategories};
}

const List<ExerciseCategory> kExerciseCategories = [
  ExerciseCategory(
    'Arms',
    allLabel: 'All Arms',
    subcategories: ['Biceps', 'Triceps', 'Forearms'],
  ),
  ExerciseCategory(
    'Shoulders',
    allLabel: 'All Shoulders',
    subcategories: ['Front Delts', 'Side Delts', 'Rear Delts'],
  ),
  ExerciseCategory(
    'Chest',
    allLabel: 'All Chest',
    subcategories: ['Upper Chest', 'Middle Chest', 'Lower Chest'],
  ),
  ExerciseCategory(
    'Back',
    allLabel: 'All Back',
    subcategories: ['Lats', 'Trapezius', 'Rhomboids', 'Lower Back'],
  ),
  ExerciseCategory(
    'Core',
    allLabel: 'All Core',
    subcategories: ['Abs', 'Obliques', 'Lower Abs'],
  ),
  ExerciseCategory('Glutes', allLabel: 'All Glutes'),
  ExerciseCategory(
    'Legs',
    allLabel: 'All Legs',
    subcategories: ['Quadriceps', 'Hamstrings', 'Calves'],
  ),
];

ExerciseCategory? categoryByName(String? name) {
  if (name == null) return null;
  for (final c in kExerciseCategories) {
    if (c.name == name) return c;
  }
  return null;
}

/// Finds the main category that a specific muscle belongs to
/// (e.g. "Biceps" -> Arms, "Glutes" -> Glutes).
ExerciseCategory? categoryOfMuscle(String muscle) {
  for (final c in kExerciseCategories) {
    if (c.muscleNames.contains(muscle)) return c;
  }
  return null;
}
