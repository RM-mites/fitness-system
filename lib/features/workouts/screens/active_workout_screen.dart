import 'dart:async';

import 'package:flutter/material.dart';

import '../../exercises/models/exercise.dart';
import '../../exercises/widgets/suggested_starting_weight_guide.dart';
import '../data/workout_progress_store.dart';
import '../data/workout_repository.dart';
import '../widgets/app_scrollbar.dart';
import '../widgets/rest_timer.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  final Map<String, dynamic> plan;
  final List<Map<String, dynamic>> history;
  final Map<String, dynamic>? session;
  final String? userId;
  final WorkoutSetPersistence? persistence;
  final WorkoutProgressStore progressStore;

  const ActiveWorkoutScreen({
    super.key,
    required this.plan,
    required this.history,
    this.session,
    this.userId,
    this.persistence,
    this.progressStore = const WorkoutProgressStore(),
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  late final DateTime _startedAt;
  late final List<Map<String, dynamic>> _exercises;
  late final String? _sessionId;
  Future<void> _progressWrite = Future.value();
  int _exerciseIndex = 0;
  String? _autoStartRestExerciseKey;
  bool _useKg = true;
  Timer? _expiryTimer;
  DateTime? _expiryAt;
  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionId = widget.session?['id'] as String?;
    _startedAt = _readDate(widget.session?['startedAt']) ?? DateTime.now();
    _exercises = _initializeExercises();
    unawaited(_restoreProgress());
  }

  DateTime? _readDate(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  List<Map<String, dynamic>> _initializeExercises() {
    final exerciseById = <String, Exercise>{};
    for (final item in widget.plan['exercises'] as List? ?? const []) {
      final planExercise = Map<String, dynamic>.from(item as Map);
      final exercise = planExercise['exercise'];
      if (exercise is Exercise) exerciseById[exercise.id] = exercise;
    }

    final sessionExercises = widget.session?['exercises'] as List?;
    if (sessionExercises != null) {
      return sessionExercises.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final exercise = Map<String, dynamic>.from(item as Map);
        final targetSets = (exercise['targetSets'] as num?)?.toInt() ?? 3;
        final targetReps = (exercise['targetReps'] as num?)?.toInt() ?? 10;
        final savedSets = <int, Map<String, dynamic>>{};
        for (final rawSet in exercise['sets'] as List? ?? const []) {
          final set = Map<String, dynamic>.from(rawSet as Map);
          savedSets[(set['setNumber'] as num).toInt()] = set;
        }
        final savedCount = savedSets.keys.fold<int>(
          targetSets,
          (count, number) => number > count ? number : count,
        );
        return {
          'name': exercise['name'] ?? 'Exercise',
          'exerciseName':
              exercise['exerciseName'] ?? exercise['name'] ?? 'Exercise',
          'exercise': exerciseById[exercise['exerciseId']],
          'variationName': exercise['variationName'],
          'exerciseId': exercise['exerciseId'],
          'variationId': exercise['variationId'],
          'exerciseOrder':
              (exercise['exerciseOrder'] as num?)?.toInt() ?? index + 1,
          'sessionExerciseId': exercise['sessionExerciseId'],
          'targetSets': savedCount,
          'targetReps': targetReps,
          'restSeconds': (exercise['restSeconds'] as num?)?.toInt() ?? 60,
          'targetSetsSynced': true,
          'sets': List.generate(savedCount, (index) {
            final setNumber = index + 1;
            final saved = savedSets[setNumber];
            final weightKg = (saved?['weightKg'] as num?)?.toDouble();
            return {
              'id': saved?['id'],
              'setNumber': setNumber,
              'weightController': TextEditingController(
                text: weightKg == null ? '' : _formatWeight(weightKg, true),
              ),
              'repsController': TextEditingController(
                text: saved == null ? '$targetReps' : '${saved['repetitions']}',
              ),
              'done': saved != null,
              'syncState': saved == null ? 'new' : 'saved',
            };
          }),
        };
      }).toList();
    }

    final planExercises = (widget.plan['exercises'] as List? ?? []);
    return planExercises.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      final ex = Map<String, dynamic>.from(item as Map);
      final targetSets = (ex['sets'] as num?)?.toInt() ?? 3;
      final targetReps = (ex['reps'] as num?)?.toInt() ?? 10;
      return {
        'name': ex['name'] ?? 'Exercise',
        'exerciseName': ex['exerciseName'] ?? ex['name'] ?? 'Exercise',
        'exercise': exerciseById[ex['exerciseId']],
        'variationName': ex['variationName'],
        'exerciseId': ex['exerciseId'],
        'variationId': ex['variationId'],
        'exerciseOrder': (ex['exerciseOrder'] as num?)?.toInt() ?? index + 1,
        'sessionExerciseId': ex['sessionExerciseId'],
        'targetSets': targetSets,
        'targetReps': targetReps,
        'restSeconds': (ex['restSeconds'] as num?)?.toInt() ?? 60,
        'targetSetsSynced': true,
        'sets': List.generate(targetSets, (index) {
          return {
            'id': null,
            'setNumber': index + 1,
            'weightController': TextEditingController(),
            'repsController': TextEditingController(text: '$targetReps'),
            'done': false,
            'syncState': 'new',
          };
        }),
      };
    }).toList();
  }

  Future<void> _restoreProgress() async {
    final sessionId = _sessionId;
    final userId = widget.userId;
    if (sessionId == null || userId == null) return;

    Map<String, dynamic>? progress;
    try {
      progress = await widget.progressStore.load(userId, sessionId);
    } catch (error) {
      if (mounted) {
        _showPersistenceError(
          'Local workout recovery could not be loaded: $error',
        );
      }
      return;
    }
    if (!mounted || progress == null) return;

    final useKg = progress['useKg'] as bool? ?? true;
    if (!useKg) {
      for (final exercise in _exercises) {
        for (final rawSet in exercise['sets'] as List) {
          final set = rawSet as Map<String, dynamic>;
          final controller = set['weightController'] as TextEditingController;
          final value = double.tryParse(controller.text);
          if (value != null) {
            controller.text = _formatWeight(_fromKg(value, false), false);
          }
        }
      }
    }

    final cachedExercises = (progress['exercises'] as List? ?? []).map(
      (item) => Map<String, dynamic>.from(item as Map),
    );
    final cachedById = {
      for (final item in cachedExercises)
        if (item['sessionExerciseId'] is String)
          item['sessionExerciseId'] as String: item,
    };
    for (final exercise in _exercises) {
      final cached = cachedById[exercise['sessionExerciseId']];
      if (cached == null) continue;

      final sets = exercise['sets'] as List;
      final targetSets = (cached['targetSets'] as num?)?.toInt() ?? sets.length;
      while (sets.length < targetSets) {
        sets.add(_newSet(sets.length + 1, exercise['targetReps'] as int));
      }
      exercise['targetSets'] = sets.length;
      exercise['targetSetsSynced'] =
          cached['targetSetsSynced'] as bool? ?? true;

      for (final rawSet in cached['sets'] as List? ?? const []) {
        final cachedSet = Map<String, dynamic>.from(rawSet as Map);
        final setNumber = (cachedSet['setNumber'] as num).toInt();
        while (sets.length < setNumber) {
          sets.add(_newSet(sets.length + 1, exercise['targetReps'] as int));
        }
        final set = sets[setNumber - 1] as Map<String, dynamic>;
        final cachedWeight = (cachedSet['weight'] as num?)?.toDouble() ?? 0;
        final cachedUnit = (cachedSet['unit'] ?? 'kg').toString();
        final weightKg = _toKg(cachedWeight, cachedUnit == 'kg');
        set['id'] = cachedSet['id'];
        set['done'] = true;
        set['syncState'] = cachedSet['deletePending'] == true
            ? 'deleting'
            : cachedSet['synced'] == true
            ? 'saved'
            : 'pending';
        (set['weightController'] as TextEditingController).text = _formatWeight(
          _fromKg(weightKg, useKg),
          useKg,
        );
        (set['repsController'] as TextEditingController).text =
            '${cachedSet['repetitions']}';
      }
    }

    final storedIndex = (progress['currentExerciseIndex'] as num?)?.toInt();
    final firstIncomplete = _exercises.indexWhere(
      (exercise) => (exercise['sets'] as List).any(
        (set) => (set as Map<String, dynamic>)['done'] != true,
      ),
    );
    setState(() {
      _useKg = useKg;
      _exerciseIndex =
          storedIndex != null &&
              storedIndex >= 0 &&
              storedIndex < _exercises.length
          ? storedIndex
          : firstIncomplete < 0
          ? (_exercises.isEmpty ? 0 : _exercises.length - 1)
          : firstIncomplete;
    });
    unawaited(_retryUnsyncedProgress());
  }

  Map<String, dynamic> _newSet(int setNumber, int targetReps) => {
    'id': null,
    'setNumber': setNumber,
    'weightController': TextEditingController(),
    'repsController': TextEditingController(text: '$targetReps'),
    'done': false,
    'syncState': 'new',
  };

  Map<String, dynamic> _progressSnapshot() => {
    'session': widget.session,
    'currentExerciseIndex': _exerciseIndex,
    'useKg': _useKg,
    'exercises': [
      for (final exercise in _exercises)
        {
          'sessionExerciseId': exercise['sessionExerciseId'],
          'targetSets': (exercise['sets'] as List).length,
          'targetSetsSynced': exercise['targetSetsSynced'] == true,
          'sets': [
            for (final rawSet in exercise['sets'] as List)
              if ((rawSet as Map<String, dynamic>)['done'] == true)
                {
                  'id': rawSet['id'],
                  'setNumber': rawSet['setNumber'],
                  'weight':
                      double.tryParse(
                        (rawSet['weightController'] as TextEditingController)
                            .text
                            .trim(),
                      ) ??
                      0,
                  'repetitions':
                      int.tryParse(
                        (rawSet['repsController'] as TextEditingController).text
                            .trim(),
                      ) ??
                      0,
                  'unit': _useKg ? 'kg' : 'lb',
                  'synced': rawSet['syncState'] == 'saved',
                  'deletePending':
                      rawSet['syncState'] == 'deleting' ||
                      rawSet['syncState'] == 'deleteError',
                },
          ],
        },
    ],
  };

  Future<void> _persistProgress() {
    final sessionId = _sessionId;
    final userId = widget.userId;
    if (sessionId == null || userId == null) return Future.value();
    final snapshot = _progressSnapshot();
    final write = _progressWrite.then(
      (_) => widget.progressStore.save(userId, sessionId, snapshot),
    );
    _progressWrite = write.catchError((Object _) {});
    return write;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_persistProgress());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_retryUnsyncedProgress());
    }
  }

  Future<void> _retryUnsyncedProgress() async {
    final persistence = widget.persistence;
    if (persistence == null || _isFinishing || !mounted) return;

    for (final exercise in _exercises) {
      if (exercise['targetSetsSynced'] != true) {
        await _syncTargetSets(exercise);
      }
      for (final rawSet in exercise['sets'] as List) {
        final set = rawSet as Map<String, dynamic>;
        if (set['syncState'] == 'deleting' ||
            set['syncState'] == 'deleteError') {
          await _deleteSet(exercise, set);
        } else if (set['done'] == true && set['syncState'] != 'saved') {
          await _syncSet(exercise, set);
        }
      }
    }
  }

  Future<void> _syncTargetSets(Map<String, dynamic> exercise) async {
    final persistence = widget.persistence;
    final sessionExerciseId = exercise['sessionExerciseId'] as String?;
    if (persistence == null || sessionExerciseId == null) return;
    try {
      await persistence.updateSessionExerciseTargetSets(
        sessionExerciseId,
        (exercise['sets'] as List).length,
      );
      if (!mounted) return;
      setState(() => exercise['targetSetsSynced'] = true);
      await _persistProgress();
    } catch (error) {
      if (mounted) {
        _showPersistenceError('Could not save the additional set: $error');
      }
    }
  }

  Future<void> _completeSet(
    Map<String, dynamic> exercise,
    Map<String, dynamic> set,
  ) async {
    if (set['done'] == true || set['completionInFlight'] == true) return;
    final restExerciseKey = _restTimerExerciseKey(exercise);
    setState(() {
      set['done'] = true;
      set['syncState'] = 'pending';
      set['completionInFlight'] = true;
      _autoStartRestExerciseKey = restExerciseKey;
      final sessionExerciseId = exercise['sessionExerciseId'] as String?;
      if (sessionExerciseId != null) {
        set['id'] =
            set['id'] as String? ??
            WorkoutRepository.workoutSetId(
              sessionExerciseId: sessionExerciseId,
              setNumber: set['setNumber'] as int,
            );
      }
    });
    try {
      await _persistProgress();
    } catch (error) {
      if (mounted) {
        _showPersistenceError('Could not cache this completed set: $error');
      }
    }
    final saved = await _syncSet(exercise, set);
    if (mounted && saved) {
      setState(() => set['completionInFlight'] = false);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Set saved. Rest timer started.'),
          duration: Duration(seconds: 1),
        ),
      );
    } else if (mounted) {
      setState(() => set['completionInFlight'] = false);
    }
  }

  Future<bool> _syncSet(
    Map<String, dynamic> exercise,
    Map<String, dynamic> set,
  ) async {
    final persistence = widget.persistence;
    final sessionExerciseId = exercise['sessionExerciseId'] as String?;
    if (persistence == null || sessionExerciseId == null) {
      if (mounted) setState(() => set['syncState'] = 'error');
      if (mounted) {
        _showPersistenceError('This workout is not connected to Supabase.');
      }
      return false;
    }
    if (set['savingRequest'] == true) return false;

    final revision = (set['revision'] as int?) ?? 0;
    final weight =
        double.tryParse(
          (set['weightController'] as TextEditingController).text.trim(),
        ) ??
        0;
    final repetitions =
        int.tryParse(
          (set['repsController'] as TextEditingController).text.trim(),
        ) ??
        0;
    final unit = _useKg ? 'kg' : 'lb';
    set['savingRequest'] = true;
    if (mounted) setState(() => set['syncState'] = 'saving');
    try {
      final setId = await persistence.saveWorkoutSet(
        sessionExerciseId: sessionExerciseId,
        setNumber: set['setNumber'] as int,
        weight: weight,
        repetitions: repetitions,
        unit: unit,
        setId: set['id'] as String?,
      );
      if (!mounted) return false;
      setState(() {
        set['id'] = setId;
        set['savingRequest'] = false;
        set['syncState'] = (set['revision'] as int? ?? 0) == revision
            ? 'saved'
            : 'pending';
      });
      try {
        await _persistProgress();
      } catch (error) {
        if (mounted) {
          _showPersistenceError(
            'Supabase saved the set, but the local recovery state could not be updated: $error',
          );
        }
      }
    } catch (error) {
      set['savingRequest'] = false;
      if (!mounted) return false;
      setState(() => set['syncState'] = 'error');
      try {
        await _persistProgress();
      } catch (cacheError) {
        if (mounted) {
          _showPersistenceError(
            'The set was not confirmed by Supabase ($error), and local recovery also failed ($cacheError).',
          );
        }
        return false;
      }
      _showPersistenceError(
        'Set ${set['setNumber']} is saved locally and will retry: $error',
      );
      return false;
    }
    if (mounted && set['syncState'] == 'pending') {
      return _syncSet(exercise, set);
    }
    return true;
  }

  Future<void> _uncompleteSet(
    Map<String, dynamic> exercise,
    Map<String, dynamic> set,
  ) async {
    if (widget.persistence == null || exercise['sessionExerciseId'] == null) {
      setState(() {
        set['done'] = false;
        set['syncState'] = 'new';
      });
      return;
    }
    setState(() => set['syncState'] = 'deleting');
    try {
      await _persistProgress();
    } catch (error) {
      if (mounted) _showPersistenceError('Could not cache this change: $error');
    }
    await _deleteSet(exercise, set);
  }

  Future<void> _deleteSet(
    Map<String, dynamic> exercise,
    Map<String, dynamic> set,
  ) async {
    final persistence = widget.persistence;
    final sessionExerciseId = exercise['sessionExerciseId'] as String?;
    if (persistence == null || sessionExerciseId == null) return;
    final setId =
        set['id'] as String? ??
        WorkoutRepository.workoutSetId(
          sessionExerciseId: sessionExerciseId,
          setNumber: set['setNumber'] as int,
        );
    try {
      await persistence.deleteWorkoutSet(setId);
      if (!mounted) return;
      setState(() {
        set['done'] = false;
        set['id'] = setId;
        set['syncState'] = 'new';
      });
      await _persistProgress();
    } catch (error) {
      if (!mounted) return;
      setState(() => set['syncState'] = 'deleteError');
      _showPersistenceError(
        'Could not remove the completed set from Supabase: $error',
      );
    }
  }

  void _showPersistenceError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
    unawaited(_persistProgress());
  }

  void _navigateToExercise(int index) {
    setState(() {
      _exerciseIndex = index;
      _autoStartRestExerciseKey = null;
    });
    unawaited(_persistProgress());
  }

  String _restTimerExerciseKey(Map<String, dynamic> exercise) =>
      (exercise['sessionExerciseId'] as String?) ??
      '${exercise['exerciseId'] ?? exercise['name']}:${exercise['exerciseOrder']}';

  String? _selectedDifficulty(Map<String, dynamic> exercise) {
    final model = exercise['exercise'];
    if (model is! Exercise) return null;
    final variationId = exercise['variationId'];
    if (variationId is String) {
      for (final variation in model.variations) {
        if (variation.id == variationId) return variation.difficulty;
      }
    }
    return model.difficulty;
  }

  void _onRestTimerAutoStart(String exerciseKey) {
    if (!mounted || _autoStartRestExerciseKey != exerciseKey) return;
    setState(() => _autoStartRestExerciseKey = null);
  }

  List<Map<String, dynamic>>? _previousSetsForExercise(
    Map<String, dynamic> exercise,
  ) {
    final sessions =
        widget.history
            .where((session) => session['status'] == 'completed')
            .toList()
          ..sort((a, b) {
            final aDate =
                _readDate(a['date']) ??
                _readDate(a['endedAt']) ??
                _readDate(a['startedAt']) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final bDate =
                _readDate(b['date']) ??
                _readDate(b['endedAt']) ??
                _readDate(b['startedAt']) ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return bDate.compareTo(aDate);
          });
    final exerciseId = exercise['exerciseId'];
    if (exerciseId is! String) return null;

    for (final session in sessions) {
      final exercises = (session['exercises'] as List? ?? []);
      for (final item in exercises) {
        final ex = Map<String, dynamic>.from(item as Map);
        if (exerciseId != ex['exerciseId'] ||
            exercise['variationId'] != ex['variationId']) {
          continue;
        }
        final sets =
            (ex['sets'] as List? ?? [])
                .map((s) => Map<String, dynamic>.from(s as Map))
                .where((set) {
                  final weight =
                      (set['weight'] as num?)?.toDouble() ??
                      (set['weightKg'] as num?)?.toDouble() ??
                      0;
                  return weight > 0;
                })
                .toList()
              ..sort((a, b) {
                final aNumber = (a['setNumber'] as num?)?.toInt() ?? 0;
                final bNumber = (b['setNumber'] as num?)?.toInt() ?? 0;
                return aNumber.compareTo(bNumber);
              });
        if (sets.isNotEmpty) return sets;
      }
    }
    return null;
  }

  String _previousPerformanceText(Map<String, dynamic> exercise) {
    final previousSets = _previousSetsForExercise(exercise);
    if (previousSets == null || previousSets.isEmpty) {
      return 'No previous weight yet. Enter a comfortable load.';
    }
    final first = previousSets.first;
    final prevKg =
        (first['weight'] as num?)?.toDouble() ??
        (first['weightKg'] as num?)?.toDouble() ??
        0;
    final prevReps = (first['reps'] as num?)?.toInt() ?? 0;
    final prevUnit = (first['unit'] ?? 'kg').toString();
    final prevKgNormalized = prevUnit == 'lb' ? _toKg(prevKg, false) : prevKg;
    final displayValue = _fromKg(prevKgNormalized, _useKg);
    final unit = _useKg ? 'kg' : 'lb';
    return 'Previous: ${_formatWeight(displayValue, _useKg)} $unit x $prevReps reps';
  }

  Future<void> _addSet(int exerciseIndex) async {
    final ex = _exercises[exerciseIndex];
    final sets = ex['sets'] as List;
    final targetReps = ex['targetReps'] as int;
    setState(() {
      sets.add(_newSet(sets.length + 1, targetReps));
      ex['targetSets'] = sets.length;
      if (ex['sessionExerciseId'] != null) {
        ex['targetSetsSynced'] = false;
      }
    });
    try {
      await _persistProgress();
    } catch (error) {
      _showPersistenceError('Could not cache the additional set: $error');
    }
    if (ex['targetSetsSynced'] == false) {
      await _syncTargetSets(ex);
    }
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
        content: Text(
          'Rest timer paused/reset. Completed sets are saved as you go.',
        ),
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
        final weightText = (map['weightController'] as TextEditingController)
            .text
            .trim();
        final repsText = (map['repsController'] as TextEditingController).text
            .trim();
        final weight = double.tryParse(weightText) ?? 0;
        final reps = int.tryParse(repsText) ?? 0;
        final unit = _useKg ? 'kg' : 'lb';
        doneSets.add({'weight': weight, 'reps': reps, 'unit': unit});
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
          'exerciseName': ex['exerciseName'],
          'variationName': ex['variationName'],
          'exerciseId': ex['exerciseId'],
          'variationId': ex['variationId'],
          'exerciseOrder': ex['exerciseOrder'],
          'sessionExerciseId': ex['sessionExerciseId'],
          'sets': doneSets,
        });
      }
    }

    final endedAt = DateTime.now();
    final durationSeconds = endedAt.difference(_startedAt).inSeconds;
    return {
      'planName': widget.plan['name'] ?? 'Workout',
      'planId': widget.plan['id'],
      'sessionId': _sessionId,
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
    unawaited(_finishWorkout(status: 'expired'));
  }

  Future<void> _finishWorkout({String status = 'completed'}) async {
    if (_isFinishing) return;
    await _retryUnsyncedProgress();
    if (!mounted) return;
    final hasUnsavedSets = _exercises.any(
      (exercise) => (exercise['sets'] as List).any(
        (rawSet) =>
            (rawSet as Map<String, dynamic>)['done'] == true &&
            rawSet['syncState'] != 'saved',
      ),
    );
    final hasUnsavedTargets = _exercises.any(
      (exercise) => exercise['targetSetsSynced'] != true,
    );
    if (hasUnsavedSets || hasUnsavedTargets) {
      _showPersistenceError(
        'Some workout changes are not confirmed by Supabase yet. Retry before finishing.',
      );
      return;
    }
    try {
      await _persistProgress();
    } catch (error) {
      if (mounted) {
        _showPersistenceError(
          'Workout is synced, but the local recovery state could not be updated: $error',
        );
      }
    }
    if (!mounted) return;
    final session = _buildSessionResult(status: 'completed');
    final completedSets = (session['completedSets'] as int?) ?? 0;
    if (completedSets == 0 && status != 'expired') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mark at least one set as done before finishing.'),
        ),
      );
      return;
    }
    _expiryTimer?.cancel();
    _isFinishing = true;
    session['status'] = status;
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
      await _finishWorkout();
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
          TextButton(onPressed: _confirmFinish, child: const Text('Finish')),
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
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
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
                      Expanded(child: Text(_previousPerformanceText(ex))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: AppScrollbar(
                  builder: (controller) {
                    return SingleChildScrollView(
                      controller: controller,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (ex['exercise'] is Exercise) ...[
                            SuggestedStartingWeightGuide(
                              exercise: ex['exercise'] as Exercise,
                              difficulty: _selectedDifficulty(ex),
                            ),
                            const SizedBox(height: 12),
                          ],
                          for (int i = 0; i < sets.length; i++)
                            _buildSetRow(
                              i,
                              sets[i] as Map<String, dynamic>,
                              ex,
                            ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _addSet(_exerciseIndex),
                            icon: const Icon(Icons.add),
                            label: const Text('Add Set'),
                          ),
                          if (ex['targetSetsSynced'] == false)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                onPressed: () => _syncTargetSets(ex),
                                child: const Text('Retry saving added set'),
                              ),
                            ),
                          const SizedBox(height: 12),
                          RestTimer(
                            key: ValueKey(_restTimerExerciseKey(ex)),
                            initialSeconds:
                                (ex['restSeconds'] as num?)?.toInt() ?? 60,
                            autoStart:
                                _autoStartRestExerciseKey ==
                                _restTimerExerciseKey(ex),
                            onAutoStartTriggered: () => _onRestTimerAutoStart(
                              _restTimerExerciseKey(ex),
                            ),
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
                      ),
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
                          : () => _navigateToExercise(_exerciseIndex - 1),
                      child: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _exerciseIndex == _exercises.length - 1
                          ? _confirmFinish
                          : () => _navigateToExercise(_exerciseIndex + 1),
                      child: Text(
                        _exerciseIndex == _exercises.length - 1
                            ? 'Finish Workout'
                            : 'Next Exercise',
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

  Widget _buildSetRow(
    int index,
    Map<String, dynamic> set,
    Map<String, dynamic> exercise,
  ) {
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
        child: Column(
          children: [
            Row(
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
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _onSetValueChanged(set),
                    onSubmitted: (_) {
                      if (set['done'] == true) {
                        unawaited(_syncSet(exercise, set));
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Weight (${_useKg ? 'kg' : 'lb'})',
                      hintText: _previousSetsForExercise(exercise) == null
                          ? 'No previous weight yet'
                          : null,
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
                    onChanged: (_) => _onSetValueChanged(set),
                    onSubmitted: (_) {
                      if (set['done'] == true) {
                        unawaited(_syncSet(exercise, set));
                      }
                    },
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
                      onChanged: set['completionInFlight'] == true
                          ? null
                          : (value) {
                              if (value == true) {
                                unawaited(_completeSet(exercise, set));
                              } else {
                                unawaited(_uncompleteSet(exercise, set));
                              }
                            },
                    ),
                  ],
                ),
              ],
            ),
            if (set['syncState'] == 'saving' ||
                set['syncState'] == 'pending' ||
                set['syncState'] == 'error' ||
                set['syncState'] == 'deleting' ||
                set['syncState'] == 'deleteError')
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        switch (set['syncState']) {
                          'saving' => 'Saving to Supabase…',
                          'deleting' || 'deleteError' => 'Updating Supabase…',
                          _ => 'Not confirmed by Supabase',
                        },
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: set['syncState'] == 'error'
                              ? colorScheme.error
                              : null,
                        ),
                      ),
                    ),
                    if (set['syncState'] == 'error' ||
                        set['syncState'] == 'deleteError')
                      TextButton(
                        onPressed: () {
                          if (set['syncState'] != 'deleteError') {
                            unawaited(_syncSet(exercise, set));
                          } else {
                            unawaited(_deleteSet(exercise, set));
                          }
                        },
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              )
            else if (set['syncState'] == 'saved')
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Saved to Supabase',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _onSetValueChanged(Map<String, dynamic> set) {
    if (set['done'] != true) return;
    setState(() {
      set['syncState'] = 'pending';
      set['revision'] = ((set['revision'] as int?) ?? 0) + 1;
    });
    unawaited(_persistProgress());
  }
}
