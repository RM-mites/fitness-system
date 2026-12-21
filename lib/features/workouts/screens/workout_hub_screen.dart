import 'package:flutter/material.dart';

import '../widgets/app_scrollbar.dart';
import 'active_workout_screen.dart';
import 'plan_editor_screen.dart';
import 'workout_history_screen.dart';
import 'workout_summary_screen.dart';

class WorkoutHubScreen extends StatefulWidget {
  const WorkoutHubScreen({super.key});

  @override
  State<WorkoutHubScreen> createState() => _WorkoutHubScreenState();
}

class _WorkoutHubScreenState extends State<WorkoutHubScreen> {
  final List<Map<String, dynamic>> _plans = [
    {
      'id': 'plan_1',
      'name': 'Arm Day',
      'exercises': [
        {'name': 'Bicep Curl', 'sets': 3, 'reps': 10, 'restSeconds': 60},
        {'name': 'Tricep Pushdown', 'sets': 3, 'reps': 12, 'restSeconds': 60},
        {'name': 'Hammer Curl', 'sets': 3, 'reps': 10, 'restSeconds': 45},
      ],
    },
    {
      'id': 'plan_2',
      'name': 'Leg Day',
      'exercises': [
        {'name': 'Squat', 'sets': 4, 'reps': 8, 'restSeconds': 90},
        {'name': 'Lunges', 'sets': 3, 'reps': 10, 'restSeconds': 60},
        {'name': 'Leg Press', 'sets': 3, 'reps': 12, 'restSeconds': 75},
      ],
    },
  ];

  final List<Map<String, dynamic>> _history = [
    {
      'id': 's_sample',
      'planName': 'Arm Day',
      'date': DateTime.now().subtract(const Duration(days: 2)),
      'startedAt': DateTime.now().subtract(const Duration(days: 2, minutes: 35, seconds: 45)),
      'endedAt': DateTime.now().subtract(const Duration(days: 2)),
      'durationSeconds': 2145,
      'status': 'completed',
      'completedExercises': 3,
      'completedSets': 9,
      'totalReps': 92,
      'volumeKg': 920.0,
      'volumeLb': 0.0,
      'exercises': [
        {
          'name': 'Bicep Curl',
          'sets': [
            {'weight': 10.0, 'reps': 10, 'unit': 'kg'},
            {'weight': 10.0, 'reps': 10, 'unit': 'kg'},
            {'weight': 10.0, 'reps': 8, 'unit': 'kg'},
          ],
        },
        {
          'name': 'Tricep Pushdown',
          'sets': [
            {'weight': 12.0, 'reps': 12, 'unit': 'kg'},
            {'weight': 12.0, 'reps': 12, 'unit': 'kg'},
            {'weight': 12.0, 'reps': 10, 'unit': 'kg'},
          ],
        },
        {
          'name': 'Hammer Curl',
          'sets': [
            {'weight': 8.0, 'reps': 10, 'unit': 'kg'},
            {'weight': 8.0, 'reps': 10, 'unit': 'kg'},
            {'weight': 8.0, 'reps': 10, 'unit': 'kg'},
          ],
        },
      ],
    },
  ];

  int _idCounter = 10;

  String _nextId(String prefix) {
    _idCounter++;
    return '${prefix}_$_idCounter';
  }

  Future<void> _createPlan() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const PlanEditorScreen(),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        result['id'] = _nextId('plan');
        _plans.add(result);
      });
    }
  }

  Future<void> _editPlan(int index) async {
    final plan = _plans[index];
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PlanEditorScreen(existingPlan: plan),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        result['id'] = plan['id'];
        _plans[index] = result;
      });
    }
  }

  void _deletePlan(int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Plan'),
          content: Text('Delete "${_plans[index]['name']}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _plans.removeAt(index);
                });
                Navigator.pop(context);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _startWorkout(Map<String, dynamic> plan) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ActiveWorkoutScreen(
          plan: plan,
          history: _history,
        ),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        result['id'] = _nextId('session');
        _history.insert(0, result);
      });

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => WorkoutSummaryScreen(session: result),
        ),
      );
    }
  }

  void _openHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WorkoutHistoryScreen(history: _history),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Workout Hub',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  TextButton.icon(
                    onPressed: _openHistory,
                    icon: const Icon(Icons.history),
                    label: const Text('History'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Create plans, start workouts, and track your progress.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _createPlan,
                  icon: const Icon(Icons.add),
                  label: const Text('Create Workout Plan'),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _plans.isEmpty
                    ? const Center(
                        child: Text('No workout plans yet. Create one to get started.'),
                      )
                    : AppScrollbar(
                        builder: (controller) {
                          return ListView.builder(
                            controller: controller,
                            primary: false,
                            padding: EdgeInsets.only(
                              bottom: 96 + MediaQuery.of(context).padding.bottom,
                            ),
                            itemCount: _plans.length,
                            itemBuilder: (context, index) {
                          final plan = _plans[index];
                          final exercises = plan['exercises'] as List;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            elevation: 2,
                            shadowColor: Colors.black26,
                            surfaceTintColor: Colors.transparent,
                            color: colorScheme.surfaceContainerLowest,
                            shape: cardShape,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          plan['name'] ?? 'Untitled Plan',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () => _editPlan(index),
                                        icon: const Icon(Icons.edit_outlined),
                                        tooltip: 'Edit',
                                      ),
                                      IconButton(
                                        onPressed: () => _deletePlan(index),
                                        icon: const Icon(Icons.delete_outline),
                                        tooltip: 'Delete',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text('${exercises.length} exercises'),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      for (final ex in exercises.take(3))
                                        Chip(
                                          label: Text(ex['name'] ?? ''),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      if (exercises.length > 3)
                                        Chip(
                                          label: Text('+${exercises.length - 3} more'),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _startWorkout(plan),
                                      icon: const Icon(Icons.play_arrow),
                                      label: const Text('Start Workout'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

