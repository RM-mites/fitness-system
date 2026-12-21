import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../exercise_categories.dart';
import '../exercise_styles.dart';
import '../models/exercise.dart';
import '../services/exercise_service.dart';
import '../widgets/exercise_card.dart';
import '../widgets/filter_bottom_sheet.dart';
import 'exercise_detail_screen.dart';

class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  final _service = ExerciseService();
  final _searchController = TextEditingController();

  List<Exercise> _all = [];
  Set<String> _favoriteIds = {};
  ExerciseFilters _filters = ExerciseFilters();
  String _query = '';

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final (exercises, favorites) = await (
        _service.fetchExercises(),
        _service.fetchFavoriteIds(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _all = exercises;
        _favoriteIds = favorites;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not load exercises. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<void> _refreshFavorites() async {
    try {
      final favorites = await _service.fetchFavoriteIds();
      if (mounted) setState(() => _favoriteIds = favorites);
    } catch (_) {
      // Keep the current favorites if the refresh fails.
    }
  }

  /// Main category = any primary muscle in that category (itself or one of
  /// its subcategories). Subcategory = exact primary muscle match.
  bool _matchesCategory(Exercise e) {
    final category = categoryByName(_filters.category);
    if (category == null) return true;
    final sub = _filters.subcategory;
    if (sub != null) return e.primaryMuscles.contains(sub);
    return e.primaryMuscles.any(category.muscleNames.contains);
  }

  /// Equipment filter works on the 6 generalized options. An exercise matches
  /// when ANY of its equipment falls under ANY selected option.
  bool _matchesEquipment(Exercise e) {
    final buckets = e.equipment.isEmpty
        ? {kNoEquipment}
        : e.equipment.map(equipmentBucket).toSet();
    return buckets.any(_filters.equipment.contains);
  }

  List<Exercise> get _visible {
    final q = _query.trim().toLowerCase();
    return _all.where((e) {
      if (q.isNotEmpty) {
        final inName = e.name.toLowerCase().contains(q);
        final inMuscle = e.primaryMuscles.any(
          (m) => m.toLowerCase().contains(q),
        );
        final inVariation = e.variations.any(
          (v) => v.name.toLowerCase().contains(q),
        );
        if (!inName && !inMuscle && !inVariation) return false;
      }
      if (_filters.favoritesOnly && !_favoriteIds.contains(e.id)) return false;
      if (!_matchesCategory(e)) return false;
      // An exercise matches when ANY of its variations has that level.
      if (_filters.difficulty != null &&
          !e.hasDifficulty(_filters.difficulty!)) {
        return false;
      }
      if (_filters.equipment.isNotEmpty && !_matchesEquipment(e)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _toggleFavorite(Exercise exercise) async {
    final wasFavorite = _favoriteIds.contains(exercise.id);
    setState(() {
      if (wasFavorite) {
        _favoriteIds.remove(exercise.id);
      } else {
        _favoriteIds.add(exercise.id);
      }
    });
    try {
      if (wasFavorite) {
        await _service.removeFavorite(exercise.id);
      } else {
        await _service.addFavorite(exercise.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (wasFavorite) {
          _favoriteIds.add(exercise.id);
        } else {
          _favoriteIds.remove(exercise.id);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update favorite. Please try again.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openDetail(Exercise exercise) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExerciseDetailScreen(
          exercise: exercise,
          // Opens on the level the user is filtering by (if available).
          initialDifficulty: _filters.difficulty,
        ),
      ),
    );
    // The detail screen can change favorites, so sync when coming back.
    _refreshFavorites();
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<ExerciseFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FilterBottomSheet(initial: _filters),
    );
    if (result != null) setState(() => _filters = result);
  }

  void _clearAll() {
    _searchController.clear();
    setState(() {
      _query = '';
      _filters = ExerciseFilters();
    });
  }

  // ---------- UI ----------

  Widget _searchRow() {
    final count = _filters.activeCount;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            style: TextStyle(color: AppColors.of(context).text),
            decoration: InputDecoration(
              hintText: 'Search exercises...',
              hintStyle: TextStyle(
                color: AppColors.of(context).muted,
                fontSize: 14,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: AppColors.of(context).muted,
              ),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(
                        Icons.close,
                        color: AppColors.of(context).muted,
                        size: 20,
                      ),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
              filled: true,
              fillColor: AppColors.of(context).surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: count > 0 ? kExAccent : AppColors.of(context).surfaceAlt,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _loading ? null : _openFilters,
            child: SizedBox(
              width: 50,
              height: 50,
              child: Center(
                child: Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  backgroundColor: AppColors.favorite,
                  child: Icon(
                    Icons.tune,
                    color: count > 0
                        ? AppColors.onPrimary
                        : AppColors.of(context).text,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: icon == null
            ? null
            : Icon(
                icon,
                size: 16,
                color: selected ? AppColors.onPrimary : AppColors.favorite,
              ),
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
      ),
    );
  }

  // ---------- Category navigation ----------
  // Main categories stay visible; the specific muscles of the selected one
  // show in a separate section directly underneath.

  void _selectAll() => setState(() {
    _filters.category = null;
    _filters.subcategory = null;
    _filters.favoritesOnly = false;
  });

  void _toggleFavorites() =>
      setState(() => _filters.favoritesOnly = !_filters.favoritesOnly);

  void _toggleCategory(ExerciseCategory c) => setState(() {
    // Tapping another main category replaces the subcategories;
    // tapping the selected one again goes back to everything.
    _filters.category = _filters.category == c.name ? null : c.name;
    _filters.subcategory = null;
  });

  Widget _categoryNav() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _chip(
            label: 'All',
            selected: _filters.category == null && !_filters.favoritesOnly,
            onTap: _selectAll,
          ),
          _chip(
            label: 'Favorites',
            icon: Icons.favorite,
            selected: _filters.favoritesOnly,
            onTap: _toggleFavorites,
          ),
          for (final c in kExerciseCategories)
            _chip(
              label: c.name,
              selected: _filters.category == c.name,
              onTap: () => _toggleCategory(c),
            ),
        ],
      ),
    );
  }

  Widget _subChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onSelected: (_) => onTap(),
        selectedColor: kExAccent.withValues(alpha: 0.12),
        backgroundColor: AppColors.of(context).surfaceAlt,
        side: BorderSide(color: selected ? kExAccent : Colors.transparent),
        labelStyle: TextStyle(
          color: selected ? kExAccent : AppColors.of(context).text,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }

  Widget _subSection() {
    final category = categoryByName(_filters.category);

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: (category != null && category.hasSubcategories)
            ? Padding(
                key: ValueKey('sub-${category.name}'),
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.of(context).border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.subdirectory_arrow_right,
                            size: 16,
                            color: AppColors.of(context).muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${category.name} muscles',
                            style: TextStyle(
                              color: AppColors.of(context).muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 34,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _subChip(
                              label: category.allLabel,
                              selected: _filters.subcategory == null,
                              onTap: () =>
                                  setState(() => _filters.subcategory = null),
                            ),
                            for (final sub in category.subcategories)
                              _subChip(
                                label: sub,
                                selected: _filters.subcategory == sub,
                                onTap: () =>
                                    setState(() => _filters.subcategory = sub),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : const SizedBox(
                key: ValueKey('no-sub'),
                width: double.infinity,
                height: 0,
              ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String text,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    // Scrollable so pull-to-refresh still works on empty/error states.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Icon(icon, size: 48, color: AppColors.of(context).muted),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.of(context).muted, fontSize: 14),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton(onPressed: onPressed, child: Text(buttonLabel)),
        ),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _message(
        icon: Icons.wifi_off_rounded,
        text: _error!,
        buttonLabel: 'Retry',
        onPressed: () => _load(),
      );
    }

    final items = _visible;
    if (items.isEmpty) {
      final hasFilters = _filters.isActive || _query.isNotEmpty;
      return _message(
        icon: _filters.favoritesOnly
            ? Icons.favorite_border
            : Icons.search_off_rounded,
        text: _filters.favoritesOnly && _favoriteIds.isEmpty
            ? 'No favorites yet. Tap the heart on an exercise to save it.'
            : 'No exercises match your search or filters.',
        buttonLabel: hasFilters ? 'Clear filters' : 'Refresh',
        onPressed: hasFilters ? _clearAll : () => _load(),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        bottom: 96 + MediaQuery.of(context).padding.bottom,
      ),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final e = items[i];
        return ExerciseCard(
          exercise: e,
          isFavorite: _favoriteIds.contains(e.id),
          onTap: () => _openDetail(e),
          onFavorite: () => _toggleFavorite(e),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _loading || _error != null ? null : _visible.length;

    return ColoredBox(
      color: AppColors.of(context).background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exercise Library',
              style: TextStyle(
                color: AppColors.of(context).text,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _searchRow(),
            const SizedBox(height: 12),
            _categoryNav(),
            _subSection(),
            if (shown != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  '$shown ${shown == 1 ? 'exercise' : 'exercises'}',
                  style: TextStyle(
                    color: AppColors.of(context).muted,
                    fontSize: 13,
                  ),
                ),
              )
            else
              const SizedBox(height: 10),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _load(silent: true),
                child: _body(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
