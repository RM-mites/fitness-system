import 'package:flutter/material.dart';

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

  final List<String> _exerciseOptions = const [
    'Bench Press',
    'Bicep Curl',
    'Hammer Curl',
    'Tricep Pushdown',
    'Shoulder Press',
    'Lat Pulldown',
    'Seated Row',
    'Squat',
    'Lunges',
    'Leg Press',
    'Deadlift',
    'Plank',
  ];

  @override
  void initState() {
    super.initState();
    final plan = widget.existingPlan;
    if (plan != null) {
      _nameController.text = plan['name'] ?? '';
      final existing = (plan['exercises'] as List? ?? []);
      for (final item in existing) {
        final map = Map<String, dynamic>.from(item as Map);
        _selectedExercises.add({
          'name': map['name'] ?? 'Exercise',
          'sets': map['sets'] ?? 3,
          'reps': map['reps'] ?? 10,
          'restSeconds': map['restSeconds'] ?? 60,
          'setsController': TextEditingController(text: '${map['sets'] ?? 3}'),
          'repsController': TextEditingController(text: '${map['reps'] ?? 10}'),
          'restController': TextEditingController(text: '${map['restSeconds'] ?? 60}'),
        });
      }
    }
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

  void _addExercise(String name) {
    setState(() {
      _selectedExercises.add({
        'name': name,
        'sets': 3,
        'reps': 10,
        'restSeconds': 60,
        'setsController': TextEditingController(text: '3'),
        'repsController': TextEditingController(text: '10'),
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
    final picked = <String>{};
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.65,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Exercises',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      const Text('Pick one or more exercises, then tap Add.'),
                      const SizedBox(height: 12),
                      Expanded(
                        child: AppScrollbar(
                          builder: (controller) {
                            return ListView(
                              controller: controller,
                              primary: false,
                              children: [
                            for (final name in _exerciseOptions)
                              CheckboxListTile(
                                value: picked.contains(name),
                                title: Text(name),
                                controlAffinity: ListTileControlAffinity.leading,
                                onChanged: (value) {
                                  setModalState(() {
                                    if (value == true) {
                                      picked.add(name);
                                    } else {
                                      picked.remove(name);
                                    }
                                  });
                                },
                              ),
                          ],
                            );
                          },
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: picked.isEmpty
                              ? null
                              : () {
                                  for (final name in picked) {
                                    _addExercise(name);
                                  }
                                  Navigator.pop(context);
                                },
                          child: Text('Add ${picked.length} exercise(s)'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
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
    for (final ex in _selectedExercises) {
      final sets = int.tryParse((ex['setsController'] as TextEditingController).text) ?? 3;
      final reps = int.tryParse((ex['repsController'] as TextEditingController).text) ?? 10;
      final rest = int.tryParse((ex['restController'] as TextEditingController).text) ?? 60;
      exercises.add({
        'name': ex['name'],
        'sets': sets < 1 ? 1 : sets,
        'reps': reps < 1 ? 1 : reps,
        'restSeconds': rest < 0 ? 0 : rest,
      });
    }

    Navigator.pop(context, {
      'name': name,
      'exercises': exercises,
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingPlan != null;
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Workout Plan' : 'Create Workout Plan'),
        actions: [
          TextButton(
            onPressed: _savePlan,
            child: const Text('Save'),
          ),
        ],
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
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showExercisePicker,
                    icon: const Icon(Icons.add),
                    label: const Text('Add exercises'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _selectedExercises.isEmpty
                    ? const Center(
                        child: Text('No exercises added yet.'),
                      )
                    : AppScrollbar(
                        builder: (controller) {
                          return ReorderableListView.builder(
                            scrollController: controller,
                            buildDefaultDragHandles: false,
                            primary: false,
                            itemCount: _selectedExercises.length,
                            onReorderItem: (oldIndex, newIndex) {
                              setState(() {
                                final item = _selectedExercises.removeAt(oldIndex);
                                _selectedExercises.insert(newIndex, item);
                              });
                            },
                            itemBuilder: (context, index) {
                          final ex = _selectedExercises[index];
                          return Card(
                            key: ValueKey('${ex['name']}_$index'),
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
                                      Expanded(
                                        child: Text(
                                          ex['name'] ?? '',
                                          style: const TextStyle(fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      IconButton(
                                        onPressed: () => _removeExercise(index),
                                        icon: const Icon(Icons.close),
                                        tooltip: 'Remove',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: ex['setsController'] as TextEditingController,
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
                                          controller: ex['repsController'] as TextEditingController,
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
                                          controller: ex['restController'] as TextEditingController,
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


