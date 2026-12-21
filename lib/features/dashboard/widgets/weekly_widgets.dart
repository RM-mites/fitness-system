import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';
import 'progress_bar.dart';
import 'soft_card.dart';

class WeekDayStatus {
  const WeekDayStatus({
    required this.label,
    required this.achieved,
    required this.isToday,
    required this.isFuture,
  });
  final String label;
  final bool achieved;
  final bool isToday;
  final bool isFuture;
}

/// Mon–Sun row of check circles.
class WeeklyChecklist extends StatelessWidget {
  const WeeklyChecklist({super.key, required this.days});
  final List<WeekDayStatus> days;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [for (final d in days) _DayDot(day: d)],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.day});
  final WeekDayStatus day;

  @override
  Widget build(BuildContext context) {
    final Widget dot;
    if (day.achieved) {
      dot = const CircleAvatar(
        radius: 14,
        backgroundColor: DreckColors.success,
        child: Icon(Icons.check, size: 16, color: AppColors.onPrimary),
      );
    } else {
      final palette = AppColors.of(context);
      dot = Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: day.isFuture ? palette.border : Colors.transparent,
          border: day.isFuture
              ? null
              : Border.all(
                  color: day.isToday ? DreckColors.primary : palette.border,
                  width: 2,
                ),
        ),
      );
    }
    return Column(
      children: [
        dot,
        const SizedBox(height: 6),
        Text(
          day.label,
          style: DreckText.muted(context).copyWith(
            fontWeight: day.isToday ? FontWeight.w800 : FontWeight.w500,
            color: day.isToday
                ? DreckColors.primary
                : AppColors.of(context).muted,
          ),
        ),
      ],
    );
  }
}

class WeeklySummaryCard extends StatelessWidget {
  const WeeklySummaryCard({
    super.key,
    required this.daysAchieved,
    required this.daysElapsed,
    required this.avgCalories,
    required this.avgWaterMl,
    required this.avgSteps,
    required this.consistency,
  });

  final int daysAchieved;
  final int daysElapsed;
  final double avgCalories;
  final double avgWaterMl;
  final double avgSteps;
  final double consistency;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$daysAchieved of $daysElapsed days on target',
                  style: DreckText.title,
                ),
              ),
              Text(
                '${(consistency * 100).round()}%',
                style: DreckText.value.copyWith(color: DreckColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DreckProgressBar(value: consistency, color: DreckColors.primary),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(
                label: 'Avg calories',
                value: '${formatInt(avgCalories)} kcal',
              ),
              _Stat(
                label: 'Avg water',
                value: '${formatLiters(avgWaterMl.round())} L',
              ),
              _Stat(label: 'Avg steps', value: formatInt(avgSteps)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: DreckText.muted(context)),
        const SizedBox(height: 2),
        Text(
          value,
          style: DreckText.body.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}
