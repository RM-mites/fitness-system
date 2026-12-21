import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';
import 'progress_bar.dart';
import 'soft_card.dart';

/// Reusable card for Water, Steps and Weight style trackers.
class TrackerCard extends StatelessWidget {
  const TrackerCard({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.target,
    required this.progress,
    this.onTap,
    this.onAction,
    this.actionIcon = Icons.add,
    this.actionTooltip,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String target;
  final double progress;
  final VoidCallback? onTap;
  final VoidCallback? onAction;
  final IconData actionIcon;
  final String? actionTooltip;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: DreckText.title.copyWith(fontSize: 14),
                ),
              ),
              if (onAction != null)
                RoundAction(
                  icon: actionIcon,
                  color: color,
                  onTap: onAction!,
                  tooltip: actionTooltip,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: DreckText.value.copyWith(fontSize: 16),
                ),
                TextSpan(text: ' / $target', style: DreckText.muted(context)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          DreckProgressBar(value: progress, color: color, height: 6),
        ],
      ),
    );
  }
}

class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, color: AppColors.onPrimary, size: 17),
          ),
        ),
      ),
    );
  }
}
