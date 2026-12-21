import 'package:flutter/material.dart';

import '../theme/dreck_theme.dart';
import 'progress_bar.dart';

class MacroTile extends StatelessWidget {
  const MacroTile({
    super.key,
    required this.label,
    required this.grams,
    required this.targetGrams,
    required this.color,
    required this.icon,
  });

  final String label;
  final int grams;
  final int targetGrams;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: color.withAlpha(50),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 6),
          Text(label, style: DreckText.muted(context)),
          const SizedBox(height: 2),
          Text('${grams}g', style: DreckText.value.copyWith(fontSize: 16)),
          const SizedBox(height: 6),
          DreckProgressBar(
            value: targetGrams == 0 ? 0 : grams / targetGrams,
            color: color,
            height: 5,
          ),
        ],
      ),
    );
  }
}
