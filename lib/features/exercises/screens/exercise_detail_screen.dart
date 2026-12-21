import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

import '../exercise_categories.dart';
import '../exercise_styles.dart';
import '../models/exercise.dart';
import '../services/exercise_service.dart';
import '../widgets/exercise_card.dart';
import '../widgets/suggested_starting_weight_guide.dart';

class ExerciseDetailScreen extends StatefulWidget {
  final Exercise exercise;

  /// Level to open first (e.g. the difficulty filter that was active).
  /// Ignored if this exercise has no variation for it.
  final String? initialDifficulty;

  const ExerciseDetailScreen({
    super.key,
    required this.exercise,
    this.initialDifficulty,
  });

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  final _service = ExerciseService();

  bool _isFavorite = false;
  bool _busy = false;
  bool _loadingExtras = true;
  List<Exercise> _alternatives = [];

  /// Selected difficulty level (null only for old exercises without levels).
  String? _level;

  Exercise get _exercise => widget.exercise;

  ExerciseVariation? get _variation =>
      _level == null ? null : _exercise.variationFor(_level!);

  @override
  void initState() {
    super.initState();
    _level = _pickLevel();
    _load();
  }

  String? _pickLevel() {
    final levels = _exercise.difficulties;
    if (levels.isEmpty) return null;
    final wanted = widget.initialDifficulty;
    if (wanted != null && levels.contains(wanted)) return wanted;
    if (levels.contains('intermediate')) return 'intermediate';
    return levels.first;
  }

  Future<void> _load() async {
    try {
      final (fav, alts) = await (
        _service.isFavorite(_exercise.id),
        _service.fetchAlternatives(_exercise.id),
      ).wait;
      if (!mounted) return;
      setState(() {
        _isFavorite = fav;
        _alternatives = alts;
        _loadingExtras = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingExtras = false);
    }
  }

  Future<void> _toggleFavorite() async {
    if (_busy) return;
    _busy = true;
    final wasFavorite = _isFavorite;
    setState(() => _isFavorite = !wasFavorite);
    try {
      if (wasFavorite) {
        await _service.removeFavorite(_exercise.id);
      } else {
        await _service.addFavorite(_exercise.id);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isFavorite = wasFavorite);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update favorite. Please try again.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      _busy = false;
    }
  }

  // ---------- Small building blocks ----------

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppColors.of(context).text,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _pill(String label, {bool filled = false, Color? color}) {
    final c = color ?? kExAccent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? AppColors.onPrimary : c,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.of(context).muted,
                fontSize: 13.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: AppColors.of(context).text,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bodyText(String text) {
    return Text(
      text,
      style: TextStyle(
        color: AppColors.of(context).text,
        fontSize: 14.5,
        height: 1.5,
      ),
    );
  }

  Widget _numberedSteps(List<String> steps) {
    if (steps.length == 1) return _bodyText(steps.first);
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: kExAccent.withValues(alpha: 0.12),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: kExAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    steps[i],
                    style: TextStyle(
                      color: AppColors.of(context).text,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bullets(List<String> items, IconData icon, Color color) {
    return Column(
      children: [
        for (final t in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t,
                    style: TextStyle(
                      color: AppColors.of(context).text,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _levelChip(String level) {
    final selected = _level == level;
    return ChoiceChip(
      label: Text(capitalize(level)),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _level = level),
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

  // ---------- Variation content ----------

  List<Widget> _variationSections(ExerciseVariation v) {
    final steps = v.steps;
    final tips = v.tips;
    final mistakes = v.mistakes;
    final prescription = v.prescription;

    return [
      _section(
        v.name,
        prescription == null
            ? const SizedBox.shrink()
            : Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kExAccent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.repeat, color: kExAccent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        prescription,
                        style: TextStyle(
                          color: AppColors.of(context).text,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      if (steps.isNotEmpty) _section('How to do it', _numberedSteps(steps)),
      if (tips.isNotEmpty)
        _section(
          'Form tips',
          _bullets(tips, Icons.check_circle, difficultyColor('beginner')),
        ),
      if (mistakes.isNotEmpty)
        _section(
          'Common mistakes',
          _bullets(mistakes, Icons.cancel, difficultyColor('advanced')),
        ),
    ];
  }

  /// Old exercises that have no variations yet keep the previous layout.
  List<Widget> _legacySections() {
    final steps = splitLines(_exercise.instructions)
        .where((l) => !l.startsWith('Recommended:'))
        .toList();
    return [
      if (steps.isNotEmpty) _section('How to do it', _numberedSteps(steps)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final v = _variation;
    final hasVariations = _exercise.variations.isNotEmpty;
    final group = _exercise.primaryMuscles.isEmpty
        ? null
        : categoryOfMuscle(_exercise.primaryMuscles.first);
    // One cover image per BASE exercise: every difficulty level shares it.
    final imageUrl = _exercise.imageUrl;

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppBar(
        backgroundColor: AppColors.of(context).surface,
        surfaceTintColor: AppColors.of(context).surface,
        foregroundColor: AppColors.of(context).text,
        elevation: 0,
        title: const Text(
          'Exercise',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: _isFavorite ? 'Remove favorite' : 'Add favorite',
            onPressed: _toggleFavorite,
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? kExFav : AppColors.of(context).muted,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: LayoutBuilder(
                builder: (context, c) => ExerciseImage(
                  url: imageUrl,
                  width: c.maxWidth,
                  height: c.maxHeight,
                  radius: 20,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _exercise.name,
              style: TextStyle(
                color: AppColors.of(context).text,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!hasVariations && _exercise.difficulty != null)
                  _pill(
                    capitalize(_exercise.difficulty!),
                    filled: true,
                    color: difficultyColor(_exercise.difficulty),
                  ),
                for (final e in _exercise.equipment)
                  _pill(e, color: AppColors.of(context).muted),
              ],
            ),

            if ((_exercise.description ?? '').trim().isNotEmpty)
              _section('About', _bodyText(_exercise.description!.trim())),

            // Difficulty selector (only when there is more than one level).
            if (_exercise.variations.length > 1)
              _section(
                'Difficulty',
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final lvl in _exercise.difficulties) _levelChip(lvl),
                  ],
                ),
              )
            else if (_exercise.variations.length == 1)
              _section(
                'Difficulty',
                Align(
                  alignment: Alignment.centerLeft,
                  child: _pill(
                    capitalize(_exercise.variations.first.difficulty),
                    filled: true,
                    color: difficultyColor(
                      _exercise.variations.first.difficulty,
                    ),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SuggestedStartingWeightGuide(
                exercise: _exercise,
                difficulty: _level,
              ),
            ),

            if (v != null) ..._variationSections(v) else ..._legacySections(),

            if (_exercise.primaryMuscles.isNotEmpty ||
                _exercise.secondaryMuscles.isNotEmpty)
              _section(
                'Muscles worked',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (group != null) _infoRow('Muscle group', group.name),
                    if (_exercise.primaryMuscles.isNotEmpty)
                      _infoRow(
                        'Target muscle',
                        _exercise.primaryMuscles.join(', '),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in _exercise.primaryMuscles)
                          _pill('$m · Primary', filled: true),
                        for (final m in _exercise.secondaryMuscles)
                          _pill('$m · Secondary'),
                      ],
                    ),
                  ],
                ),
              ),

            if (_loadingExtras)
              const Padding(
                padding: EdgeInsets.only(top: 28),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_alternatives.isNotEmpty)
              _section(
                'Alternatives',
                Column(
                  children: [
                    for (final alt in _alternatives)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ExerciseCard(
                          exercise: alt,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ExerciseDetailScreen(
                                exercise: alt,
                                initialDifficulty: _level,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
