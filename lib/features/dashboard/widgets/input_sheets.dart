import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';
import '../utils/format.dart';

/// Bottom sheet for entering a number (water, steps, weight, targets).
/// Tapping a preset returns it immediately. Returns null if dismissed.
Future<double?> showAmountSheet(
  BuildContext context, {
  required String title,
  required String unit,
  List<num> presets = const [],
  double? initial,
  bool decimal = false,
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AmountSheet(
      title: title,
      unit: unit,
      presets: presets,
      initial: initial,
      decimal: decimal,
    ),
  );
}

class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.title,
    required this.unit,
    required this.presets,
    required this.initial,
    required this.decimal,
  });
  final String title, unit;
  final List<num> presets;
  final double? initial;
  final bool decimal;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  late final _c = TextEditingController(
    text: widget.initial == null ? '' : formatDouble(widget.initial!),
  );
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = double.tryParse(_c.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0) {
      setState(() => _error = 'Enter a valid number');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: DreckText.title.copyWith(fontSize: 18)),
          if (widget.presets.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in widget.presets)
                  ActionChip(
                    label: Text(
                      '+${formatDouble(p.toDouble())} ${widget.unit}',
                    ),
                    backgroundColor: DreckColors.primarySoft,
                    side: BorderSide.none,
                    onPressed: () => Navigator.pop(context, p.toDouble()),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _c,
            autofocus: widget.presets.isEmpty,
            keyboardType: TextInputType.numberWithOptions(
              decimal: widget.decimal,
            ),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: widget.presets.isEmpty ? 'Amount' : 'Custom amount',
              suffixText: widget.unit,
              errorText: _error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: DreckColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _submit,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
