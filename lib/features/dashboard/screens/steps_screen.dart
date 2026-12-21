import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';

import '../theme/dreck_theme.dart';
import '../utils/format.dart';
import '../widgets/charts.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/input_sheets.dart';
import '../widgets/progress_bar.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';

class StepsScreen extends StatelessWidget {
  const StepsScreen({super.key, required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final r = controller.todayRecord;
        final target = controller.profile.stepTarget;
        final week = controller.weekRecords;
        return DetailScaffold(
          title: 'Steps',
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatInt(r.steps),
                          style: DreckText.big.copyWith(fontSize: 34),
                        ),
                        TextSpan(
                          text: ' / ${formatInt(target)} steps',
                          style: DreckText.muted(context)
                              .copyWith(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DreckProgressBar(
                    value: controller.stepProgress,
                    color: DreckColors.steps,
                    height: 10,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    r.steps >= target
                        ? 'Daily goal reached'
                        : '${formatInt(target - r.steps)} steps to go',
                    style: DreckText.muted(context),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      label: 'Update steps',
                      icon: Icons.edit_rounded,
                      onPressed: () async {
                        final s = await showAmountSheet(
                          context,
                          title: 'Update steps',
                          unit: 'steps',
                          initial: r.steps.toDouble(),
                        );
                        if (s != null) controller.setSteps(s.round());
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SectionHeader('This week'),
            SoftCard(
              child: WeekBarChart(
                values: week.map((e) => e.steps.toDouble()).toList(),
                labels: week.map((e) => weekdayShort(e.date)).toList(),
                target: target.toDouble(),
                color: DreckColors.steps,
              ),
            ),
            const SectionHeader('History'),
            SoftCard(
              child: Column(
                children: [
                  for (final d in controller.recentRecords(14))
                    HistoryTile(
                      title: isSameDay(d.date, controller.today)
                          ? 'Today'
                          : shortDate(d.date),
                      subtitle: weekdayShort(d.date),
                      value: formatInt(d.steps),
                      reached: d.steps >= target,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
