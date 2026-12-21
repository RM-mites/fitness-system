import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../theme/dreck_theme.dart';

/// Simple line chart with soft fill; the last point is highlighted.
class MiniLineChart extends StatelessWidget {
  const MiniLineChart({
    super.key,
    required this.values,
    this.color = DreckColors.primary,
    this.targetLine,
    this.height = 120,
  });

  final List<double> values;
  final Color color;
  final double? targetLine;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(values, color, targetLine)),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.values, this.color, this.target);
  final List<double> values;
  final Color color;
  final double? target;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const pad = 10.0;
    final all = [...values, ?target];
    var lo = all.reduce(math.min), hi = all.reduce(math.max);
    if (hi - lo < 0.5) {
      hi += 0.5;
      lo -= 0.5;
    }
    final w = size.width - pad * 2, h = size.height - pad * 2;
    Offset pt(int i) {
      final x = values.length == 1 ? w / 2 : i / (values.length - 1) * w;
      final y = (hi - values[i]) / (hi - lo) * h;
      return Offset(pad + x, pad + y);
    }

    if (target != null) {
      final y = pad + (hi - target!) / (hi - lo) * h;
      canvas.drawLine(
        Offset(pad, y),
        Offset(size.width - pad, y),
        Paint()
          ..color = AppColors.light.muted.withAlpha(90)
          ..strokeWidth = 1,
      );
    }

    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }

    final fill = Path.from(line)
      ..lineTo(pt(values.length - 1).dx, size.height)
      ..lineTo(pt(0).dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(60), color.withAlpha(0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(pt(i), 3, Paint()..color = color);
    }
    final last = pt(values.length - 1);
    canvas.drawCircle(last, 6, Paint()..color = Colors.white);
    canvas.drawCircle(
      last,
      6,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values || old.color != color || old.target != target;
}

/// Bars for a short series (e.g. the last 7 days). Bars that reach the
/// target are drawn in full colour, the rest are faded.
class WeekBarChart extends StatelessWidget {
  const WeekBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.target,
    required this.color,
    this.height = 120,
  });

  final List<double> values;
  final List<String> labels;
  final double target;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final maxV = math.max(target, values.fold<double>(0, math.max));
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: maxV == 0
                              ? 0.02
                              : (values[i] / maxV).clamp(0.02, 1.0),
                          widthFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: values[i] >= target
                                  ? color
                                  : color.withAlpha(100),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      labels[i],
                      style: DreckText.muted(context).copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
