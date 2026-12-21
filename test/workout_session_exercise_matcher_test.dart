import 'package:fitness_system/features/workouts/data/workout_session_exercise_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('matches a one-exercise plan with a nullable variation', () {
    final exercise = _row(order: 1, exerciseId: 'squat');

    expect(
      WorkoutSessionExerciseMatcher.matchesByOrder(
        expected: [exercise],
        actual: [exercise],
      ),
      isTrue,
    );
    expect(WorkoutSessionExerciseMatcher.hasValidSequence([exercise]), isTrue);
  });

  test('matches two exercises with different variations', () {
    final expected = [
      _row(order: 1, exerciseId: 'curl', variationId: 'beginner'),
      _row(order: 2, exerciseId: 'press', variationId: 'advanced'),
    ];

    expect(
      WorkoutSessionExerciseMatcher.matchesByOrder(
        expected: expected,
        actual: expected.reversed.toList(),
      ),
      isTrue,
    );
  });

  test('matches three or more exercises independently of query order', () {
    final expected = [
      _row(order: 1, exerciseId: 'squat'),
      _row(order: 2, exerciseId: 'row', variationId: 'standard'),
      _row(order: 3, exerciseId: 'press'),
      _row(order: 4, exerciseId: 'hinge', variationId: 'advanced'),
    ];

    expect(
      WorkoutSessionExerciseMatcher.matchesByOrder(
        expected: expected,
        actual: [expected[2], expected[0], expected[3], expected[1]],
      ),
      isTrue,
    );
  });

  test('rejects missing and duplicate exercise orders', () {
    final expected = [
      _row(order: 1, exerciseId: 'first'),
      _row(order: 2, exerciseId: 'second'),
    ];

    expect(
      WorkoutSessionExerciseMatcher.matchesByOrder(
        expected: expected,
        actual: [expected.first],
      ),
      isFalse,
    );
    expect(
      WorkoutSessionExerciseMatcher.hasValidSequence([
        expected.first,
        _row(order: 1, exerciseId: 'second'),
      ]),
      isFalse,
    );
    expect(
      WorkoutSessionExerciseMatcher.matchesByOrder(
        expected: expected,
        actual: [
          _row(order: 1, exerciseId: 'wrong-exercise'),
          expected.last,
        ],
      ),
      isFalse,
    );
  });
}

Map<String, dynamic> _row({
  required int order,
  required String exerciseId,
  String? variationId,
}) => {
  'exercise_order': order,
  'exercise_id': exerciseId,
  'variation_id': variationId,
};
