import 'package:fitness_system/features/exercises/models/exercise.dart';
import 'package:fitness_system/features/workouts/data/workout_repository.dart';
import 'package:fitness_system/features/workouts/data/workout_progress_store.dart';
import 'package:fitness_system/features/workouts/screens/active_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows suggested guidance for the selected workout variation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final exercise = _exerciseModel(equipment: ['Dumbbell']);
    const variations = [
      ('beginner-variation', 'Beginner', 'Start conservatively'),
      ('intermediate-variation', 'Intermediate', 'manageable load'),
      ('advanced-variation', 'Advanced', 'challenging load'),
    ];

    for (final (variationId, difficulty, guidance) in variations) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _workoutApp(
          plan: {
            'id': 'plan-id',
            'name': 'Strength Day',
            'exercises': [
              {'exercise': exercise},
            ],
          },
          session: _session(
            exercises: [
              _sessionExercise(
                id: 'session-exercise-1',
                name: 'Dumbbell Row',
                exerciseName: 'Dumbbell Row',
                exerciseId: exercise.id,
                variationId: variationId,
                order: 1,
                targetSets: 1,
                targetReps: 8,
                restSeconds: 30,
              ),
            ],
          ),
          persistence: _FakeWorkoutPersistence(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Suggested Starting Weight · $difficulty'),
        findsOneWidget,
      );
      expect(find.textContaining(guidance), findsOneWidget);
      expect(
        find.text('Choose a comfortable starting weight (kg or lb).'),
        findsOneWidget,
      );
    }

    final bodyweightExercise = _exerciseModel(
      name: 'Push-up',
      equipment: ['Bodyweight'],
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      _workoutApp(
        plan: {
          'id': 'plan-id',
          'name': 'Bodyweight Day',
          'exercises': [
            {'exercise': bodyweightExercise},
          ],
        },
        session: _session(
          exercises: [
            _sessionExercise(
              id: 'session-exercise-1',
              name: 'Push-up',
              exerciseName: 'Push-up',
              exerciseId: bodyweightExercise.id,
              variationId: 'advanced-variation',
              order: 1,
              targetSets: 1,
              targetReps: 8,
              restSeconds: 30,
            ),
          ],
        ),
        persistence: _FakeWorkoutPersistence(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Suggested Starting Weight · Advanced'), findsOneWidget);
    expect(
      find.text('Bodyweight — no additional weight needed.'),
      findsOneWidget,
    );
  });

  testWidgets('runs selected variations through the existing workout flow', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final persistence = _FakeWorkoutPersistence();
    final plan = {
      'id': 'plan-id',
      'name': 'Pull Day',
      'exercises': [
        {
          'name': 'Assisted Pull-up',
          'exerciseName': 'Pull-up',
          'variationName': 'Assisted Pull-up',
          'exerciseId': 'exercise-id',
          'variationId': 'variation-id',
          'exerciseOrder': 1,
          'sets': 2,
          'reps': 8,
          'restSeconds': 60,
        },
        {
          'name': 'Seated Row',
          'exerciseName': 'Seated Row',
          'exerciseId': 'second-exercise-id',
          'exerciseOrder': 2,
          'sets': 3,
          'reps': 10,
          'restSeconds': 45,
        },
      ],
    };
    final history = [
      {
        'status': 'completed',
        'date': DateTime(2026, 12, 21),
        'exercises': [
          {
            'name': 'Assisted Pull-up',
            'exerciseName': 'Pull-up',
            'exerciseId': 'exercise-id',
            'variationId': 'variation-id',
            'sets': [
              {'weight': 10.0, 'reps': 8, 'unit': 'kg'},
            ],
          },
        ],
      },
    ];

    final session = _session(
      exercises: [
        _sessionExercise(
          id: 'session-exercise-1',
          name: 'Assisted Pull-up',
          exerciseName: 'Pull-up',
          exerciseId: 'exercise-id',
          variationId: 'variation-id',
          order: 1,
          targetSets: 2,
          targetReps: 8,
          restSeconds: 60,
        ),
        _sessionExercise(
          id: 'session-exercise-2',
          name: 'Seated Row',
          exerciseName: 'Seated Row',
          exerciseId: 'second-exercise-id',
          order: 2,
          targetSets: 3,
          targetReps: 10,
          restSeconds: 45,
        ),
      ],
    );

    await tester.pumpWidget(
      _workoutApp(
        plan: plan,
        session: session,
        history: history,
        persistence: persistence,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Exercise 1 of 2'), findsOneWidget);
    expect(find.text('Assisted Pull-up'), findsOneWidget);
    expect(find.text('Target: 2 sets x 8 reps'), findsOneWidget);
    expect(find.text('Previous: 10 kg x 8 reps'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '22.5');
    final firstCheckbox = find.byType(Checkbox).first;
    await tester.ensureVisible(firstCheckbox);
    await tester.tap(firstCheckbox);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sets done: 1/5'), findsOneWidget);
    expect(persistence.savedSets, hasLength(1));
    expect(persistence.savedSets.values.single['weightKg'], 22.5);
    expect(persistence.savedSets.values.single['repetitions'], 8);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('1:00'), findsOneWidget);

    final addSetButton = find.text('Add Set');
    await tester.ensureVisible(addSetButton);
    await tester.tap(addSetButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sets done: 1/6'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'lb'));
    await tester.pumpAndSettle();
    expect(find.text('Weight (lb)'), findsWidgets);

    await tester.tap(find.text('Next Exercise'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise 2 of 2'), findsOneWidget);
    expect(find.text('Seated Row'), findsOneWidget);
    expect(find.text('0:45'), findsOneWidget);

    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Exercise 1 of 2'), findsOneWidget);
  });

  testWidgets('retries an unconfirmed set after reopening without duplicates', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final persistence = _FakeWorkoutPersistence()..failNextSave = true;
    final session = _session(
      exercises: [
        _sessionExercise(
          id: 'session-exercise-1',
          name: 'Pull-up',
          exerciseName: 'Pull-up',
          exerciseId: 'exercise-id',
          order: 1,
          targetSets: 1,
          targetReps: 8,
          restSeconds: 60,
        ),
      ],
    );
    const store = WorkoutProgressStore();
    final plan = {'id': 'plan-id', 'name': 'Pull Day'};

    await tester.pumpWidget(
      _workoutApp(
        plan: plan,
        session: session,
        persistence: persistence,
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No previous weight yet'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'lb'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '110');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(find.text('Not confirmed by Supabase'), findsOneWidget);
    final cached = await store.load('user-id', 'session-id');
    expect(cached?['exercises'][0]['sets'][0]['synced'], isFalse);
    expect(persistence.savedSets, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _workoutApp(
        plan: plan,
        session: session,
        persistence: persistence,
        store: store,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<Checkbox>(find.byType(Checkbox).first).value, isTrue);
    expect(find.text('Saved to Supabase'), findsOneWidget);
    expect(persistence.saveCalls, 2);
    expect(persistence.savedSets, hasLength(1));
    expect(
      persistence.savedSets.values.single['weightKg'],
      closeTo(110 / 2.20462262, 0.001),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final storedSet = persistence.savedSets.values.single;
    final resumedSession = _session(
      exercises: [
        _sessionExercise(
          id: 'session-exercise-1',
          name: 'Pull-up',
          exerciseName: 'Pull-up',
          exerciseId: 'exercise-id',
          order: 1,
          targetSets: 1,
          targetReps: 8,
          restSeconds: 60,
          sets: [
            {
              'id': storedSet['id'],
              'setNumber': 1,
              'weightKg': storedSet['weightKg'],
              'repetitions': storedSet['repetitions'],
            },
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      _workoutApp(
        plan: plan,
        session: resumedSession,
        persistence: persistence,
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    expect(persistence.saveCalls, 2);
    expect(persistence.savedSets, hasLength(1));
  });

  testWidgets('previous weight uses the latest completed matching variation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final exercise = _sessionExercise(
      id: 'session-exercise-1',
      name: 'Assisted Pull-up',
      exerciseName: 'Pull-up',
      exerciseId: 'exercise-id',
      variationId: 'assisted-id',
      order: 1,
      targetSets: 1,
      targetReps: 8,
      restSeconds: 30,
    );
    final session = _session(exercises: [exercise]);
    final history = [
      {
        'status': 'completed',
        'date': DateTime(2026, 12, 22),
        'exercises': [
          {
            'exerciseId': 'exercise-id',
            'variationId': 'standard-id',
            'sets': [
              {'weight': 80.0, 'reps': 8, 'unit': 'kg'},
            ],
          },
        ],
      },
      {
        'status': 'in_progress',
        'date': DateTime(2026, 12, 21),
        'exercises': [
          {
            'exerciseId': 'exercise-id',
            'variationId': 'assisted-id',
            'sets': [
              {'weight': 100.0, 'reps': 8, 'unit': 'kg'},
            ],
          },
        ],
      },
      {
        'status': 'completed',
        'date': DateTime(2026, 12, 20),
        'exercises': [
          {
            'exerciseId': 'exercise-id',
            'variationId': 'assisted-id',
            'sets': [
              {'weight': 0.0, 'reps': 8, 'unit': 'kg', 'setNumber': 1},
              {'weight': 52.0, 'reps': 8, 'unit': 'kg', 'setNumber': 2},
            ],
          },
        ],
      },
    ];

    await tester.pumpWidget(
      _workoutApp(
        plan: {'id': 'plan-id', 'name': 'Pull Day'},
        session: session,
        persistence: _FakeWorkoutPersistence(),
        history: history,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Previous: 52 kg x 8 reps'), findsOneWidget);
  });
}

Widget _workoutApp({
  required Map<String, dynamic> plan,
  required Map<String, dynamic> session,
  required WorkoutSetPersistence persistence,
  List<Map<String, dynamic>> history = const [],
  WorkoutProgressStore store = const WorkoutProgressStore(),
}) => MaterialApp(
  home: ActiveWorkoutScreen(
    plan: plan,
    history: history,
    session: session,
    userId: 'user-id',
    persistence: persistence,
    progressStore: store,
  ),
);

Map<String, dynamic> _session({
  required List<Map<String, dynamic>> exercises,
}) => {
  'id': 'session-id',
  'planId': 'plan-id',
  'planName': 'Pull Day',
  'startedAt': DateTime.now(),
  'status': 'in_progress',
  'exercises': exercises,
};

Map<String, dynamic> _sessionExercise({
  required String id,
  required String name,
  required String exerciseName,
  required String exerciseId,
  String? variationId,
  required int order,
  required int targetSets,
  required int targetReps,
  required int restSeconds,
  List<Map<String, dynamic>> sets = const [],
}) => {
  'sessionExerciseId': id,
  'name': name,
  'exerciseName': exerciseName,
  'exerciseId': exerciseId,
  'variationId': variationId,
  'exerciseOrder': order,
  'targetSets': targetSets,
  'targetReps': targetReps,
  'restSeconds': restSeconds,
  'sets': sets,
};

Exercise _exerciseModel({
  String name = 'Dumbbell Row',
  required List<String> equipment,
}) => Exercise(
  id: 'exercise-id',
  name: name,
  equipment: equipment,
  variations: const [
    ExerciseVariation(
      id: 'beginner-variation',
      name: 'Beginner',
      difficulty: 'beginner',
    ),
    ExerciseVariation(
      id: 'intermediate-variation',
      name: 'Intermediate',
      difficulty: 'intermediate',
    ),
    ExerciseVariation(
      id: 'advanced-variation',
      name: 'Advanced',
      difficulty: 'advanced',
    ),
  ],
);

class _FakeWorkoutPersistence implements WorkoutSetPersistence {
  final Map<String, Map<String, dynamic>> savedSets = {};
  int saveCalls = 0;
  bool failNextSave = false;

  @override
  Future<String> saveWorkoutSet({
    required String sessionExerciseId,
    required int setNumber,
    required double weight,
    required int repetitions,
    required String unit,
    String? setId,
  }) async {
    saveCalls++;
    if (failNextSave) {
      failNextSave = false;
      throw StateError('network unavailable');
    }
    final id =
        setId ??
        WorkoutRepository.workoutSetId(
          sessionExerciseId: sessionExerciseId,
          setNumber: setNumber,
        );
    savedSets[id] = {
      'id': id,
      'sessionExerciseId': sessionExerciseId,
      'setNumber': setNumber,
      'weightKg': unit == 'lb' ? weight / 2.20462262 : weight,
      'repetitions': repetitions,
    };
    return id;
  }

  @override
  Future<void> deleteWorkoutSet(String setId) async {
    savedSets.remove(setId);
  }

  @override
  Future<void> updateSessionExerciseTargetSets(
    String sessionExerciseId,
    int targetSets,
  ) async {}
}
