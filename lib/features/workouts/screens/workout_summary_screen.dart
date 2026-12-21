import 'package:flutter/material.dart';

import '../widgets/app_scrollbar.dart';

class WorkoutSummaryScreen extends StatelessWidget {
  final Map<String, dynamic> session;

  const WorkoutSummaryScreen({super.key, required this.session});

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }

  String _formatDateTime(dynamic value) {
    if (value is! DateTime) return '-';
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final year = value.year.toString();
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final ampm = value.hour >= 12 ? 'PM' : 'AM';
    return '$month/$day/$year $hour:$minute $ampm';
  }

  int _totalSets(List exercises) {
    int count = 0;
    for (final item in exercises) {
      final ex = Map<String, dynamic>.from(item as Map);
      count += (ex['sets'] as List? ?? []).length;
    }
    return count;
  }

  int _totalReps(List exercises) {
    int count = 0;
    for (final item in exercises) {
      final ex = Map<String, dynamic>.from(item as Map);
      for (final s in (ex['sets'] as List? ?? [])) {
        final set = Map<String, dynamic>.from(s as Map);
        count += ((set['reps'] as num?) ?? 0).toInt();
      }
    }
    return count;
  }

  Map<String, double> _volumeByUnit(List exercises) {
    double kg = 0;
    double lb = 0;
    for (final item in exercises) {
      final ex = Map<String, dynamic>.from(item as Map);
      for (final s in (ex['sets'] as List? ?? [])) {
        final set = Map<String, dynamic>.from(s as Map);
        final weight = ((set['weight'] as num?) ?? 0).toDouble();
        final reps = ((set['reps'] as num?) ?? 0).toInt();
        final unit = (set['unit'] ?? 'kg').toString();
        if (unit == 'lb') {
          lb += weight * reps;
        } else {
          kg += weight * reps;
        }
      }
    }
    return {'kg': kg, 'lb': lb};
  }

  String _formatWeight(num value, String unit) {
    final d = value.toDouble();
    if (unit == 'lb') return d.toStringAsFixed(3);
    if (d == d.roundToDouble()) return d.toStringAsFixed(0);
    return d
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatVolume(Map<String, double> volume) {
    final parts = <String>[];
    final kg = volume['kg'] ?? 0;
    final lb = volume['lb'] ?? 0;
    if (kg > 0) parts.add('${_formatWeight(kg, 'kg')} kg');
    if (lb > 0) parts.add('${_formatWeight(lb, 'lb')} lb');
    if (parts.isEmpty) return '0 kg';
    return parts.join(' + ');
  }

  @override
  Widget build(BuildContext context) {
    final exercises = (session['exercises'] as List? ?? []);
    final durationSeconds = (session['durationSeconds'] as int?) ?? 0;
    final planName = (session['planName'] ?? 'Workout').toString();
    final status = (session['status'] ?? 'completed').toString();
    final statusLabel = switch (status) {
      'expired' => 'Status: Auto-saved (expired)',
      'in_progress' => 'Status: In progress',
      _ => 'Status: Completed',
    };
    final startedAt = session['startedAt'] ?? session['date'];
    final endedAt = session['endedAt'] ?? session['date'];
    final completedSets =
        (session['completedSets'] as num?)?.toInt() ?? _totalSets(exercises);
    final totalReps =
        (session['totalReps'] as num?)?.toInt() ?? _totalReps(exercises);
    final volume = <String, double>{
      'kg':
          (session['volumeKg'] as num?)?.toDouble() ??
          _volumeByUnit(exercises)['kg'] ??
          0,
      'lb':
          (session['volumeLb'] as num?)?.toDouble() ??
          _volumeByUnit(exercises)['lb'] ??
          0,
    };
    final colorScheme = Theme.of(context).colorScheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: colorScheme.outlineVariant),
    );

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainer,
      appBar: AppBar(title: const Text('Workout Summary')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                planName,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(statusLabel, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(
                'Started: ${_formatDateTime(startedAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Ended: ${_formatDateTime(endedAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStat(
                      label: 'Exercises',
                      value: '${exercises.length}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Total Sets',
                      value: '$completedSets',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Duration',
                      value: _formatDuration(durationSeconds),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStat(
                      label: 'Total Reps',
                      value: '$totalReps',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Volume',
                      value: _formatVolume(volume),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Completed Exercises',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: exercises.isEmpty
                    ? const Center(child: Text('No completed exercises.'))
                    : AppScrollbar(
                        builder: (controller) {
                          return ListView.builder(
                            controller: controller,
                            primary: false,
                            itemCount: exercises.length,
                            itemBuilder: (context, index) {
                              final ex = Map<String, dynamic>.from(
                                exercises[index] as Map,
                              );
                              final sets = (ex['sets'] as List? ?? []);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                elevation: 2,
                                shadowColor: Colors.black26,
                                surfaceTintColor: Colors.transparent,
                                color: colorScheme.surfaceContainerLowest,
                                shape: cardShape,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ex['name']?.toString() ?? 'Exercise',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      for (int i = 0; i < sets.length; i++)
                                        Builder(
                                          builder: (context) {
                                            final set =
                                                Map<String, dynamic>.from(
                                                  sets[i] as Map,
                                                );
                                            final weight =
                                                (set['weight'] as num?) ?? 0;
                                            final reps =
                                                (set['reps'] as num?) ?? 0;
                                            final unit = (set['unit'] ?? 'kg')
                                                .toString();
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 2,
                                              ),
                                              child: Text(
                                                'Set ${i + 1}: ${_formatWeight(weight, unit)} $unit x $reps reps',
                                              ),
                                            );
                                          },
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
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 2,
      shadowColor: Colors.black26,
      surfaceTintColor: Colors.transparent,
      color: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
