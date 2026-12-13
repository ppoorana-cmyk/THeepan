import 'dart:math' as math;

import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../models/measurement.dart';

/// A simple line chart of the user's readings (SRS 3.6). It labels the unit
/// and time range, leaves gaps where no readings were recorded, and draws no
/// "normal range" or other interpretation.
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.series, required this.title});
  final ChartSeries series;
  final String title;

  String _summary() {
    final f = DateFormat.yMMMd();
    final range =
        '${f.format(series.start.toLocal())} to '
        '${f.format(series.end.toLocal())}';
    if (series.points.isEmpty) return '$title: no readings from $range.';
    final u = series.unit;
    final vals = series.points.map((p) => p.value);
    final lo = vals.reduce(math.min), hi = vals.reduce(math.max);
    final gaps = series.gaps.isEmpty
        ? ''
        : ' ${series.gaps.length} stretch'
              '${series.gaps.length == 1 ? '' : 'es'} with no readings.';
    final n = series.points.length;
    final values = n == 1
        ? 'value ${u.format(lo)}'
        : 'lowest ${u.format(lo)}, highest ${u.format(hi)}';
    return '$title in ${u.symbol}: $n reading${n == 1 ? '' : 's'} from '
        '$range, $values.$gaps';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = DateFormat.MMMd();
    return Semantics(
      label: _summary(),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title (${series.unit.symbol})',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 200,
            child: series.points.isEmpty
                ? Center(
                    child: Text(
                      'No readings in this period',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : CustomPaint(
                    size: Size.infinite,
                    painter: _ChartPainter(
                      series: series,
                      line: theme.colorScheme.primary,
                      line2: theme.colorScheme.tertiary,
                      grid: theme.colorScheme.outlineVariant,
                      gap: theme.colorScheme.surfaceContainerHighest,
                      text: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                f.format(series.start.toLocal()),
                style: theme.textTheme.bodySmall,
              ),
              Text(
                f.format(series.end.toLocal()),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          if (series.gaps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Shaded areas: no readings recorded.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.series,
    required this.line,
    required this.line2,
    required this.grid,
    required this.gap,
    required this.text,
  });
  final ChartSeries series;
  final Color line, line2, grid, gap;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 44.0, bottom = 4.0, top = 8.0;
    final w = size.width - left, h = size.height - top - bottom;
    final pts = series.points;
    final all = [
      for (final p in pts) ...[p.value, ?p.value2],
    ];
    var lo = all.reduce(math.min), hi = all.reduce(math.max);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * 0.1;
    lo -= pad;
    hi += pad;
    final t0 = series.start.millisecondsSinceEpoch.toDouble();
    final t1 = math.max(series.end.millisecondsSinceEpoch.toDouble(), t0 + 1);
    double x(DateTime t) =>
        left + (t.millisecondsSinceEpoch - t0) / (t1 - t0) * w;
    double y(double v) => top + (1 - (v - lo) / (hi - lo)) * h;

    // Shade stretches with no readings.
    final gapPaint = Paint()..color = gap;
    for (final (a, b) in series.gaps) {
      canvas.drawRect(Rect.fromLTRB(x(a), top, x(b), top + h), gapPaint);
    }

    // Three horizontal grid lines with values.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final v = lo + (hi - lo) * i / 2;
      final yy = y(v);
      canvas.drawLine(Offset(left, yy), Offset(size.width, yy), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: series.unit.format(v), style: text),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: left - 4);
      tp.paint(canvas, Offset(left - 4 - tp.width, yy - tp.height / 2));
    }

    void draw(double? Function(ChartPoint) pick, Color c) {
      final paint = Paint()
        ..color = c
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      final dot = Paint()..color = c;
      Offset? prev;
      DateTime? prevAt;
      for (final p in pts) {
        final v = pick(p);
        if (v == null) continue;
        final o = Offset(x(p.at), y(v));
        // Don't join points across a gap with no readings.
        final broken =
            prevAt != null &&
            series.gaps.any(
              (g) => !g.$1.isAfter(prevAt!) && !g.$2.isBefore(p.at),
            );
        if (prev != null && !broken) canvas.drawLine(prev, o, paint);
        canvas.drawCircle(o, 3.5, dot);
        prev = o;
        prevAt = p.at;
      }
    }

    draw((p) => p.value, line);
    if (pts.any((p) => p.value2 != null)) draw((p) => p.value2, line2);
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.series != series || old.line != line;
}
