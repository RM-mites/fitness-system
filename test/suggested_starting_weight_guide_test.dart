import 'package:fitness_system/features/exercises/models/exercise.dart';
import 'package:fitness_system/features/exercises/widgets/suggested_starting_weight_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('difficulty changes update the suggested guidance', (
    tester,
  ) async {
    final exercise = _exercise(name: 'Dumbbell Row', equipment: ['Dumbbell']);
    tester.view.physicalSize = const Size(400, 738);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(exercise, 'beginner'));
    expect(find.textContaining('Beginner'), findsOneWidget);
    expect(
      find.text('Choose a comfortable starting weight (kg or lb).'),
      findsOneWidget,
    );

    await tester.pumpWidget(_app(exercise, 'intermediate'));
    expect(find.textContaining('Intermediate'), findsOneWidget);
    expect(
      find.text(
        'Choose a manageable load that leaves 2–3 controlled reps in reserve.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(_app(exercise, 'advanced'));
    expect(find.textContaining('Advanced'), findsOneWidget);
    expect(
      find.text('Choose a challenging load while maintaining proper form.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('bodyweight exercises do not suggest additional weight', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_exercise(name: 'Push-up', equipment: ['Bodyweight']), 'beginner'),
    );

    expect(
      find.text('Bodyweight — no additional weight needed.'),
      findsOneWidget,
    );
    expect(
      find.text('Focus on controlled technique and a comfortable range.'),
      findsOneWidget,
    );
  });

  testWidgets('unknown weighted exercises use the safe fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_exercise(name: 'Cable Fly', equipment: ['Cable Machine']), null),
    );

    expect(
      find.text('Choose a comfortable starting weight (kg or lb).'),
      findsOneWidget,
    );
  });
}

Widget _app(Exercise exercise, String? difficulty) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: SuggestedStartingWeightGuide(
        exercise: exercise,
        difficulty: difficulty,
      ),
    ),
  ),
);

Exercise _exercise({required String name, required List<String> equipment}) =>
    Exercise(
      id: 'exercise-id',
      name: name,
      equipment: equipment,
      difficulty: 'beginner',
    );
