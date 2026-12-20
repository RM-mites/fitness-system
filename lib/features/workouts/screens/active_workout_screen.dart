import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/app_scrollbar.dart';
import '../widgets/rest_timer.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final Map<String, dynamic> plan;
  final List<Map<String, dynamic>> history;

  const ActiveWorkoutScreen({
    super.key,
    required this.plan,
    required this.history,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late final DateTime _startedAt;
  late final List<Map<String, dynamic>> _exercises;
  int _exerciseIndex = 0;
  bool _useKg = true;
  Timer? _expiryTimer;
  DateTime? _expiryAt;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _startedAt = DateTime.now();
    final planExercises = (widget.plan['exercises'] as List? ?? []);
    _exercises = planExercises.map((item) {
      final ex = Map<String, dynamic>.from(item as Map);
      final targetSets = (ex['sets'] as int?) ?? 3;
      final targetReps = (ex['reps'] as int?) ?? 10;
      return {
        'name': ex['name'] ?? 'Exercise',
        'targetSets': targetSets,
        'targetReps': targetReps,
        'restSeconds': (ex['restSeconds'] as int?) ?? 60,
        'sets': List.generate(targetSets, (index) {
          return {
            'weightController': TextEditingController(),
            'repsController': TextEditingController(text: '$targetReps'),
            'done': false,
          };
        }),
      };
    }).toList();
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    for (final ex in _exercises) {
      for (final set in (ex['sets'] as List)) {
        final map = set as Map<String, dynamic>;
        (map['weightController'] as TextEditingController).dispose();
        (map['repsController'] as TextEditingController).dispose();
      }
    }
    super.dispose();
  }

  double _toKg(double value, bool fromKg) {
    if (fromKg) return value;
    return value / 2.20462262;
  }

  double _fromKg(double kgValue, bool toKg) {
    if (toKg) return kgValue;
    return kgValue * 2.20462262;
  }

  String _formatWeight(double value, bool isKg) {
    if (isKg) {
      if (value == value.roundToDouble()) return value.toStringAsFixed(0);
      return value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
    }
    return value.toStringAsFixed(3);
  }

  void _toggleUnit(bool useKg) {
    if (useKg == _useKg) return;
    for (final ex in _exercises) {
      for (final set in (ex['sets'] as List)) {
        final map = set as Map<String, dynamic>;
        final controller = map['weightController'] as TextEditingController;
        final text = controller.text.trim();
        if (text.isEmpty) continue;
        final value = double.tryParse(text);
        if (value == null) continue;
        final kgValue = _toKg(value, _useKg);
        final converted = _fromKg(kgValue, useKg);
        controller.text = _formatWeight(converted, useKg);
      }
    }
    setState(() {
      _useKg = useKg;
    });
  }

  List<Map<String, dynamic>>? _previousSetsForExercise(String name) {
    for (final session in widget.history) {
      final exercises = (session['exercises'] as List? ?? []);
      for (final item in exercises) {
        final ex = Map<String, dynamic>.from(item as Map);
        if (ex['name'] == name) {
          final sets = (ex['sets'] as List? ?? []);
          return sets.map((s) => Map<String, dynamic>.from(s as Map)).toList();
        }
      }
    }
    return null;
  }

  String _previousPerformanceText(String name) {
    final previousSets = _previousSetsForExercise(name);
    if (previousSets == null || previousSets.isEmpty) {
      return 'No previous data yet.';
    }
    final first = previousSets.first;
    final prevKg = (first['weight'] as num?)?.toDouble() ?? 0;
    final prevReps = (first['reps'] as num?)?.toInt() ?? 0;
    final prevUnit = (first['unit'] ?? 'kg').toString();
    final prevKgNormalized = prevUnit == 'lb' ? _toKg(prevKg, false) : prevKg;
    final displayValue = _fromKg(prevKgNormalized, _useKg);
    final unit = _useKg ? 'kg' : 'lb';
    return 'Previous: ${_formatWeight(displayValue, _useKg)} $unit x $prevReps reps';
  }

  void _addSet(int exerciseIndex) {
    final ex = _exercises[exerciseIndex];
    final sets = ex['sets'] as List;
    final targetReps = ex['targetReps'] as int;
    setState(() {
      sets.add({
        'weightController': TextEditingController(),
        'repsController': TextEditingController(text: '$targetReps'),
        'done': false,
      });
    });
  }

  int _completedSetsCount() {
    int count = 0;
    for (final ex in _exercises) {
      for (final set in (ex['sets'] as List)) {
        final map = set as Map<String, dynamic>;
        if (map['done'] == true) count++;
      }
    }
    return count;
  }

  int _totalSetsCount() {
    int count = 0;
    for (final ex in _exercises) {
      count += (ex['sets'] as List).length;
    }
    return count;
  }

  void _startExpiryWindow() {
    _expiryTimer?.cancel();
    _expiryAt = DateTime.now().add(const Duration(hours: 1));
    _expiryTimer = Timer(const Duration(hours: 1), _handleSessionExpired);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Rest timer paused/reset. Session will auto-save in 1 hour if not finished.'),
      ),
    );
  }

  String _formatExpiryTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final ampm = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $ampm';
  }

  Map<String, dynamic> _buildSessionResult({required String status}) {
    final completedExercises = <Map<String, dynamic>>[];
    int completedSets = 0;
    int totalReps = 0;
    double volumeKg = 0;
    double volumeLb = 0;

    for (final ex in _exercises) {
      final doneSets = <Map<String, dynamic>>[];
      for (final set in (ex['sets'] as List)) {
        final map = set as Map<String, dynamic>;
        if (map['done'] != true) continue;
        final weightText = (map['weightController'] as TextEditingController).text.trim();
        final repsText = (map['repsController'] as TextEditingController).text.trim();
        final weight = double.tryParse(weightText) ?? 0;
        final reps = int.tryParse(repsText) ?? 0;
        final unit = _useKg ? 'kg' : 'lb';
        doneSets.add({
          'weight': weight,
          'reps': reps,
          'unit': unit,
        });
        completedSets++;
        totalReps += reps;
        if (unit == 'lb') {
          volumeLb += weight * reps;
        } else {
          volumeKg += weight * reps;
        }
      }
      if (doneSets.isNotEmpty) {
        completedExercises.add({
          'name': ex['name'],
          'sets': doneSets,
        });
      }
    }

    final endedAt = DateTime.now();
    final durationSeconds = endedAt.difference(_startedAt).inSeconds;
    return {
      'planName': widget.plan['name'] ?? 'Workout',
      'date': endedAt,
      'startedAt': _startedAt,
      'endedAt': endedAt,
      'durationSeconds': durationSeconds < 0 ? 0 : durationSeconds,
      'status': status,
      'exercises': completedExercises,
      'completedExercises': completedExercises.length,
      'completedSets': completedSets,
      'totalReps': totalReps,
      'volumeKg': volumeKg,
      'volumeLb': volumeLb,
    };
  }

  void _handleSessionExpired() {
    if (!mounted || _isFinishing) return;
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _isFinishing = true;
    final session = _buildSessionResult(status: 'expired');
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Session expired after 1 hour and was auto-saved.')),
    );
    Navigator.pop(context, session);
  }

  void _finishWorkout() {
    if (_isFinishing) return;
    final session = _buildSessionResult(status: 'completed');
    final completedSets = (session['completedSets'] as int?) ?? 0;
    if (completedSets == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mark at least one set as done before finishing.')),
      );
      return;
    }
    _expiryTimer?.cancel();
    _isFinishing = true;
    Navigator.pop(context, session);
  }

  Future<void> _confirmFinish() async {
    final shouldFinish = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Finish Workout'),
          content: const Text('Finish this workout and save the summary?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Finish'),
            ),
          ],
        );
      },
    );
    if (shouldFinish == true) {
      _finishWorkout();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_exercises.isEmpty) {
      final colorScheme = Theme.of(context).colorScheme;
      return Scaffold(
        backgroundColor: colorScheme.surfaceContainer,
        appBar: AppBar(title: const Text('Active Workout')),
        body: const Center(child: Text('This plan has no exercises.')),
      );
    }

    final ex = _exercises[_exerciseIndex];
    final sets = ex['sets'] as List;
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      appBar: AppBar(
        title: Text(widget.plan['name'] ?? 'Workout'),
        actions: [
          TextButton(
            onPressed: _confirmFinish,
            child: const Text('Finish'),
          ),
        ],
      ),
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
                    'Exercise ${_exerciseIndex + 1} of ${_exercises.length}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Text(
                    'Sets done: ${_completedSetsCount()}/${_totalSetsCount()}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ex['name'] ?? 'Exercise',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Target: ${ex['targetSets']} sets x ${ex['targetReps']} reps',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Unit:'),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('kg'),
                    selected: _useKg,
                    onSelected: (_) => _toggleUnit(true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('lb'),
                    selected: !_useKg,
                    onSelected: (_) => _toggleUnit(false),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 2,
                shadowColor: Colors.black26,
                surfaceTintColor: Colors.transparent,
                color: colorScheme.surfaceContainerLowest,
                shape: cardShape,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.history, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_previousPerformanceText(ex['name']))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: AppScrollbar(
                  builder: (controller) {
                    return ListView(
                      controller: controller,
                      primary: false,
                      children: [
                    for (int i = 0; i < sets.length; i++)
                      _buildSetRow(i, sets[i] as Map<String, dynamic>),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _addSet(_exerciseIndex),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Set'),
                    ),
                    const SizedBox(height: 12),
                    RestTimer(
                      initialSeconds: ex['restSeconds'] as int? ?? 60,
                      onInteraction: _startExpiryWindow,
                    ),
                    if (_expiryAt != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Auto-save at ${_formatExpiryTime(_expiryAt!)} if inactive after timer pause/reset.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _exerciseIndex == 0
                          ? null
                          : () {
                              setState(() {
                                _exerciseIndex--;
                              });
                            },
                      child: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _exerciseIndex == _exercises.length - 1
                          ? _confirmFinish
                          : () {
                              setState(() {
                                _exerciseIndex++;
                              });
                            },
                      child: Text(
                        _exerciseIndex == _exercises.length - 1 ? 'Finish Workout' : 'Next Exercise',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSetRow(int index, Map<String, dynamic> set) {
    final weightController = set['weightController'] as TextEditingController;
    final repsController = set['repsController'] as TextEditingController;
    final done = set['done'] == true;
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      color: colorScheme.surfaceContainerLowest,
      shape: cardShape,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                'Set ${index + 1}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Expanded(
              child: TextField(
                controller: weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Weight (${_useKg ? 'kg' : 'lb'})',
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: repsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Reps',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                const Text('Done', style: TextStyle(fontSize: 12)),
                Checkbox(
                  value: done,
                  onChanged: (value) {
                    setState(() {
                      set['done'] = value ?? false;
                    });
                    if (value == true) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Set completed. Start rest timer if needed.'),
                          duration: Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

