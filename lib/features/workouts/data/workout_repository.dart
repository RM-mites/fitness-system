import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/supabase_constants.dart';
import '../../exercises/models/exercise.dart';
import '../../exercises/services/exercise_service.dart';
import 'workout_session_exercise_matcher.dart';

abstract interface class WorkoutSetPersistence {
  Future<String> saveWorkoutSet({
    required String sessionExerciseId,
    required int setNumber,
    required double weight,
    required int repetitions,
    required String unit,
    String? setId,
  });

  Future<void> deleteWorkoutSet(String setId);

  Future<void> updateSessionExerciseTargetSets(
    String sessionExerciseId,
    int targetSets,
  );
}

class WorkoutRepository implements WorkoutSetPersistence {
  WorkoutRepository({SupabaseClient? client, ExerciseService? exerciseService})
    : _client = client ?? Supabase.instance.client,
      _exerciseService = exerciseService ?? ExerciseService();

  final SupabaseClient _client;
  final ExerciseService _exerciseService;

  String get userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Sign in before using workouts.');
    return id;
  }

  String get _userId {
    return userId;
  }

  Future<List<Map<String, dynamic>>> fetchPlans() async {
    final rows = await _client
        .from(SupabaseConstants.workoutPlans)
        .select('id, plan_name, description')
        .eq('user_id', _userId)
        .order('created_at', ascending: false);
    if (rows.isEmpty) return [];

    final planRows = rows.map((row) => Map<String, dynamic>.from(row)).toList();
    final planIds = planRows.map((row) => row['id'] as String).toList();
    final itemRows = await _client
        .from(SupabaseConstants.workoutPlanExercises)
        .select(
          'id, plan_id, exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .inFilter('plan_id', planIds)
        .order('exercise_order');
    return _buildPlans(planRows, itemRows);
  }

  Future<Map<String, dynamic>> _fetchPlan(String planId) async {
    final row = await _client
        .from(SupabaseConstants.workoutPlans)
        .select('id, plan_name, description')
        .eq('id', planId)
        .eq('user_id', _userId)
        .maybeSingle();
    if (row == null) throw StateError('Workout plan was not found.');

    final items = await _client
        .from(SupabaseConstants.workoutPlanExercises)
        .select(
          'id, plan_id, exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .eq('plan_id', planId)
        .order('exercise_order');
    final plans = await _buildPlans([Map<String, dynamic>.from(row)], items);
    return plans.single;
  }

  Future<List<Map<String, dynamic>>> _buildPlans(
    List<Map<String, dynamic>> planRows,
    List<dynamic> itemRows,
  ) async {
    final itemsByPlan = <String, List<Map<String, dynamic>>>{};
    final exerciseIds = <String>{};
    for (final raw in itemRows) {
      final item = Map<String, dynamic>.from(raw as Map);
      final planId = item['plan_id'] as String;
      itemsByPlan.putIfAbsent(planId, () => []).add(item);
      exerciseIds.add(item['exercise_id'] as String);
    }

    final exerciseById = {
      for (final exercise in await _exerciseService.fetchExercisesByIds(
        exerciseIds,
      ))
        exercise.id: exercise,
    };

    return [
      for (final plan in planRows)
        {
          'id': plan['id'],
          'name': plan['plan_name'],
          'description': plan['description'],
          'exercises': [
            for (final item in itemsByPlan[plan['id'] as String] ?? const [])
              _buildPlanExercise(item, exerciseById),
          ],
        },
    ];
  }

  Map<String, dynamic> _buildPlanExercise(
    Map<String, dynamic> row,
    Map<String, Exercise> exerciseById,
  ) {
    final exerciseId = row['exercise_id'] as String;
    final exercise = exerciseById[exerciseId];
    if (exercise == null) {
      throw StateError(
        'Exercise $exerciseId referenced by a workout plan could not be loaded.',
      );
    }
    final variationId = row['variation_id'] as String?;
    final variation = _variationFor(exercise, variationId);
    final repsValue = row['target_reps'] as num?;
    if (repsValue == null) {
      throw StateError(
        'This workout plan item has no repetition target. '
        'Duration-based exercises are not supported yet.',
      );
    }
    return {
      'id': row['id'],
      'exercise': exercise,
      'exerciseId': exercise.id,
      'variationId': variationId,
      'exerciseName': exercise.name,
      'variationName': variation?.name,
      'name': variation?.name ?? exercise.name,
      'imageUrl': exercise.imageUrl,
      'muscleLabel': exercise.muscleLabel,
      'sets': (row['target_sets'] as num?)?.toInt() ?? 3,
      'reps': repsValue.toInt(),
      'restSeconds': (row['rest_seconds'] as num?)?.toInt() ?? 60,
      'exerciseOrder': (row['exercise_order'] as num?)?.toInt() ?? 1,
    };
  }

  ExerciseVariation? _variationFor(Exercise exercise, String? variationId) {
    if (variationId == null) return null;
    for (final variation in exercise.variations) {
      if (variation.id == variationId) return variation;
    }
    throw StateError(
      'Variation $variationId for ${exercise.name} could not be loaded.',
    );
  }

  Future<Map<String, dynamic>> savePlan(Map<String, dynamic> plan) async {
    final name = (plan['name'] as String? ?? '').trim();
    if (name.isEmpty) throw ArgumentError.value(name, 'name');

    final exercises = List<Map<String, dynamic>>.from(
      plan['exercises'] as List? ?? const [],
    );
    if (exercises.isEmpty) {
      throw StateError('A workout plan must contain at least one exercise.');
    }
    for (final item in exercises) {
      if (item['exerciseId'] is! String) {
        throw StateError('A selected exercise is missing its library ID.');
      }
      if (item['sets'] is! int ||
          item['reps'] is! int ||
          item['restSeconds'] is! int) {
        throw StateError('A workout exercise has invalid plan settings.');
      }
    }

    final userId = _userId;
    final existingId = plan['id'] as String?;
    String? originalName;
    List<Map<String, dynamic>> originalItems = [];
    late final String planId;
    if (existingId == null) {
      final inserted = await _client
          .from(SupabaseConstants.workoutPlans)
          .insert({'user_id': userId, 'plan_name': name})
          .select('id')
          .single();
      planId = inserted['id'] as String;
    } else {
      final existing = await _client
          .from(SupabaseConstants.workoutPlans)
          .select('id, plan_name')
          .eq('id', existingId)
          .eq('user_id', userId)
          .maybeSingle();
      if (existing == null) throw StateError('Workout plan was not found.');
      originalName = existing['plan_name'] as String;

      final rows = await _client
          .from(SupabaseConstants.workoutPlanExercises)
          .select(
            'id, plan_id, exercise_id, variation_id, exercise_order, '
            'target_sets, target_reps, rest_seconds',
          )
          .eq('plan_id', existingId);
      originalItems = rows
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      final updated = await _client
          .from(SupabaseConstants.workoutPlans)
          .update({
            'plan_name': name,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', existingId)
          .eq('user_id', userId)
          .select('id')
          .maybeSingle();
      if (updated == null) throw StateError('Workout plan was not found.');
      planId = updated['id'] as String;
    }

    try {
      final currentRows = await _client
          .from(SupabaseConstants.workoutPlanExercises)
          .select('id')
          .eq('plan_id', planId);
      final currentIds = {for (final row in currentRows) row['id'] as String};
      final retainedIds = <String>{};

      for (var index = 0; index < exercises.length; index++) {
        final item = exercises[index];
        final itemId = item['id'] as String?;
        final values = {
          'plan_id': planId,
          'exercise_id': item['exerciseId'],
          'variation_id': item['variationId'],
          'exercise_order': index + 1,
          'target_sets': item['sets'],
          'target_reps': item['reps'],
          'rest_seconds': item['restSeconds'],
        };

        if (itemId != null && currentIds.contains(itemId)) {
          final updated = await _client
              .from(SupabaseConstants.workoutPlanExercises)
              .update(values)
              .eq('id', itemId)
              .eq('plan_id', planId)
              .select('id')
              .maybeSingle();
          if (updated == null) {
            throw StateError('A workout plan exercise could not be updated.');
          }
          retainedIds.add(itemId);
        } else {
          final inserted = await _client
              .from(SupabaseConstants.workoutPlanExercises)
              .insert(values)
              .select('id')
              .single();
          retainedIds.add(inserted['id'] as String);
        }
      }

      final removedIds = currentIds.difference(retainedIds).toList();
      if (removedIds.isNotEmpty) {
        await _client
            .from(SupabaseConstants.workoutPlanExercises)
            .delete()
            .eq('plan_id', planId)
            .inFilter('id', removedIds);
      }

      return await _fetchPlan(planId);
    } catch (error, stackTrace) {
      try {
        await _rollbackPlanSave(
          planId: planId,
          userId: userId,
          isNewPlan: existingId == null,
          originalName: originalName,
          originalItems: originalItems,
        );
      } catch (rollbackError) {
        throw StateError(
          'Workout plan save failed ($error), and rollback was incomplete '
          '($rollbackError). Reload the plan to see its current state.',
        );
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<void> _rollbackPlanSave({
    required String planId,
    required String userId,
    required bool isNewPlan,
    required String? originalName,
    required List<Map<String, dynamic>> originalItems,
  }) async {
    if (isNewPlan) {
      final deleted = await _client
          .from(SupabaseConstants.workoutPlans)
          .delete()
          .eq('id', planId)
          .eq('user_id', userId)
          .select('id')
          .maybeSingle();
      if (deleted == null) {
        throw StateError('The newly created partial plan was not removed.');
      }
      return;
    }

    final rollbackErrors = <Object>[];
    try {
      final currentRows = await _client
          .from(SupabaseConstants.workoutPlanExercises)
          .select('id')
          .eq('plan_id', planId);
      final originalIds = {
        for (final row in originalItems) row['id'] as String,
      };
      final addedIds = currentRows
          .map<String>((row) => row['id'] as String)
          .where((id) => !originalIds.contains(id))
          .toList();
      if (addedIds.isNotEmpty) {
        await _client
            .from(SupabaseConstants.workoutPlanExercises)
            .delete()
            .eq('plan_id', planId)
            .inFilter('id', addedIds);
      }
    } catch (error) {
      rollbackErrors.add(error);
    }

    if (originalItems.isNotEmpty) {
      try {
        await _client
            .from(SupabaseConstants.workoutPlanExercises)
            .upsert(originalItems, onConflict: 'id');
      } catch (error) {
        rollbackErrors.add(error);
      }
    }

    try {
      final restored = await _client
          .from(SupabaseConstants.workoutPlans)
          .update({
            'plan_name': originalName,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', planId)
          .eq('user_id', userId)
          .select('id')
          .maybeSingle();
      if (restored == null) {
        rollbackErrors.add(
          StateError('The workout plan name was not restored.'),
        );
      }
    } catch (error) {
      rollbackErrors.add(error);
    }

    if (rollbackErrors.isNotEmpty) {
      throw StateError(rollbackErrors.join('; '));
    }
  }

  Future<void> deletePlan(String planId) async {
    await _client
        .from(SupabaseConstants.workoutPlans)
        .delete()
        .eq('id', planId)
        .eq('user_id', _userId);
  }

  Future<Map<String, dynamic>> startOrResumeWorkoutSession(
    Map<String, dynamic> plan, {
    String? resumeSessionId,
  }) async {
    final planId = plan['id'] as String?;
    if (planId == null) {
      throw StateError('Save this workout plan before starting it.');
    }

    final activeRow = resumeSessionId == null
        ? await _client
              .from(SupabaseConstants.workoutSessions)
              .select('id')
              .eq('user_id', _userId)
              .eq('plan_id', planId)
              .eq('status', 'in_progress')
              .order('started_at', ascending: false)
              .limit(1)
              .maybeSingle()
        : await _client
              .from(SupabaseConstants.workoutSessions)
              .select('id')
              .eq('id', resumeSessionId)
              .eq('user_id', _userId)
              .eq('plan_id', planId)
              .eq('status', 'in_progress')
              .maybeSingle();
    if (resumeSessionId != null && activeRow == null) {
      throw StateError('The selected workout session is no longer active.');
    }

    late final String sessionId;
    final isNewSession = activeRow == null;
    if (activeRow != null) {
      sessionId = activeRow['id'] as String;
    } else {
      sessionId = _newUuid();
    }

    try {
      if (isNewSession) {
        await _client.from(SupabaseConstants.workoutSessions).insert({
          'id': sessionId,
          'user_id': _userId,
          'plan_id': planId,
          'started_at': DateTime.now().toUtc().toIso8601String(),
          'status': 'in_progress',
        });
      }
      await _ensureSessionExercises(sessionId, plan);
      final session = await _fetchActiveSession(sessionId);
      if (!_sessionHasValidExerciseSequence(session) ||
          (isNewSession && !_sessionMatchesPlan(session, plan))) {
        throw StateError(
          'Workout exercises could not be fully initialized. '
          'The session was not opened.',
        );
      }
      return session;
    } catch (error, stackTrace) {
      if (isNewSession) {
        try {
          final deleted = await _client
              .from(SupabaseConstants.workoutSessions)
              .delete()
              .eq('id', sessionId)
              .eq('user_id', _userId)
              .select('id')
              .maybeSingle();
          if (deleted == null) {
            final remaining = await _client
                .from(SupabaseConstants.workoutSessions)
                .select('id')
                .eq('id', sessionId)
                .eq('user_id', _userId)
                .maybeSingle();
            if (remaining != null) {
              throw StateError(
                'The incomplete workout session was not removed.',
              );
            }
          }
        } catch (cleanupError) {
          throw StateError(
            'Workout initialization failed ($error), and its incomplete '
            'session could not be removed ($cleanupError).',
          );
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<List<Map<String, dynamic>>> fetchInProgressSessions() async {
    final rows = await _client
        .from(SupabaseConstants.workoutSessions)
        .select('id, plan_id, started_at, status')
        .eq('user_id', _userId)
        .eq('status', 'in_progress')
        .order('started_at', ascending: false);
    if (rows.isEmpty) return [];

    final sessions = rows.map((row) => Map<String, dynamic>.from(row)).toList();
    final hydrated = await _hydrateActiveSessions(sessions);
    return hydrated
        .where(
          (session) =>
              session['planId'] is String &&
              _sessionHasValidExerciseSequence(session),
        )
        .toList();
  }

  Future<Map<String, dynamic>> _fetchActiveSession(String sessionId) async {
    final row = await _client
        .from(SupabaseConstants.workoutSessions)
        .select('id, plan_id, started_at, status')
        .eq('id', sessionId)
        .eq('user_id', _userId)
        .eq('status', 'in_progress')
        .maybeSingle();
    if (row == null) throw StateError('The active workout was not found.');
    final sessions = await _hydrateActiveSessions([
      Map<String, dynamic>.from(row),
    ]);
    return sessions.single;
  }

  Future<void> _ensureSessionExercises(
    String sessionId,
    Map<String, dynamic> plan,
  ) async {
    final planExercises = _orderedPlanExercises(plan);
    if (planExercises.isEmpty) {
      throw StateError('This workout plan has no exercises.');
    }

    final existingRows = await _client
        .from(SupabaseConstants.workoutSessionExercises)
        .select(
          'exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .eq('session_id', sessionId)
        .order('exercise_order');
    final existing = existingRows
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final existingOrders = existing
        .map((row) => (row['exercise_order'] as num).toInt())
        .toSet();

    final hasValidSequence = _databaseRowsHaveValidSequence(existing);
    if (hasValidSequence) {
      final matchesPlan = _databaseRowsMatchPlan(existing, planExercises);
      final matchesPlanPrefix = _databaseRowsMatchPlan(
        existing,
        planExercises.take(existing.length).toList(),
      );
      if (!matchesPlan &&
          (existing.length >= planExercises.length || !matchesPlanPrefix)) {
        return;
      }
    } else if (existing.isNotEmpty) {
      for (final row in existing) {
        final order = (row['exercise_order'] as num?)?.toInt();
        if (order == null ||
            order < 1 ||
            order > planExercises.length ||
            !_databaseRowMatchesPlanExercise(
              row,
              planExercises[order - 1],
              order,
            )) {
          throw StateError(
            'This unfinished workout does not match the current plan and '
            'cannot be repaired safely. Its saved progress was left unchanged.',
          );
        }
      }
    }

    final shouldRepair =
        !hasValidSequence || existing.length < planExercises.length;
    if (!shouldRepair) return;

    final missingRows = [
      for (var index = 0; index < planExercises.length; index++)
        if (!existingOrders.contains(index + 1))
          {
            'id': _stableUuid(
              'workout-session-exercise:$sessionId:${index + 1}',
            ),
            'session_id': sessionId,
            'exercise_id': planExercises[index]['exerciseId'],
            'variation_id': planExercises[index]['variationId'],
            'exercise_order': index + 1,
            'target_sets': planExercises[index]['sets'],
            'target_reps': planExercises[index]['reps'],
            'rest_seconds': planExercises[index]['restSeconds'],
          },
    ];
    if (missingRows.isNotEmpty) {
      await _client
          .from(SupabaseConstants.workoutSessionExercises)
          .upsert(missingRows, onConflict: 'id');
    }

    final restoredRows = await _client
        .from(SupabaseConstants.workoutSessionExercises)
        .select(
          'exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .eq('session_id', sessionId)
        .order('exercise_order');
    final restored = restoredRows
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    if (!_databaseRowsHaveValidSequence(restored) ||
        !_databaseRowsMatchPlan(restored, planExercises)) {
      throw StateError(
        'The workout session is still missing or mismatching plan exercises.',
      );
    }
  }

  bool _databaseRowsHaveValidSequence(List<Map<String, dynamic>> rows) {
    return WorkoutSessionExerciseMatcher.hasValidSequence(rows);
  }

  bool _databaseRowsMatchPlan(
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> planExercises,
  ) {
    final expected = [
      for (var index = 0; index < planExercises.length; index++)
        _expectedDatabaseExercise(planExercises[index], index),
    ];
    return WorkoutSessionExerciseMatcher.matchesByOrder(
      expected: expected,
      actual: rows,
    );
  }

  bool _databaseRowMatchesPlanExercise(
    Map<String, dynamic> row,
    Map<String, dynamic> planExercise,
    int order,
  ) => WorkoutSessionExerciseMatcher.matchesByOrder(
    expected: [_expectedDatabaseExercise(planExercise, order - 1)],
    actual: [row],
  );

  Map<String, dynamic> _expectedDatabaseExercise(
    Map<String, dynamic> planExercise,
    int index,
  ) => {
    'exercise_order':
        (planExercise['exerciseOrder'] as num?)?.toInt() ?? index + 1,
    'exercise_id': planExercise['exerciseId'],
    'variation_id': planExercise['variationId'],
  };

  List<Map<String, dynamic>> _orderedPlanExercises(Map<String, dynamic> plan) {
    final exercises = List<Map<String, dynamic>>.from(
      plan['exercises'] as List? ?? const [],
    );
    final byOrder = <int, Map<String, dynamic>>{};
    for (var index = 0; index < exercises.length; index++) {
      final exercise = exercises[index];
      final order = (exercise['exerciseOrder'] as num?)?.toInt() ?? index + 1;
      if (order < 1 || order > exercises.length || byOrder.containsKey(order)) {
        throw StateError(
          'The workout plan has missing or duplicate exercise order values.',
        );
      }
      byOrder[order] = exercise;
    }
    return [
      for (var order = 1; order <= exercises.length; order++)
        if (byOrder[order] != null) byOrder[order]!,
    ];
  }

  bool _sessionMatchesPlan(
    Map<String, dynamic> session,
    Map<String, dynamic> plan,
  ) {
    final planExercises = List<Map<String, dynamic>>.from(
      plan['exercises'] as List? ?? const [],
    );
    final exercises = List<Map<String, dynamic>>.from(
      session['exercises'] as List? ?? const [],
    );
    final expected = [
      for (var index = 0; index < planExercises.length; index++)
        _expectedDatabaseExercise(planExercises[index], index),
    ];
    final actual = [
      for (final exercise in exercises)
        {
          'exercise_order': exercise['exerciseOrder'],
          'exercise_id': exercise['exerciseId'],
          'variation_id': exercise['variationId'],
        },
    ];
    return WorkoutSessionExerciseMatcher.matchesByOrder(
      expected: expected,
      actual: actual,
    );
  }

  bool _sessionHasValidExerciseSequence(Map<String, dynamic> session) {
    final exercises = List<Map<String, dynamic>>.from(
      session['exercises'] as List? ?? const [],
    );
    if (exercises.isEmpty ||
        exercises.any((exercise) => exercise['sessionExerciseId'] is! String)) {
      return false;
    }
    final normalized = [
      for (final exercise in exercises)
        {
          'exercise_order': exercise['exerciseOrder'],
          'exercise_id': exercise['exerciseId'],
          'variation_id': exercise['variationId'],
        },
    ];
    return WorkoutSessionExerciseMatcher.hasValidSequence(normalized);
  }

  Future<List<Map<String, dynamic>>> _hydrateActiveSessions(
    List<Map<String, dynamic>> sessions,
  ) async {
    final sessionIds = sessions.map((row) => row['id'] as String).toList();
    final itemRows = await _client
        .from(SupabaseConstants.workoutSessionExercises)
        .select(
          'id, session_id, exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .inFilter('session_id', sessionIds)
        .order('exercise_order');
    final items = itemRows
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final itemIds = items.map((row) => row['id'] as String).toList();
    final setRows = itemIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from(SupabaseConstants.workoutSets)
              .select(
                'id, session_exercise_id, set_number, weight_kg, '
                'repetitions, completed_at',
              )
              .inFilter('session_exercise_id', itemIds)
              .order('set_number');
    final exerciseIds = items
        .map((row) => row['exercise_id'] as String)
        .toSet();
    final exercisesById = {
      for (final exercise in await _exerciseService.fetchExercisesByIds(
        exerciseIds,
      ))
        exercise.id: exercise,
    };

    final setsByItem = <String, List<Map<String, dynamic>>>{};
    for (final raw in setRows) {
      final row = Map<String, dynamic>.from(raw as Map);
      setsByItem
          .putIfAbsent(row['session_exercise_id'] as String, () => [])
          .add({
            'id': row['id'],
            'setNumber': (row['set_number'] as num).toInt(),
            'weightKg': (row['weight_kg'] as num).toDouble(),
            'repetitions': (row['repetitions'] as num?)?.toInt() ?? 0,
            'completedAt': row['completed_at'],
          });
    }

    final itemsBySession = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      itemsBySession
          .putIfAbsent(item['session_id'] as String, () => [])
          .add(item);
    }

    final planIds = sessions
        .map((row) => row['plan_id'] as String?)
        .whereType<String>()
        .toSet();
    final planNames = <String, String>{};
    if (planIds.isNotEmpty) {
      final planRows = await _client
          .from(SupabaseConstants.workoutPlans)
          .select('id, plan_name')
          .inFilter('id', planIds.toList());
      for (final row in planRows) {
        planNames[row['id'] as String] = row['plan_name'] as String;
      }
    }

    return [
      for (final session in sessions)
        {
          'id': session['id'],
          'planId': session['plan_id'],
          'planName':
              planNames[session['plan_id']] ??
              session['plan_name'] ??
              'Workout',
          'startedAt': _parseDate(session['started_at']),
          'status': session['status'],
          'exercises': [
            for (final item
                in itemsBySession[session['id'] as String] ?? const [])
              _buildActiveExercise(item, exercisesById, setsByItem),
          ],
        },
    ];
  }

  Map<String, dynamic> _buildActiveExercise(
    Map<String, dynamic> row,
    Map<String, Exercise> exercisesById,
    Map<String, List<Map<String, dynamic>>> setsByItem,
  ) {
    final exerciseId = row['exercise_id'] as String;
    final exercise = exercisesById[exerciseId];
    if (exercise == null) {
      throw StateError(
        'Exercise $exerciseId referenced by an active workout could not be loaded.',
      );
    }
    final variationId = row['variation_id'] as String?;
    final variation = _variationFor(exercise, variationId);
    final reps = (row['target_reps'] as num?)?.toInt();
    if (reps == null) {
      throw StateError(
        'This active workout has no repetition target. '
        'Duration-based exercises are not supported yet.',
      );
    }
    final itemId = row['id'] as String;
    return {
      'sessionExerciseId': itemId,
      'exerciseId': exerciseId,
      'variationId': variationId,
      'exerciseName': exercise.name,
      'variationName': variation?.name,
      'name': variation?.name ?? exercise.name,
      'exerciseOrder': (row['exercise_order'] as num).toInt(),
      'targetSets': (row['target_sets'] as num?)?.toInt() ?? 3,
      'targetReps': reps,
      'restSeconds': (row['rest_seconds'] as num?)?.toInt() ?? 60,
      'sets': setsByItem[itemId] ?? const [],
    };
  }

  @override
  Future<String> saveWorkoutSet({
    required String sessionExerciseId,
    required int setNumber,
    required double weight,
    required int repetitions,
    required String unit,
    String? setId,
  }) async {
    final id =
        setId ??
        workoutSetId(
          sessionExerciseId: sessionExerciseId,
          setNumber: setNumber,
        );
    final weightKg = unit == 'lb' ? weight / 2.20462262 : weight;
    final saved = await _client
        .from(SupabaseConstants.workoutSets)
        .upsert({
          'id': id,
          'session_exercise_id': sessionExerciseId,
          'set_number': setNumber,
          'weight_kg': weightKg,
          'repetitions': repetitions,
          'completed_at': DateTime.now().toUtc().toIso8601String(),
        }, onConflict: 'id')
        .select('id')
        .single();
    return saved['id'] as String;
  }

  static String workoutSetId({
    required String sessionExerciseId,
    required int setNumber,
  }) => _stableUuid('workout-set:$sessionExerciseId:$setNumber');

  @override
  Future<void> deleteWorkoutSet(String setId) async {
    await _client.from(SupabaseConstants.workoutSets).delete().eq('id', setId);
  }

  @override
  Future<void> updateSessionExerciseTargetSets(
    String sessionExerciseId,
    int targetSets,
  ) async {
    final row = await _client
        .from(SupabaseConstants.workoutSessionExercises)
        .update({'target_sets': targetSets})
        .eq('id', sessionExerciseId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('The active workout exercise could not be updated.');
    }
  }

  Future<void> finishWorkoutSession({
    required String sessionId,
    required String status,
    required DateTime completedAt,
  }) async {
    final row = await _client
        .from(SupabaseConstants.workoutSessions)
        .update({
          'status': status,
          'completed_at': completedAt.toUtc().toIso8601String(),
        })
        .eq('id', sessionId)
        .eq('user_id', _userId)
        .eq('status', 'in_progress')
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('The active workout could not be marked as finished.');
    }
  }

  Future<List<Map<String, dynamic>>> fetchHistory() async {
    final rows = await _client
        .from(SupabaseConstants.workoutSessions)
        .select('id, plan_id, started_at, completed_at, status')
        .eq('user_id', _userId)
        .order('started_at', ascending: false);
    if (rows.isEmpty) return [];

    final sessions = rows.map((row) => Map<String, dynamic>.from(row)).toList();
    final sessionIds = sessions.map((row) => row['id'] as String).toList();
    final sessionExerciseRows = await _client
        .from(SupabaseConstants.workoutSessionExercises)
        .select(
          'id, session_id, exercise_id, variation_id, exercise_order, '
          'target_sets, target_reps, rest_seconds',
        )
        .inFilter('session_id', sessionIds)
        .order('exercise_order');
    final items = sessionExerciseRows
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    final sessionExerciseIds = items.map((row) => row['id'] as String).toList();
    final setRows = sessionExerciseIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from(SupabaseConstants.workoutSets)
              .select(
                'id, session_exercise_id, set_number, weight_kg, repetitions, completed_at',
              )
              .inFilter('session_exercise_id', sessionExerciseIds)
              .order('set_number');

    final exerciseIds = items
        .map((row) => row['exercise_id'] as String)
        .toSet();
    final exerciseById = {
      for (final exercise in await _exerciseService.fetchExercisesByIds(
        exerciseIds,
      ))
        exercise.id: exercise,
    };
    final planIds = sessions
        .map((row) => row['plan_id'] as String?)
        .whereType<String>()
        .toSet();
    final planNames = <String, String>{};
    if (planIds.isNotEmpty) {
      final planRows = await _client
          .from(SupabaseConstants.workoutPlans)
          .select('id, plan_name')
          .inFilter('id', planIds.toList());
      for (final row in planRows) {
        planNames[row['id'] as String] = row['plan_name'] as String;
      }
    }

    final setsBySessionExercise = <String, List<Map<String, dynamic>>>{};
    for (final raw in setRows) {
      final row = Map<String, dynamic>.from(raw as Map);
      setsBySessionExercise
          .putIfAbsent(row['session_exercise_id'] as String, () => [])
          .add({
            'id': row['id'],
            'setNumber': (row['set_number'] as num).toInt(),
            'weight': (row['weight_kg'] as num).toDouble(),
            'reps': (row['repetitions'] as num?)?.toInt() ?? 0,
            'unit': 'kg',
          });
    }

    final itemsBySession = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      itemsBySession
          .putIfAbsent(item['session_id'] as String, () => [])
          .add(item);
    }

    final history = <Map<String, dynamic>>[];
    for (final session in sessions) {
      final startedAt = _parseDate(session['started_at']);
      final completedAt = session['completed_at'] == null
          ? null
          : _parseDate(session['completed_at']);
      final sessionExercises = <Map<String, dynamic>>[];
      var completedSets = 0;
      var totalReps = 0;
      var volumeKg = 0.0;

      for (final item in itemsBySession[session['id'] as String] ?? const []) {
        final exerciseId = item['exercise_id'] as String;
        final exercise = exerciseById[exerciseId];
        if (exercise == null) {
          throw StateError(
            'Exercise $exerciseId referenced by workout history could not be loaded.',
          );
        }
        final variationId = item['variation_id'] as String?;
        final variation = _variationFor(exercise, variationId);
        final sets = setsBySessionExercise[item['id'] as String] ?? const [];
        if (sets.isEmpty) continue;

        for (final set in sets) {
          completedSets++;
          totalReps += set['reps'] as int;
          volumeKg += (set['weight'] as double) * (set['reps'] as int);
        }
        sessionExercises.add({
          'exerciseId': exerciseId,
          'variationId': variationId,
          'exerciseName': exercise.name,
          'variationName': variation?.name,
          'name': variation?.name ?? exercise.name,
          'exerciseOrder': (item['exercise_order'] as num).toInt(),
          'sets': sets,
        });
      }

      final endedAt = completedAt ?? startedAt;
      final duration = endedAt.difference(startedAt).inSeconds;
      final planId = session['plan_id'] as String?;
      history.add({
        'id': session['id'],
        'planId': planId,
        'planName': planNames[planId] ?? 'Workout',
        'date': endedAt,
        'startedAt': startedAt,
        'endedAt': endedAt,
        'durationSeconds': duration < 0 ? 0 : duration,
        'status': session['status'],
        'exercises': sessionExercises,
        'completedExercises': sessionExercises.length,
        'completedSets': completedSets,
        'totalReps': totalReps,
        'volumeKg': volumeKg,
        'volumeLb': 0.0,
      });
    }
    return history;
  }

  Future<void> deleteSession(String sessionId) async {
    await _client
        .from(SupabaseConstants.workoutSessions)
        .delete()
        .eq('id', sessionId)
        .eq('user_id', _userId);
  }

  Future<void> clearHistory() async {
    await _client
        .from(SupabaseConstants.workoutSessions)
        .delete()
        .eq('user_id', _userId);
  }

  DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value;
    return DateTime.parse(value as String).toLocal();
  }

  static final Random _secureRandom = Random.secure();

  String _newUuid() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    return _formatUuid(
      bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join(),
    );
  }

  static String _stableUuid(String value) {
    final mask = (BigInt.one << 64) - BigInt.one;
    final prime = BigInt.parse('1099511628211');
    var first = BigInt.parse('14695981039346656037');
    var second = BigInt.parse('7809847782465536322');
    for (final byte in utf8.encode(value)) {
      first = ((first ^ BigInt.from(byte)) * prime) & mask;
      second = ((second ^ BigInt.from(byte ^ 0xA5)) * prime) & mask;
    }

    final hex =
        '${first.toRadixString(16).padLeft(16, '0')}'
        '${second.toRadixString(16).padLeft(16, '0')}';
    final chars = hex.split('');
    chars[12] = '8';
    chars[16] = ((int.parse(chars[16], radix: 16) & 0x3) | 0x8).toRadixString(
      16,
    );
    return _formatUuid(chars.join());
  }

  static String _formatUuid(String hex) =>
      '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20)}';
}
