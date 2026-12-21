import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../controllers/dashboard_controller.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';
import '../widgets/input_sheets.dart';
import '../widgets/macro_tile.dart';
import '../widgets/progress_bar.dart';
import '../widgets/progress_ring.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import '../widgets/tracker_card.dart';
import '../widgets/weekly_widgets.dart';
import '../widgets/charts.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'steps_screen.dart';
import 'water_screen.dart';
import 'weight_screen.dart';

/// Main home screen (dashboard) of the app, showing the user's progress and stats.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.controller,
    this.onNotificationsTap,
  });

  final DashboardController controller;

  /// Notifications belong to another module; wire the route in here.
  final VoidCallback? onNotificationsTap;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _addWater(BuildContext context) async {
    final ml = await showAmountSheet(
      context,
      title: 'Add water',
      unit: 'ml',
      presets: const [150, 250, 330, 500],
    );
    if (ml != null) controller.addWater(ml.round());
  }

  Future<void> _updateSteps(BuildContext context) async {
    final s = await showAmountSheet(
      context,
      title: 'Update steps',
      unit: 'steps',
      initial: controller.todayRecord.steps.toDouble(),
    );
    if (s != null) controller.setSteps(s.round());
  }

  Future<void> _logWeight(BuildContext context) async {
    final kg = await showAmountSheet(
      context,
      title: 'Log weight',
      unit: 'kg',
      decimal: true,
      initial: controller.latestWeight?.kg,
    );
    if (kg != null && kg > 0) controller.addWeight(kg);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.secondary.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark
                ? 0.25
                : 0.08,
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(context)),
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildContent(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final p = controller.profile;
    final percent = (controller.overallProgress * 100).round();
    final palette = AppColors.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.fitness_center, color: palette.text, size: 30),
                const SizedBox(width: 8),
                Text(
                  'CADENCE',
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    fontSize: 20,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Notifications',
                  onPressed:
                      onNotificationsTap ??
                      () => _open(
                        context,
                        NotificationsScreen(controller: controller),
                      ),
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: palette.text,
                  ),
                ),
                GestureDetector(
                  onTap: () =>
                      _open(context, ProfileScreen(controller: controller)),
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: DreckColors.primary,
                    backgroundImage: p.avatarUrl == null
                        ? null
                        : NetworkImage(p.avatarUrl!),
                    child: p.avatarUrl == null
                        ? Text(
                            p.firstName[0],
                            style: const TextStyle(
                              color: AppColors.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${greetingFor(DateTime.now())},\n${p.firstName}! 👋',
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        controller.profile.goal.description,
                        style: TextStyle(color: palette.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                ProgressRing(
                  progress: controller.overallProgress,
                  size: 88,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$percent%',
                        style: TextStyle(
                          color: palette.text,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      Text(
                        'of goal',
                        style: TextStyle(color: palette.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final p = controller.profile;
    final r = controller.todayRecord;
    final weight = controller.latestWeight;
    final today = controller.today;

    final palette = AppColors.of(context);

    return Container(
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Calories ---
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: DreckColors.calories,
                      size: 22,
                    ),
                    const SizedBox(width: 6),
                    Text('Calories', style: DreckText.title),
                  ],
                ),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: formatInt(r.calories),
                        style: DreckText.big,
                      ),
                      TextSpan(
                        text: ' / ${formatInt(p.calorieTarget)} kcal',
                        style: DreckText.muted(context).copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                DreckProgressBar(value: controller.calorieProgress, height: 9),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // --- Macros ---
          Row(
            children: [
              Expanded(
                child: MacroTile(
                  label: 'Protein',
                  grams: r.proteinG,
                  targetGrams: p.proteinTargetG,
                  color: DreckColors.protein,
                  icon: Icons.egg_alt_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MacroTile(
                  label: 'Carbs',
                  grams: r.carbsG,
                  targetGrams: p.carbsTargetG,
                  color: DreckColors.carbs,
                  icon: Icons.grain,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: MacroTile(
                  label: 'Fats',
                  grams: r.fatsG,
                  targetGrams: p.fatsTargetG,
                  color: DreckColors.fats,
                  icon: Icons.opacity,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // --- Water + Steps ---
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TrackerCard(
                  icon: Icons.water_drop_rounded,
                  color: DreckColors.water,
                  label: 'Water',
                  value: formatLiters(r.waterMl),
                  target: '${formatLiters(p.waterTargetMl)} L',
                  progress: controller.waterProgress,
                  onTap: () =>
                      _open(context, WaterScreen(controller: controller)),
                  onAction: () => _addWater(context),
                  actionTooltip: 'Add water',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TrackerCard(
                  icon: Icons.directions_walk_rounded,
                  color: DreckColors.steps,
                  label: 'Steps',
                  value: formatInt(r.steps),
                  target: formatInt(p.stepTarget),
                  progress: controller.stepProgress,
                  onTap: () =>
                      _open(context, StepsScreen(controller: controller)),
                  onAction: () => _updateSteps(context),
                  actionIcon: Icons.edit_rounded,
                  actionTooltip: 'Update steps',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // --- Weight ---
          SoftCard(
            onTap: () => _open(context, WeightScreen(controller: controller)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.monitor_weight_outlined,
                            color: DreckColors.weight,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Current weight',
                            style: DreckText.title.copyWith(fontSize: 14),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        weight == null
                            ? 'No entry yet'
                            : '${formatDouble(weight.kg)} kg',
                        style: DreckText.big.copyWith(fontSize: 22),
                      ),
                      Text(
                        weight == null
                            ? 'Tap + to log your weight'
                            : 'Target ${formatDouble(p.targetWeightKg)} kg · ${shortDate(weight.date)}',
                        style: DreckText.muted(context),
                      ),
                    ],
                  ),
                ),
                if (controller.weightHistory.length > 1)
                  SizedBox(
                    width: 90,
                    child: MiniLineChart(
                      height: 50,
                      values: controller.weightHistory
                          .map((w) => w.kg)
                          .toList(),
                    ),
                  ),
                const SizedBox(width: 8),
                RoundAction(
                  icon: Icons.add,
                  color: DreckColors.weight,
                  tooltip: 'Log weight',
                  onTap: () => _logWeight(context),
                ),
              ],
            ),
          ),

          // --- Weekly checklist ---
          const SectionHeader('Weekly progress'),
          WeeklyChecklist(
            days: [
              for (final d in controller.weekDays)
                WeekDayStatus(
                  label: weekdayShort(d),
                  achieved:
                      !d.isAfter(today) &&
                      controller.isGoalDay(controller.recordFor(d)),
                  isToday: isSameDay(d, today),
                  isFuture: d.isAfter(today),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // --- Weekly summary ---
          WeeklySummaryCard(
            daysAchieved: controller.daysAchieved,
            daysElapsed: controller.daysElapsed,
            avgCalories: controller.avgCalories,
            avgWaterMl: controller.avgWaterMl,
            avgSteps: controller.avgSteps,
            consistency: controller.consistency,
          ),
          SizedBox(height: 96 + MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }
}
