import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../exercises/exercise_categories.dart';
import '../../exercises/exercise_styles.dart';
import '../../exercises/models/exercise.dart';
import '../../exercises/services/exercise_service.dart';
import '../../exercises/widgets/exercise_card.dart';
import '../widgets/app_scrollbar.dart';

class PlanEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? existingPlan;

  const PlanEditorScreen({super.key, this.existingPlan});

  @override
  State<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends State<PlanEditorScreen> {
  final _nameController = TextEditingController();
  final List<Map<String, dynamic>> _selectedExercises = [];
  final _exerciseService = ExerciseService();
  List<Exercise> _availableExercises = [];
  bool _loadingExercises = true;
  String? _exerciseLoadError;

  @override
  void initState() {
    super.initState();
    final plan = widget.existingPlan;
    if (plan != null) {
      _nameController.text = plan['name'] ?? '';
      final existing = (plan['exercises'] as List? ?? []);
      for (final item in existing) {
        final map = Map<String, dynamic>.from(item as Map);
        final exercise = map['exercise'] as Exercise;
        final variationId = map['variationId'] as String?;
        final variation = _variationFor(exercise, variationId);
        final selectedVariation = variation;
        final sets =
            (map['sets'] as num?)?.toInt() ?? selectedVariation?.sets ?? 3;
        final reps =
            (map['reps'] as num?)?.toInt() ??
            _recommendedReps(selectedVariation?.reps) ??
            10;
        final rest = (map['restSeconds'] as num?)?.toInt() ?? 60;
        _selectedExercises.add({
          'id': map['id'],
          'exercise': exercise,
          'variationId': selectedVariation?.id,
          'setsController': TextEditingController(text: '$sets'),
          'repsController': TextEditingController(text: '$reps'),
          'restController': TextEditingController(text: '$rest'),
        });
      }
    }
    _loadExercises();
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final ex in _selectedExercises) {
      (ex['setsController'] as TextEditingController).dispose();
      (ex['repsController'] as TextEditingController).dispose();
      (ex['restController'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  Future<void> _loadExercises() async {
    try {
      final exercises = await _exerciseService.fetchExercises();
      if (!mounted) return;
      setState(() {
        _availableExercises = exercises;
        _loadingExercises = false;
        _exerciseLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _exerciseLoadError =
            'Could not load exercises from the Exercise Library: $error';
        _loadingExercises = false;
      });
    }
  }

  ExerciseVariation? _variationFor(Exercise exercise, String? variationId) {
    if (variationId == null) return null;
    for (final variation in exercise.variations) {
      if (variation.id == variationId) return variation;
    }
    return null;
  }

  ExerciseVariation? _defaultVariation(Exercise exercise) {
    if (exercise.variations.isEmpty) return null;
    return exercise.variationFor('intermediate') ?? exercise.variations.first;
  }

  int? _recommendedReps(String? recommendation) {
    if (recommendation == null) return null;
    final match = RegExp(r'\d+').firstMatch(recommendation);
    return match == null ? null : int.tryParse(match.group(0)!);
  }

  String _muscleGroupLabel(Exercise exercise) {
    final groups = exercise.primaryMuscles
        .map(categoryOfMuscle)
        .whereType<ExerciseCategory>()
        .map((category) => category.name)
        .toSet();
    return groups.isEmpty ? 'General' : groups.join(', ');
  }

  void _addExercise(Exercise exercise, String? variationId) {
    if (_selectedExercises.any(
      (item) => (item['exercise'] as Exercise).id == exercise.id,
    )) {
      return;
    }
    final variation = _variationFor(exercise, variationId);
    final sets = variation?.sets ?? 3;
    final reps = _recommendedReps(variation?.reps) ?? 10;
    setState(() {
      _selectedExercises.add({
        'exercise': exercise,
        'variationId': variation?.id,
        'setsController': TextEditingController(text: '$sets'),
        'repsController': TextEditingController(text: '$reps'),
        'restController': TextEditingController(text: '60'),
      });
    });
  }

  void _removeExercise(int index) {
    setState(() {
      final ex = _selectedExercises.removeAt(index);
      (ex['setsController'] as TextEditingController).dispose();
      (ex['repsController'] as TextEditingController).dispose();
      (ex['restController'] as TextEditingController).dispose();
    });
  }

  Future<void> _showExercisePicker() async {
    if (_loadingExercises || _exerciseLoadError != null) return;

    final picked = <String>{};
    final variationIds = <String, String>{};
    final searchController = TextEditingController();
    String? selectedCategory;
    final alreadyAdded = _selectedExercises
        .map((item) => (item['exercise'] as Exercise).id)
        .toSet();

    try {
      final shouldAdd = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.of(context).surface,
        builder: (context) => StatefulBuilder(
          builder: (context, setModalState) {
            final query = searchController.text.trim().toLowerCase();
            final category = categoryByName(selectedCategory);
            final visibleExercises = _availableExercises.where((exercise) {
              if (category != null &&
                  !exercise.primaryMuscles.any(category.muscleNames.contains)) {
                return false;
              }
              if (query.isEmpty) return true;
              return exercise.name.toLowerCase().contains(query) ||
                  exercise.primaryMuscles.any(
                    (muscle) => muscle.toLowerCase().contains(query),
                  ) ||
                  exercise.variations.any(
                    (variation) => variation.name.toLowerCase().contains(query),
                  );
            }).toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Select Exercises',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: searchController,
                      onChanged: (_) => setModalState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search exercises...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ChoiceChip(
                            label: const Text('All'),
                            selected: selectedCategory == null,
                            onSelected: (_) =>
                                setModalState(() => selectedCategory = null),
                          ),
                          const SizedBox(width: 8),
                          for (final muscleGroup in kExerciseCategories)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(muscleGroup.name),
                                selected: selectedCategory == muscleGroup.name,
                                onSelected: (_) => setModalState(
                                  () => selectedCategory =
                                      selectedCategory == muscleGroup.name
                                      ? null
                                      : muscleGroup.name,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: visibleExercises.isEmpty
                          ? const Center(
                              child: Text('No exercises match your search.'),
                            )
                          : AppScrollbar(
                              builder: (controller) {
                                return ListView.builder(
                                  controller: controller,
                                  primary: false,
                                  itemCount: visibleExercises.length,
                                  itemBuilder: (context, index) {
                                    final exercise = visibleExercises[index];
                                    final isAdded = alreadyAdded.contains(
                                      exercise.id,
                                    );
                                    final isPicked = picked.contains(
                                      exercise.id,
                                    );
                                    final defaultVariation = _defaultVariation(
                                      exercise,
                                    );
                                    final selectedVariationId =
                                        variationIds[exercise.id] ??
                                        defaultVariation?.id;
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      child: Column(
                                        children: [
                                          CheckboxListTile(
                                            value: isAdded || isPicked,
                                            onChanged: isAdded
                                                ? null
                                                : (value) {
                                                    setModalState(() {
                                                      if (value == true) {
                                                        picked.add(exercise.id);
                                                        if (defaultVariation !=
                                                            null) {
                                                          variationIds[exercise
                                                                  .id] =
                                                              defaultVariation
                                                                  .id;
                                                        }
                                                      } else {
                                                        picked.remove(
                                                          exercise.id,
                                                        );
                                                        variationIds.remove(
                                                          exercise.id,
                                                        );
                                                      }
                                                    });
                                                  },
                                            secondary: ExerciseImage(
                                              url: exercise.imageUrl,
                                              width: 52,
                                              height: 52,
                                            ),
                                            title: Text(exercise.name),
                                            subtitle: Text(
                                              isAdded
                                                  ? '${_muscleGroupLabel(exercise)} · Already added'
                                                  : '${_muscleGroupLabel(exercise)} · ${exercise.muscleLabel}',
                                            ),
                                            controlAffinity:
                                                ListTileControlAffinity.leading,
                                          ),
                                          if (isPicked &&
                                              exercise.variations.isNotEmpty)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    16,
                                                    0,
                                                    16,
                                                    12,
                                                  ),
                                              child: DropdownButtonFormField<String>(
                                                initialValue:
                                                    selectedVariationId,
                                                isExpanded: true,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Difficulty variation',
                                                      border:
                                                          OutlineInputBorder(),
                                                      isDense: true,
                                                    ),
                                                items: [
                                                  for (final variation
                                                      in exercise.variations)
                                                    DropdownMenuItem(
                                                      value: variation.id,
                                                      child: Text(
                                                        '${variation.name} · ${capitalize(variation.difficulty)}',
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                ],
                                                onChanged: (value) {
                                                  if (value == null) return;
                                                  setModalState(
                                                    () =>
                                                        variationIds[exercise
                                                                .id] =
                                                            value,
                                                  );
                                                },
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: picked.isEmpty
                            ? null
                            : () => Navigator.pop(context, true),
                        child: Text('Add ${picked.length} exercise(s)'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );

      if (shouldAdd == true) {
        for (final exerciseId in picked) {
          final exercise = _availableExercises.firstWhere(
            (item) => item.id == exerciseId,
          );
          _addExercise(exercise, variationIds[exerciseId]);
        }
      }
    } finally {
      searchController.dispose();
    }
  }

  void _savePlan() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a plan name.')),
      );
      return;
    }
    if (_selectedExercises.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one exercise.')),
      );
      return;
    }

    final exercises = <Map<String, dynamic>>[];
    for (final draft in _selectedExercises) {
      final exercise = draft['exercise'] as Exercise;
      final variationId = draft['variationId'] as String?;
      final variation = _variationFor(exercise, variationId);
      if (exercise.variations.isNotEmpty && variation == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Choose a variation for ${exercise.name}.')),
        );
        return;
      }
      final sets =
          int.tryParse(
            (draft['setsController'] as TextEditingController).text,
          ) ??
          0;
      final reps =
          int.tryParse(
            (draft['repsController'] as TextEditingController).text,
          ) ??
          0;
      final rest =
          int.tryParse(
            (draft['restController'] as TextEditingController).text,
          ) ??
          -1;
      if (sets < 1 || reps < 1 || rest < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Enter valid sets, repetitions, and rest time.'),
          ),
        );
        return;
      }
      exercises.add({
        'id': draft['id'],
        'exerciseId': exercise.id,
        'variationId': variation?.id,
        'name': variation?.name ?? exercise.name,
        'exerciseName': exercise.name,
        'variationName': variation?.name,
        'imageUrl': exercise.imageUrl,
        'muscleLabel': exercise.muscleLabel,
        'sets': sets,
        'reps': reps,
        'restSeconds': rest,
      });
    }

    Navigator.pop(context, {
      'id': widget.existingPlan?['id'],
      'name': name,
      'description': widget.existingPlan?['description'],
      'exercises': exercises,
    });
  }

  Widget _exerciseDraftCard(int index, Map<String, dynamic> draft) {
    final exercise = draft['exercise'] as Exercise;
    final variationId = draft['variationId'] as String?;
    final selectedVariation = _variationFor(exercise, variationId);
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Card(
      key: ValueKey('${exercise.id}_$index'),
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      color: colorScheme.surfaceContainerLowest,
      shape: cardShape,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.drag_handle, size: 20),
                  ),
                ),
                const SizedBox(width: 8),
                ExerciseImage(url: exercise.imageUrl, width: 52, height: 52),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedVariation?.name ?? exercise.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${_muscleGroupLabel(exercise)} · ${exercise.muscleLabel}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _removeExercise(index),
                  icon: const Icon(Icons.close),
                  tooltip: 'Remove',
                ),
              ],
            ),
            if (exercise.variations.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: selectedVariation?.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Difficulty variation',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  for (final variation in exercise.variations)
                    DropdownMenuItem(
                      value: variation.id,
                      child: Text(
                        '${variation.name} · ${capitalize(variation.difficulty)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => draft['variationId'] = value);
                },
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller:
                        draft['setsController'] as TextEditingController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Sets',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller:
                        draft['repsController'] as TextEditingController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Reps',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller:
                        draft['restController'] as TextEditingController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Rest (s)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingPlan != null;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Workout Plan' : 'Create Workout Plan'),
        actions: [TextButton(onPressed: _savePlan, child: const Text('Save'))],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Plan name',
                      hintText: 'e.g. Arm Day',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Exercises',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _loadingExercises || _exerciseLoadError != null
                            ? null
                            : _showExercisePicker,
                        icon: const Icon(Icons.add),
                        label: const Text('Add exercises'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _loadingExercises
                        ? const Center(child: CircularProgressIndicator())
                        : _exerciseLoadError != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _exerciseLoadError!,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _loadExercises,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        : _selectedExercises.isEmpty
                        ? const Center(child: Text('No exercises added yet.'))
                        : AppScrollbar(
                            builder: (controller) {
                              return ReorderableListView.builder(
                                scrollController: controller,
                                buildDefaultDragHandles: false,
                                primary: false,
                                itemCount: _selectedExercises.length,
                                onReorderItem: (oldIndex, newIndex) {
                                  setState(() {
                                    final item = _selectedExercises.removeAt(
                                      oldIndex,
                                    );
                                    _selectedExercises.insert(newIndex, item);
                                  });
                                },
                                itemBuilder: (context, index) {
                                  return _exerciseDraftCard(
                                    index,
                                    _selectedExercises[index],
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
        ),
      ),
    );
  }
}
