import 'package:flutter/material.dart';

import '../controllers/dashboard_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    final notifications = [
      _ProgressNotification(
        icon: Icons.local_fire_department_rounded,
        color: DreckColors.calories,
        title: controller.calorieProgress >= 1
            ? 'Great job!'
            : 'Calories update',
        message: controller.calorieProgress >= 1
            ? 'You hit your daily calorie goal.'
            : 'You’re ${(controller.calorieProgress * 100).round()}% towards '
                  'your daily calorie goal '
                  '(${formatInt(controller.todayRecord.calories)} of '
                  '${formatInt(controller.profile.calorieTarget)} kcal).',
      ),
      _ProgressNotification(
        icon: Icons.water_drop_rounded,
        color: DreckColors.water,
        title: controller.waterProgress >= 1
            ? 'Hydration goal reached'
            : 'Water reminder',
        message: controller.waterProgress >= 1
            ? 'You reached your water target for today.'
            : 'You’re ${(controller.waterProgress * 100).round()}% towards '
                  'your daily water goal '
                  '(${formatInt(controller.todayRecord.waterMl)} of '
                  '${formatInt(controller.profile.waterTargetMl)} ml).',
      ),
      _ProgressNotification(
        icon: Icons.directions_walk_rounded,
        color: DreckColors.steps,
        title: controller.stepProgress >= 1
            ? 'Step goal reached'
            : 'Activity reminder',
        message: controller.stepProgress >= 1
            ? 'You reached your step target for today.'
            : 'Keep moving towards your daily step goal '
                  '(${formatInt(controller.todayRecord.steps)} of '
                  '${formatInt(controller.profile.stepTarget)} steps).',
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppBar(
        backgroundColor: AppColors.of(context).background,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text('Notifications', style: DreckText.title),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text('Today', style: DreckText.big.copyWith(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            'Updates based on your daily progress',
            style: DreckText.muted(context).copyWith(fontSize: 13),
          ),
          const SizedBox(height: 18),
          for (final notification in notifications) ...[
            _NotificationCard(notification: notification),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _ProgressNotification {
  const _ProgressNotification({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification});

  final _ProgressNotification notification;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.of(context).border,
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: notification.color.withAlpha(24),
            child: Icon(notification.icon, color: notification.color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,
                        style: DreckText.title.copyWith(fontSize: 14),
                      ),
                    ),
                    Text(
                      'Today',
                      style: DreckText.muted(context).copyWith(fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(notification.message, style: DreckText.muted(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
