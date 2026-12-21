import 'package:flutter/material.dart';

import '../data/workout_repository.dart';
import '../widgets/app_scrollbar.dart';
import 'workout_summary_screen.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  final List<Map<String, dynamic>> history;
  final WorkoutRepository repository;

  const WorkoutHistoryScreen({
    super.key,
    required this.history,
    required this.repository,
  });

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final ampm = date.hour >= 12 ? 'PM' : 'AM';
    return '$month/$day/$year $hour:$minute $ampm';
  }

  String _formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    }
    return '${seconds}s';
  }

  int _totalSets(Map<String, dynamic> session) {
    final stored = (session['completedSets'] as num?)?.toInt();
    if (stored != null) return stored;
    final exercises = (session['exercises'] as List? ?? []);
    int count = 0;
    for (final item in exercises) {
      final ex = Map<String, dynamic>.from(item as Map);
      count += (ex['sets'] as List? ?? []).length;
    }
    return count;
  }

  int _totalReps(Map<String, dynamic> session) {
    final stored = (session['totalReps'] as num?)?.toInt();
    if (stored != null) return stored;
    final exercises = (session['exercises'] as List? ?? []);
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

  Future<void> _confirmDeleteSession(int index) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Session'),
          content: const Text(
            'Delete this workout session? This cannot be undone.',
          ),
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

    if (shouldDelete == true && mounted) {
      try {
        await widget.repository.deleteSession(
          widget.history[index]['id'] as String,
        );
        if (mounted) {
          setState(() {
            widget.history.removeAt(index);
          });
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete workout session: $error')),
          );
        }
      }
    }
  }

  Future<void> _confirmClearAll() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Clear All Sessions'),
          content: const Text(
            'Clear all workout history? This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Clear All'),
            ),
          ],
        );
      },
    );

    if (shouldClear == true && mounted) {
      try {
        await widget.repository.clearHistory();
        if (mounted) setState(widget.history.clear);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not clear workout history: $error')),
          );
        }
      }
    }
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
      appBar: AppBar(
        title: const Text('Workout History'),
        actions: [
          if (widget.history.isNotEmpty)
            TextButton(
              onPressed: _confirmClearAll,
              child: const Text('Clear All'),
            ),
        ],
      ),
      body: SafeArea(
        child: widget.history.isEmpty
            ? const Center(child: Text('No completed workouts yet.'))
            : AppScrollbar(
                builder: (controller) {
                  return ListView.builder(
                    controller: controller,
                    primary: false,
                    padding: const EdgeInsets.all(16),
                    itemCount: widget.history.length,
                    itemBuilder: (context, index) {
                      final session = widget.history[index];
                      final date = session['date'] is DateTime
                          ? session['date'] as DateTime
                          : DateTime.now();
                      final planName = (session['planName'] ?? 'Workout')
                          .toString();
                      final durationSeconds =
                          (session['durationSeconds'] as int?) ?? 0;
                      final exercises = (session['exercises'] as List? ?? []);
                      final status = (session['status'] ?? 'completed')
                          .toString();
                      final statusLabel = switch (status) {
                        'expired' => ' • Auto-saved',
                        'in_progress' => ' • In progress',
                        _ => '',
                      };
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        shadowColor: Colors.black26,
                        surfaceTintColor: Colors.transparent,
                        color: colorScheme.surfaceContainerLowest,
                        shape: cardShape,
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          title: Text(
                            planName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${_formatDate(date)}$statusLabel\n'
                              '${exercises.length} exercises • ${_totalSets(session)} sets • ${_totalReps(session)} reps • ${_formatDuration(durationSeconds)}',
                            ),
                          ),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Delete session',
                                onPressed: () => _confirmDeleteSession(index),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    WorkoutSummaryScreen(session: session),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
