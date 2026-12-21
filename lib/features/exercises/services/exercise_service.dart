import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../models/exercise.dart';

class ExerciseService {
  final SupabaseClient _client = Supabase.instance.client;

  String get _userId => _client.auth.currentUser!.id;

  // exercises + their muscles (with role) + equipment + difficulty variations,
  // in one query.
  static const String _exerciseSelect =
      'id, exercise_name, description, instructions, difficulty, image_url, '
      'exercise_muscles(muscle_role, muscle_groups(id, muscle_name)), '
      'exercise_equipment(equipment(id, equipment_name)), '
      'exercise_variations(id, variation_name, difficulty, image_url, video_url, '
      'instructions, recommended_sets, recommended_reps, reps_unit, '
      'form_tips, common_mistakes)';

  Future<List<Exercise>> fetchExercises() async {
    final data = await _client
        .from(SupabaseConstants.exercises)
        .select(_exerciseSelect)
        .eq('is_active', true)
        .order('exercise_name');
    return data.map<Exercise>((row) => Exercise.fromMap(row)).toList();
  }

  Future<List<Exercise>> fetchExercisesByIds(Iterable<String> ids) async {
    final exerciseIds = ids.toSet().toList();
    if (exerciseIds.isEmpty) return [];

    final data = await _client
        .from(SupabaseConstants.exercises)
        .select(_exerciseSelect)
        .inFilter('id', exerciseIds)
        .order('exercise_name');
    return data.map<Exercise>((row) => Exercise.fromMap(row)).toList();
  }

  Future<List<MuscleGroup>> fetchMuscleGroups() async {
    final data = await _client
        .from(SupabaseConstants.muscleGroups)
        .select('id, muscle_name')
        .order('muscle_name');
    return data.map<MuscleGroup>((row) => MuscleGroup.fromMap(row)).toList();
  }

  Future<List<Equipment>> fetchEquipment() async {
    final data = await _client
        .from(SupabaseConstants.equipment)
        .select('id, equipment_name')
        .order('equipment_name');
    return data.map<Equipment>((row) => Equipment.fromMap(row)).toList();
  }

  // ---------- Favorites ----------

  Future<Set<String>> fetchFavoriteIds() async {
    final data = await _client
        .from(SupabaseConstants.exerciseFavorites)
        .select('exercise_id')
        .eq('user_id', _userId);
    return data.map<String>((row) => row['exercise_id'] as String).toSet();
  }

  Future<bool> isFavorite(String exerciseId) async {
    final row = await _client
        .from(SupabaseConstants.exerciseFavorites)
        .select('exercise_id')
        .match({'user_id': _userId, 'exercise_id': exerciseId})
        .maybeSingle();
    return row != null;
  }

  Future<void> addFavorite(String exerciseId) async {
    await _client.from(SupabaseConstants.exerciseFavorites).insert({
      'user_id': _userId,
      'exercise_id': exerciseId,
    });
  }

  Future<void> removeFavorite(String exerciseId) async {
    await _client.from(SupabaseConstants.exerciseFavorites).delete().match({
      'user_id': _userId,
      'exercise_id': exerciseId,
    });
  }

  // ---------- Alternatives ----------

  Future<List<Exercise>> fetchAlternatives(String exerciseId) async {
    final links = await _client
        .from(SupabaseConstants.exerciseAlternatives)
        .select('alternative_exercise_id')
        .eq('exercise_id', exerciseId);

    final ids = links
        .map<String>((row) => row['alternative_exercise_id'] as String)
        .toList();
    if (ids.isEmpty) return [];

    final data = await _client
        .from(SupabaseConstants.exercises)
        .select(_exerciseSelect)
        .inFilter('id', ids)
        .eq('is_active', true)
        .order('exercise_name');
    return data.map<Exercise>((row) => Exercise.fromMap(row)).toList();
  }
}
