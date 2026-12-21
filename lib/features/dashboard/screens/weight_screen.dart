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

class WeightScreen extends StatelessWidget {
  const WeightScreen({super.key, required this.controller});
  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = controller.profile;
        final history = controller.weightHistory;
        final latest = controller.latestWeight;
        final change = latest == null ? 0.0 : latest.kg - p.startWeightKg;

        return DetailScaffold(
          title: 'Weight',
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Current', style: DreckText.muted(context)),
                            Text(
                              latest == null
                                  ? '--'
                                  : '${formatDouble(latest.kg)} kg',
                              style: DreckText.big.copyWith(fontSize: 32),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Target', style: DreckText.muted(context)),
                          Text(
                            '${formatDouble(p.targetWeightKg)} kg',
                            style: DreckText.value,
                          ),
                          Text(
                            '${change > 0 ? '+' : ''}${formatDouble(change)} kg since start',
                            style: DreckText.muted(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DreckProgressBar(value: controller.weightProgress, height: 9),
                  const SizedBox(height: 6),
                  Text(
                    '${(controller.weightProgress * 100).round()}% of the way to your target',
                    style: DreckText.muted(context),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: 'Log weight',
                          onPressed: () async {
                            final kg = await showAmountSheet(
                              context,
                              title: 'Log weight',
                              unit: 'kg',
                              decimal: true,
                              initial: latest?.kg,
                            );
                            if (kg != null && kg > 0) controller.addWeight(kg);
                          },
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
                          final kg = await showAmountSheet(
                            context,
                            title: 'Target weight',
                            unit: 'kg',
                            decimal: true,
                            initial: p.targetWeightKg,
                          );
                          if (kg != null && kg > 0) {
                            controller.setTargetWeight(kg);
                          }
                        },
                        child: const Text('Set target'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SectionHeader('Progress'),
            SoftCard(
              child: history.length < 2
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Log at least two entries to see your chart.',
                        style: DreckText.muted(context),
                      ),
                    )
                  : MiniLineChart(
                      height: 150,
                      values: history.map((w) => w.kg).toList(),
                      targetLine: p.targetWeightKg,
                    ),
            ),
            const SectionHeader('History'),
            SoftCard(
              child: Column(
                children: [
                  for (final w in history.reversed)
                    HistoryTile(
                      title: shortDate(w.date),
                      subtitle: weekdayShort(w.date),
                      value: '${formatDouble(w.kg)} kg',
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
