import 'package:flutter/material.dart';

import '../theme/dreck_theme.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.actionLabel, this.onAction});
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: DreckText.title)),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: DreckText.muted(context).copyWith(
                  color: DreckColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One line in a history list: label on the left, value on the right.
class HistoryTile extends StatelessWidget {
  const HistoryTile({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    this.reached = false,
  });
  final String title;
  final String value;
  final String? subtitle;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: DreckText.body.copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Text(subtitle!, style: DreckText.muted(context)),
              ],
            ),
          ),
          Text(
            value,
            style: DreckText.body.copyWith(fontWeight: FontWeight.w700),
          ),
          if (reached) ...[
            const SizedBox(width: 8),
            const Icon(
              Icons.check_circle,
              size: 18,
              color: DreckColors.success,
            ),
          ],
        ],
      ),
    );
  }
}
