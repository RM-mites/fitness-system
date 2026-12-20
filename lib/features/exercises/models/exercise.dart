import '../exercise_styles.dart';

/// Difficulty levels in order (used to sort variations).
const List<String> kDifficultyLevels = ['beginner', 'intermediate', 'advanced'];

/// Splits a multi-line text into clean lines (removes "1." / "-" prefixes).
List<String> splitLines(String? text) {
  if (text == null) return [];
  return text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim().replaceFirst(RegExp(r'^(\d+[.)]|[-•*])\s*'), ''))
      .where((l) => l.isNotEmpty)
      .toList();
}

class MuscleGroup {
  final String id;
  final String name;

  const MuscleGroup({required this.id, required this.name});

  factory MuscleGroup.fromMap(Map<String, dynamic> map) => MuscleGroup(
    id: map['id'] as String,
    name: map['muscle_name'] as String,
  );
}

class Equipment {
  final String id;
  final String name;

  const Equipment({required this.id, required this.name});

  factory Equipment.fromMap(Map<String, dynamic> map) => Equipment(
    id: map['id'] as String,
    name: map['equipment_name'] as String,
  );
}

/// One difficulty version of a base exercise
/// (e.g. Pull-Up -> Assisted Pull-Up / Standard Pull-Up / Weighted Pull-Up).
/// Comes from the exercise_variations table.
class ExerciseVariation {
  final String id;
  final String name;
  final String difficulty; // beginner | intermediate | advanced
  final String? imageUrl;
  final String? videoUrl;
  final String? instructions;
  final int? sets;
  final String? reps; // e.g. "8-12" or "30-45"
  final String repsUnit; // reps | seconds | reps each leg ...
  final String? formTips;
  final String? commonMistakes;

  const ExerciseVariation({
    required this.id,
    required this.name,
    required this.difficulty,
    this.imageUrl,
    this.videoUrl,
    this.instructions,
    this.sets,
    this.reps,
    this.repsUnit = 'reps',
    this.formTips,
    this.commonMistakes,
  });

  int get rank => kDifficultyLevels.indexOf(difficulty);

  List<String> get steps => splitLines(instructions);
  List<String> get tips => splitLines(formTips);
  List<String> get mistakes => splitLines(commonMistakes);

  /// e.g. "3 sets × 8-12 reps" or "3 sets × 30-45 seconds".
  String? get prescription {
    final hasReps = reps != null && reps!.trim().isNotEmpty;
    if (sets == null && !hasReps) return null;
    final parts = <String>[
      if (sets != null) '$sets ${sets == 1 ? 'set' : 'sets'}',
      if (hasReps) '${reps!.trim()} $repsUnit',
    ];
    return parts.join(' × ');
  }

  factory ExerciseVariation.fromMap(Map<String, dynamic> map) =>
      ExerciseVariation(
        id: map['id'] as String,
        name: map['variation_name'] as String,
        difficulty: map['difficulty'] as String,
        imageUrl: map['image_url'] as String?,
        videoUrl: map['video_url'] as String?,
        instructions: map['instructions'] as String?,
        sets: (map['recommended_sets'] as num?)?.toInt(),
        reps: map['recommended_reps'] as String?,
        repsUnit: (map['reps_unit'] as String?) ?? 'reps',
        formTips: map['form_tips'] as String?,
        commonMistakes: map['common_mistakes'] as String?,
      );
}

class Exercise {
  final String id;
  final String name;
  final String? description;
  final String? instructions;

  /// Difficulty of the default variation (kept for older rows that have no
  /// variations yet).
  final String? difficulty;
  final String? imageUrl;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final List<String> equipment;

  /// Difficulty variations, sorted Beginner -> Advanced. Can be empty.
  final List<ExerciseVariation> variations;

  const Exercise({
    required this.id,
    required this.name,
    this.description,
    this.instructions,
    this.difficulty,
    this.imageUrl,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.equipment = const [],
    this.variations = const [],
  });

  String get muscleLabel =>
      primaryMuscles.isEmpty ? 'General' : primaryMuscles.join(', ');

  /// Available levels in order. Falls back to [difficulty] when the exercise
  /// has no variations.
  List<String> get difficulties {
    if (variations.isNotEmpty) return [for (final v in variations) v.difficulty];
    return difficulty == null ? const [] : [difficulty!];
  }

  bool hasDifficulty(String level) => difficulties.contains(level);

  ExerciseVariation? variationFor(String level) {
    for (final v in variations) {
      if (v.difficulty == level) return v;
    }
    return null;
  }

  /// "Beginner", or "Beginner–Advanced" when there are several levels.
  String get difficultyLabel {
    final d = difficulties;
    if (d.isEmpty) return '';
    if (d.length == 1) return capitalize(d.first);
    return '${capitalize(d.first)}–${capitalize(d.last)}';
  }

  String get subtitle => difficultyLabel.isEmpty
      ? muscleLabel
      : '$muscleLabel · $difficultyLabel';

  /// Builds an Exercise from a row selected with:
  /// exercises + exercise_muscles(muscle_role, muscle_groups(...))
  ///           + exercise_equipment(equipment(...))
  ///           + exercise_variations(...)
  factory Exercise.fromMap(Map<String, dynamic> map) {
    final primary = <String>[];
    final secondary = <String>[];
    for (final row in (map['exercise_muscles'] as List? ?? const [])) {
      final group = row['muscle_groups'];
      final name = group is Map ? group['muscle_name'] as String? : null;
      if (name == null) continue;
      if (row['muscle_role'] == 'primary') {
        primary.add(name);
      } else {
        secondary.add(name);
      }
    }

    final equipment = <String>[];
    for (final row in (map['exercise_equipment'] as List? ?? const [])) {
      final item = row['equipment'];
      final name = item is Map ? item['equipment_name'] as String? : null;
      if (name != null) equipment.add(name);
    }

    final variations = <ExerciseVariation>[
      for (final row in (map['exercise_variations'] as List? ?? const []))
        ExerciseVariation.fromMap(Map<String, dynamic>.from(row as Map)),
    ]..sort((a, b) => a.rank.compareTo(b.rank));

    return Exercise(
      id: map['id'] as String,
      name: map['exercise_name'] as String,
      description: map['description'] as String?,
      instructions: map['instructions'] as String?,
      difficulty: map['difficulty'] as String?,
      imageUrl: map['image_url'] as String?,
      primaryMuscles: primary,
      secondaryMuscles: secondary,
      equipment: equipment,
      variations: variations,
    );
  }
}