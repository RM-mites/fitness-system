import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../models/fitness_goal.dart';
import '../models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';
import '../widgets/charts.dart';
import '../widgets/input_sheets.dart';
import '../widgets/progress_bar.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import 'weight_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.controller});
  final DashboardController controller;

  Future<void> _editInfo(BuildContext context) async {
    final p = controller.profile;
    final name = TextEditingController(text: p.name);
    final email = TextEditingController(text: p.email);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit personal info'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      controller.updateProfile(
        p.copyWith(name: name.text.trim(), email: email.text.trim()),
      );
    }
    name.dispose();
    email.dispose();
  }

  Future<void> _editTarget(
    BuildContext context, {
    required String title,
    required String unit,
    required double current,
    required void Function(int) onSave,
  }) async {
    final v = await showAmountSheet(
      context,
      title: title,
      unit: unit,
      initial: current,
    );
    if (v != null && v > 0) onSave(v.round());
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final p = controller.profile;
          return Scaffold(
            backgroundColor: AppColors.of(context).background,
            appBar: AppBar(
              backgroundColor: AppColors.of(context).background,
              scrolledUnderElevation: 0,
              title: Text('Account', style: DreckText.title),
              actions: [
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () =>
                      DefaultTabController.of(context).animateTo(2),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.12,
                        ),
                        backgroundImage: p.avatarUrl == null
                            ? null
                            : NetworkImage(p.avatarUrl!),
                        child: p.avatarUrl == null
                            ? Text(
                                p.firstName[0].toUpperCase(),
                                style: DreckText.big.copyWith(
                                  color: DreckColors.primary,
                                  fontSize: 25,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.name,
                        style: DreckText.title.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(p.email, style: DreckText.muted(context)),
                    ],
                  ),
                ),
                TabBar(
                  labelColor: DreckColors.primary,
                  unselectedLabelColor: AppColors.of(context).muted,
                  indicatorColor: DreckColors.primary,
                  tabs: const [
                    Tab(text: 'Progress'),
                    Tab(text: 'Goals'),
                    Tab(text: 'Settings'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _progressTab(context, p),
                      _goalsTab(context, p),
                      _settingsTab(context, p),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _progressTab(BuildContext context, UserProfile profile) {
    final latest = controller.latestWeight;
    final history = controller.weightHistory;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        SectionHeader(
          'Weight progress',
          actionLabel: 'View all',
          onAction: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => WeightScreen(controller: controller),
            ),
          ),
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Mini(
                      label: 'Current',
                      value: latest == null
                          ? '--'
                          : '${formatDouble(latest.kg)} kg',
                    ),
                  ),
                  Expanded(
                    child: _Mini(
                      label: 'Target',
                      value: '${formatDouble(profile.targetWeightKg)} kg',
                    ),
                  ),
                  Expanded(
                    child: _Mini(
                      label: 'Progress',
                      value: '${(controller.weightProgress * 100).round()}%',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (history.length > 1)
                MiniLineChart(
                  values: history.map((w) => w.kg).toList(),
                  targetLine: profile.targetWeightKg,
                  height: 130,
                )
              else
                Text(
                  'Log your weight to see your progress chart.',
                  style: DreckText.muted(context),
                ),
              const SizedBox(height: 12),
              DreckProgressBar(value: controller.weightProgress),
            ],
          ),
        ),
        const SectionHeader('Your current goal'),
        SoftCard(
          child: Row(
            children: [
              const Icon(Icons.flag_rounded, color: DreckColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.goal.label, style: DreckText.title),
                    const SizedBox(height: 3),
                    Text(
                      profile.goal.description,
                      style: DreckText.muted(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _goalsTab(BuildContext context, UserProfile profile) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const SectionHeader('Fitness goal'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final goal in FitnessGoal.values)
                    ChoiceChip(
                      label: Text(goal.label),
                      selected: profile.goal == goal,
                      selectedColor: AppColors.primary.withValues(alpha: 0.12),
                      onSelected: (_) => controller.updateProfile(
                        profile.copyWith(goal: goal),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(profile.goal.description, style: DreckText.muted(context)),
            ],
          ),
        ),
        const SectionHeader('Daily targets'),
        SoftCard(
          child: Column(
            children: [
              _TargetRow(
                icon: Icons.local_fire_department_rounded,
                color: DreckColors.calories,
                label: 'Calories',
                value: '${formatInt(profile.calorieTarget)} kcal',
                onTap: () => _editTarget(
                  context,
                  title: 'Daily calories',
                  unit: 'kcal',
                  current: profile.calorieTarget.toDouble(),
                  onSave: (v) => controller.updateProfile(
                    profile.copyWith(calorieTarget: v),
                  ),
                ),
              ),
              _TargetRow(
                icon: Icons.water_drop_rounded,
                color: DreckColors.water,
                label: 'Water',
                value: '${formatInt(profile.waterTargetMl)} ml',
                onTap: () => _editTarget(
                  context,
                  title: 'Daily water',
                  unit: 'ml',
                  current: profile.waterTargetMl.toDouble(),
                  onSave: (v) => controller.updateProfile(
                    profile.copyWith(waterTargetMl: v),
                  ),
                ),
              ),
              _TargetRow(
                icon: Icons.directions_walk_rounded,
                color: DreckColors.steps,
                label: 'Steps',
                value: formatInt(profile.stepTarget),
                onTap: () => _editTarget(
                  context,
                  title: 'Daily steps',
                  unit: 'steps',
                  current: profile.stepTarget.toDouble(),
                  onSave: (v) =>
                      controller.updateProfile(profile.copyWith(stepTarget: v)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settingsTab(BuildContext context, UserProfile profile) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        const SectionHeader('Personal information'),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Mini(label: 'Name', value: profile.name),
              const SizedBox(height: 14),
              _Mini(label: 'Email', value: profile.email),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _editInfo(context),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit personal info'),
              ),
            ],
          ),
        ),
        const SectionHeader('Appearance'),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeModeScope.of(context),
            builder: (context, mode, _) {
              final isDark = mode == ThemeMode.dark ||
                  (mode == ThemeMode.system &&
                      Theme.of(context).brightness == Brightness.dark);
              return SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  isDark ? Icons.dark_mode : Icons.light_mode,
                  color: AppColors.primary,
                ),
                title: const Text('Dark mode', style: DreckText.body),
                value: isDark,
                onChanged: (enabled) => ThemeModeScope.of(context).setMode(
                  enabled ? ThemeMode.dark : ThemeMode.light,
                ),
              );
            },
          ),
        ),
        const SectionHeader('Account'),
        SoftCard(
          child: Text(
            'Your account details are filled from your signed-in account.',
            style: DreckText.muted(context),
          ),
        ),
      ],
    );
  }
}

class _TargetRow extends StatelessWidget {
  const _TargetRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label, value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: DreckText.body)),
            Text(
              value,
              style: DreckText.body.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right,
              color: AppColors.of(context).muted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: DreckText.muted(context)),
      Text(value, style: DreckText.value),
    ],
  );
}
