import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../exercise_categories.dart';
import '../exercise_styles.dart';

// ---------- Equipment options ----------
// The filter shows these 6 generalized options. Every equipment_name coming
// from the database is mapped into one of them by equipmentBucket().

const String kNoEquipment = 'No Equipment';

const List<String> kEquipmentOptions = [
  kNoEquipment,
  'Dumbbells',
  'Barbell',
  'Resistance Bands',
  'Machine',
  'Other equipment',
];

/// Maps a raw equipment_name (e.g. "Cable Machine", "Bodyweight") to one of
/// [kEquipmentOptions].
String equipmentBucket(String name) {
  final n = name.toLowerCase();
  if (n.contains('no equipment') ||
      n.contains('bodyweight') ||
      n.contains('body weight') ||
      n == 'none') {
    return kNoEquipment;
  }
  if (n.contains('dumbbell')) return 'Dumbbells';
  if (n.contains('barbell')) return 'Barbell';
  if (n.contains('band')) return 'Resistance Bands';
  if (n.contains('machine')) return 'Machine';
  return 'Other equipment';
}

/// Holds every active filter of the Exercise Library.
class ExerciseFilters {
  String? category; // level 1: main muscle group (e.g. Chest)
  String? subcategory; // level 2: specific muscle (e.g. Upper Chest)
  String? difficulty; // beginner | intermediate | advanced
  Set<String> equipment; // values of kEquipmentOptions (match any)
  bool favoritesOnly;

  ExerciseFilters({
    this.category,
    this.subcategory,
    this.difficulty,
    Set<String>? equipment,
    this.favoritesOnly = false,
  }) : equipment = equipment ?? <String>{};

  ExerciseFilters clone() => ExerciseFilters(
    category: category,
    subcategory: subcategory,
    difficulty: difficulty,
    equipment: {...equipment},
    favoritesOnly: favoritesOnly,
  );

  /// Number shown on the filter button badge. Muscle group and Favorites are
  /// not counted because they are already visible as the selected chip.
  int get activeCount => (difficulty != null ? 1 : 0) + equipment.length;

  /// True when anything at all narrows the list (used for "Clear filters").
  bool get isActive => activeCount > 0 || category != null || favoritesOnly;
}

class FilterBottomSheet extends StatefulWidget {
  final ExerciseFilters initial;

  const FilterBottomSheet({super.key, required this.initial});

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  late ExerciseFilters _f;

  static const _difficulties = ['beginner', 'intermediate', 'advanced'];

  @override
  void initState() {
    super.initState();
    _f = widget.initial.clone();
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: kExAccent,
      backgroundColor: AppColors.of(context).surfaceAlt,
      side: BorderSide.none,
      labelStyle: TextStyle(
        color: selected ? AppColors.onPrimary : AppColors.of(context).text,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppColors.of(context).text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.of(context).border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Filters',
                  style: TextStyle(
                    color: AppColors.of(context).text,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _f.category = null;
                  _f.subcategory = null;
                  _f.difficulty = null;
                  _f.equipment.clear();
                }),
                child: const Text('Reset'),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section(
                    'Muscle Group',
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in kExerciseCategories)
                          _chip(
                            label: c.name,
                            selected: _f.category == c.name,
                            onTap: () => setState(() {
                              _f.category = _f.category == c.name
                                  ? null
                                  : c.name;
                              // A new group means the old specific muscle
                              // no longer applies.
                              _f.subcategory = null;
                            }),
                          ),
                      ],
                    ),
                  ),
                  _section(
                    'Difficulty Level',
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in _difficulties)
                          _chip(
                            label: capitalize(d),
                            selected: _f.difficulty == d,
                            onTap: () => setState(
                              () =>
                                  _f.difficulty = _f.difficulty == d ? null : d,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _section(
                    'Equipment',
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in kEquipmentOptions)
                          _chip(
                            label: e,
                            selected: _f.equipment.contains(e),
                            onTap: () => setState(() {
                              if (!_f.equipment.add(e)) {
                                _f.equipment.remove(e);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, _f),
              style: ElevatedButton.styleFrom(
                backgroundColor: kExAccent,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              child: const Text(
                'Apply Filters',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
