import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';
import '../widgets/charts.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/input_sheets.dart';
import '../widgets/progress_ring.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';

class WaterScreen extends StatelessWidget {
  const WaterScreen({super.key, required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final r = controller.todayRecord;
        final target = controller.profile.waterTargetMl;
        final week = controller.recentRecords(7).reversed.toList();
        return DetailScaffold(
          title: 'Water',
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ProgressRing(
                    progress: controller.waterProgress,
                    size: 150,
                    strokeWidth: 12,
                    color: DreckColors.water,
                    trackColor: AppColors.of(context).border,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${formatLiters(r.waterMl)} L',
                          style: DreckText.big,
                        ),
                        Text(
                          'of ${formatLiters(target)} L',
                          style: DreckText.muted(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'Add a glass (250 ml)',
                          icon: Icons.local_drink_rounded,
                          onPressed: () => controller.addWater(250),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () async {
                          final ml = await showAmountSheet(
                            context,
                            title: 'Add water',
                            unit: 'ml',
                            presets: const [150, 330, 500, 750],
                          );
                          if (ml != null) controller.addWater(ml.round());
                        },
                        child: const Text('Custom'),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: () async {
                      final ml = await showAmountSheet(
                        context,
                        title: "Correct today's total",
                        unit: 'ml',
                        initial: r.waterMl.toDouble(),
                      );
                      if (ml != null) controller.setWater(ml.round());
                    },
                    child: const Text("Correct today's total"),
                  ),
                ],
              ),
            ),
            const SectionHeader('Last 7 days'),
            SoftCard(
              child: WeekBarChart(
                values: week.map((e) => e.waterMl.toDouble()).toList(),
                labels: week.map((e) => weekdayShort(e.date)).toList(),
                target: target.toDouble(),
                color: DreckColors.water,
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
                      value: '${formatInt(d.waterMl)} ml',
                      reached: d.waterMl >= target,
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
