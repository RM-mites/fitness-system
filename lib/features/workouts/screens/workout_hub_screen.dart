import 'package:flutter/material.dart';

import '../data/workout_progress_store.dart';
import '../data/workout_repository.dart';
import '../data/workout_session_exercise_matcher.dart';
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
  final _repository = WorkoutRepository();
  final _progressStore = const WorkoutProgressStore();
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _history = [];
  List<Map<String, dynamic>> _activeSessions = [];
  Map<String, Map<String, dynamic>> _cachedProgressById = {};
  final Set<String> _startingPlanIds = {};
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final errors = <String>[];
    var plans = <Map<String, dynamic>>[];
    var history = <Map<String, dynamic>>[];
    var activeSessions = <Map<String, dynamic>>[];
    var activeSessionsConfirmed = false;
    List<Map<String, dynamic>> cachedProgress = [];
    var activeById = <String, Map<String, dynamic>>{};
    final cachedById = <String, Map<String, dynamic>>{};

    try {
      try {
        cachedProgress = await _progressStore.loadAll(_repository.userId);
      } catch (error) {
        errors.add('Local recovery data could not be loaded: $error');
      }
      try {
        plans = await _repository.fetchPlans();
      } catch (error) {
        errors.add('Workout plans could not be loaded: $error');
      }
      try {
        history = await _repository.fetchHistory();
      } catch (error) {
        errors.add('Workout history could not be loaded: $error');
      }
      try {
        activeSessions = await _repository.fetchInProgressSessions();
        activeSessionsConfirmed = true;
      } catch (error) {
        errors.add('Active workouts could not be loaded: $error');
      }

      activeById = {
        for (final session in activeSessions) session['id'] as String: session,
      };
      for (final progress in cachedProgress) {
        final session = Map<String, dynamic>.from(
          progress['session'] as Map? ?? const {},
        );
        if (session['id'] is String &&
            session['planId'] is String &&
            session['status'] == 'in_progress' &&
            _hasValidExerciseSequence(session) &&
            (!activeSessionsConfirmed ||
                activeById.containsKey(session['id']))) {
          cachedById[session['id'] as String] = progress;
          activeById.putIfAbsent(session['id'] as String, () => session);
        }
      }
    } catch (error) {
      errors.add('Workout data could not be prepared: $error');
    } finally {
      if (mounted) {
        setState(() {
          _plans = plans;
          _history = history;
          _cachedProgressById = cachedById;
          _activeSessions = activeById.values.toList()
            ..sort((a, b) {
              final aStart = a['startedAt'];
              final bStart = b['startedAt'];
              final aDate = aStart is DateTime
                  ? aStart
                  : DateTime.tryParse('$aStart') ??
                        DateTime.fromMillisecondsSinceEpoch(0);
              final bDate = bStart is DateTime
                  ? bStart
                  : DateTime.tryParse('$bStart') ??
                        DateTime.fromMillisecondsSinceEpoch(0);
              return bDate.compareTo(aDate);
            });
          _loadError = errors.isEmpty ? null : errors.join('\n');
          _loading = false;
        });
      }
    }
  }

  bool _hasValidExerciseSequence(Map<String, dynamic> session) {
    final exercises = List<Map<String, dynamic>>.from(
      session['exercises'] as List? ?? const [],
    );
    if (exercises.isEmpty) return false;
    if (exercises.any((exercise) => exercise['sessionExerciseId'] is! String)) {
      return false;
    }
    return WorkoutSessionExerciseMatcher.hasValidSequence([
      for (final exercise in exercises)
        {
          'exercise_order': exercise['exerciseOrder'],
          'exercise_id': exercise['exerciseId'],
          'variation_id': exercise['variationId'],
        },
    ]);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  Future<void> _createPlan() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PlanEditorScreen()),
    );

    if (result != null && result is Map<String, dynamic>) {
      try {
        final saved = await _repository.savePlan(result);
        if (mounted) setState(() => _plans.insert(0, saved));
      } catch (error) {
        if (mounted) {
          _showError('Could not save workout plan: $error');
          await _load();
        }
      }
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
      try {
        final saved = await _repository.savePlan(result);
        if (mounted) {
          setState(() {
            _plans[index] = saved;
          });
        }
      } catch (error) {
        if (mounted) {
          _showError('Could not update workout plan: $error');
          await _load();
        }
      }
    }
  }

  Future<void> _deletePlan(int index) async {
    final plan = _plans[index];
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Plan'),
          content: Text('Delete "${plan['name']}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (shouldDelete != true) return;

    try {
      await _repository.deletePlan(plan['id'] as String);
      if (mounted) {
        setState(() => _plans.removeWhere((item) => item['id'] == plan['id']));
      }
    } catch (error) {
      if (mounted) _showError('Could not delete workout plan: $error');
    }
  }

  Future<void> _startWorkout(Map<String, dynamic> plan) async {
    final planId = plan['id'] as String;
    if (_startingPlanIds.contains(planId)) return;
    setState(() => _startingPlanIds.add(planId));
    try {
      final session = await _repository.startOrResumeWorkoutSession(plan);
      try {
        final sessionId = session['id'] as String;
        final cached = await _progressStore.load(_repository.userId, sessionId);
        if (cached == null) {
          await _progressStore.save(
            _repository.userId,
            sessionId,
            _initialProgress(session),
          );
        } else if (mounted) {
          setState(() => _cachedProgressById[sessionId] = cached);
        }
      } catch (error) {
        if (mounted) {
          _showError(
            'Workout started in Supabase, but local recovery could not be initialized: $error',
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _activeSessions = [
          session,
          ..._activeSessions.where((item) => item['id'] != session['id']),
        ];
      });
      await _openWorkout(plan, session);
    } catch (error) {
      if (mounted) {
        _showError('Could not start workout: $error');
        await _load();
      }
    } finally {
      if (mounted) setState(() => _startingPlanIds.remove(planId));
    }
  }

  Map<String, dynamic> _initialProgress(Map<String, dynamic> session) => {
    'session': session,
    'currentExerciseIndex': 0,
    'useKg': true,
    'exercises': [
      for (final exercise in session['exercises'] as List? ?? const [])
        {
          'sessionExerciseId': exercise['sessionExerciseId'],
          'targetSets': exercise['targetSets'],
          'targetSetsSynced': true,
          'sets': [
            for (final set in exercise['sets'] as List? ?? const [])
              {
                'id': set['id'],
                'setNumber': set['setNumber'],
                'weight': set['weightKg'],
                'repetitions': set['repetitions'],
                'unit': 'kg',
                'synced': true,
                'deletePending': false,
              },
          ],
        },
    ],
  };

  Future<void> _resumeWorkout(Map<String, dynamic> session) async {
    final planId = session['planId'] as String?;
    if (planId == null) {
      _showError('This workout is no longer linked to a workout plan.');
      return;
    }
    final planIndex = _plans.indexWhere((item) => item['id'] == planId);
    if (planIndex < 0) {
      _showError('The workout plan for this session could not be loaded.');
      return;
    }
    if (_startingPlanIds.contains(planId)) return;

    final plan = _plans[planIndex];
    setState(() => _startingPlanIds.add(planId));
    try {
      final restored = await _repository.startOrResumeWorkoutSession(
        plan,
        resumeSessionId: session['id'] as String,
      );
      if (!mounted) return;
      setState(() {
        _activeSessions = [
          restored,
          ..._activeSessions.where((item) => item['id'] != restored['id']),
        ];
      });
      await _openWorkout(plan, restored);
    } catch (error) {
      if (mounted) {
        _showError('Could not resume workout: $error');
        await _load();
      }
    } finally {
      if (mounted) setState(() => _startingPlanIds.remove(planId));
    }
  }

  Future<void> _openWorkout(
    Map<String, dynamic> plan,
    Map<String, dynamic> session,
  ) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ActiveWorkoutScreen(
          plan: plan,
          history: _history,
          session: session,
          userId: _repository.userId,
          persistence: _repository,
          progressStore: _progressStore,
        ),
      ),
    );
    if (result == null) {
      await _load();
      return;
    }
    if (result is Map<String, dynamic>) {
      final sessionId = result['sessionId'] as String;
      var finishConfirmed = false;
      try {
        await _repository.finishWorkoutSession(
          sessionId: sessionId,
          status: result['status'] as String? ?? 'completed',
          completedAt: result['endedAt'] as DateTime,
        );
        finishConfirmed = true;
      } catch (error) {
        if (mounted) {
          _showError(
            'Workout sets are saved, but the session could not be marked finished: $error',
          );
        }
      }
      if (!finishConfirmed) {
        result['status'] = 'in_progress';
      }
      if (finishConfirmed) {
        if (mounted) {
          setState(() {
            _activeSessions.removeWhere((item) => item['id'] == sessionId);
            _cachedProgressById.remove(sessionId);
          });
        }
        try {
          await _progressStore.remove(_repository.userId, sessionId);
        } catch (error) {
          if (mounted) {
            _showError(
              'Finished workout recovery data could not be cleared: $error',
            );
          }
        }
        try {
          final history = await _repository.fetchHistory();
          if (mounted) setState(() => _history = history);
        } catch (error) {
          if (mounted) {
            _showError('Workout history could not be refreshed: $error');
          }
        }
      } else if (mounted) {
        await _load();
      }

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => WorkoutSummaryScreen(session: result),
        ),
      );
    }
  }

  Future<void> _openHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            WorkoutHistoryScreen(history: _history, repository: _repository),
      ),
    );
    await _load();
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
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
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
              if (_loadError != null) ...[
                Text(_loadError!, style: TextStyle(color: colorScheme.error)),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _load,
                    child: const Text('Retry loading'),
                  ),
                ),
              ],
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _plans.isEmpty && _activeSessions.isEmpty
                    ? const Center(
                        child: Text(
                          'No workout plans yet. Create one to get started.',
                        ),
                      )
                    : AppScrollbar(
                        builder: (controller) {
                          return ListView.builder(
                            controller: controller,
                            primary: false,
                            padding: EdgeInsets.only(
                              bottom:
                                  96 + MediaQuery.of(context).padding.bottom,
                            ),
                            itemCount: _activeSessions.length + _plans.length,
                            itemBuilder: (context, index) {
                              if (index < _activeSessions.length) {
                                final session = _activeSessions[index];
                                final cachedExercises =
                                    _cachedProgressById[session['id']]?['exercises']
                                        as List?;
                                final exercises =
                                    cachedExercises ??
                                    (session['exercises'] as List? ?? const []);
                                final completedSets = exercises.fold<int>(
                                  0,
                                  (total, exercise) =>
                                      total +
                                      ((exercise['sets'] as List? ?? const [])
                                          .length),
                                );
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  color: colorScheme.surfaceContainerLowest,
                                  shape: cardShape,
                                  child: ListTile(
                                    title: Text(
                                      'Continue ${session['planName'] ?? 'Workout'}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '$completedSets completed sets',
                                    ),
                                    trailing: FilledButton.tonal(
                                      onPressed: () => _resumeWorkout(session),
                                      child: const Text('Resume'),
                                    ),
                                  ),
                                );
                              }
                              final planIndex = index - _activeSessions.length;
                              final plan = _plans[planIndex];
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              plan['name'] ?? 'Untitled Plan',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                _editPlan(planIndex),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                            ),
                                            tooltip: 'Edit',
                                          ),
                                          IconButton(
                                            onPressed: () =>
                                                _deletePlan(planIndex),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                            ),
                                            tooltip: 'Delete',
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text('${exercises.length} exercises'),
                                      if (exercises.isEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          'This plan is incomplete. Edit it to add exercises or delete it.',
                                          style: TextStyle(
                                            color: colorScheme.error,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final ex in exercises.take(3))
                                            Chip(
                                              label: Text(ex['name'] ?? ''),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                          if (exercises.length > 3)
                                            Chip(
                                              label: Text(
                                                '+${exercises.length - 3} more',
                                              ),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton.icon(
                                          onPressed:
                                              exercises.isEmpty ||
                                                  _startingPlanIds.contains(
                                                    plan['id'],
                                                  )
                                              ? null
                                              : () => _startWorkout(plan),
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
