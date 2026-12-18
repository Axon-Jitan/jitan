import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_chart_view.dart';
import 'dashboard_hairline.dart';
import 'dashboard_text.dart';

/// Worked vs planned (Figma V11 `1799:2`): the period's hours so far as
/// running totals, worked as a line over a soft area and planned as a
/// dashed line; or, switched, a bar per day, week or month with its plan as
/// a dashed mark. Hovering shows the numbers; a click opens those days in
/// Time records. A single day has no chart: its hours stand alone. Under
/// it the period's figures: how far below or above plan, travel (counted
/// apart, D46), who joined, and visitors where there are any.
class DashboardWorkedChart extends StatefulWidget {
  const DashboardWorkedChart({
    super.key,
    required this.dashboard,
    required this.onOpen,
    this.fill = false,
  });

  final Dashboard dashboard;
  final ValueChanged<DashboardHoursBucket> onOpen;

  /// The chart grows to the card's height.
  final bool fill;

  /// The least height the chart gets; it grows with the card.
  static const chartHeight = 230.0;

  @override
  State<DashboardWorkedChart> createState() => _DashboardWorkedChartState();
}

class _DashboardWorkedChartState extends State<DashboardWorkedChart> {
  DashboardChartView _view = DashboardChartView.cumulative;

  static const _labels = {
    DashboardChartView.cumulative: AdminTextKeys.dashboardViewCumulative,
    DashboardChartView.byDay: AdminTextKeys.dashboardViewByDay,
    DashboardChartView.byWeek: AdminTextKeys.dashboardViewByWeek,
    DashboardChartView.byMonth: AdminTextKeys.dashboardViewByMonth,
  };

  @override
  Widget build(BuildContext context) {
    final dashboard = widget.dashboard;
    final planned = dashboard.plannedMinutes, worked = dashboard.registeredMinutes;
    final note = planned == 0
        ? context.t(AdminTextKeys.dashboardWorkedNothingPlanned)
        : context.t(
            AdminTextKeys.dashboardWorkedNote,
            args: {'percent': '${(worked * 100 / planned).round()}', 'hours': DashboardText.hours(context, planned)},
          );
    final views = DashboardChartViews.of(dashboard.bucketSize, dashboard.buckets);
    final view = views.contains(_view) ? _view : DashboardChartView.cumulative;
    final line = views.isNotEmpty;
    final chart = _Line(
      buckets: DashboardChartViews.regroup(dashboard.buckets, view),
      view: view,
      onOpen: widget.onOpen,
    );
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The period is named by the section heading above.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(context.t(AdminTextKeys.dashboardWorkedTitle), style: DashboardCard.titleStyle),
              ),
              if (views.length > 1)
                JitanPillSwitch<DashboardChartView>(
                  options: [for (final v in views) (v, context.t(_labels[v]!))],
                  value: view,
                  onChanged: (v) => setState(() => _view = v),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(
                DashboardText.hours(context, worked),
                style: JitanTextStyles.pageTitle.copyWith(fontSize: 34, height: 1.1, letterSpacing: -0.8),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(note, style: DashboardCard.noteStyle.copyWith(fontSize: 14)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (line && widget.fill)
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: DashboardWorkedChart.chartHeight),
                child: chart,
              ),
            )
          else if (line)
            SizedBox(height: DashboardWorkedChart.chartHeight, child: chart)
          else
            _Meter(worked: worked, planned: planned),
          if (line) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 20,
              runSpacing: 6,
              children: [
                _Key(dashed: false, label: context.t(AdminTextKeys.dashboardWorkedLegend)),
                _Key(dashed: true, label: context.t(AdminTextKeys.dashboardPlannedLegend)),
              ],
            ),
          ],
          const SizedBox(height: 18),
          const DashboardHairline(),
          const SizedBox(height: 16),
          _Figures(dashboard: dashboard),
        ],
      ),
    );
  }
}

/// The period's figures in a row, each a number over its name; they wrap on
/// a narrow screen.
class _Figures extends StatelessWidget {
  const _Figures({required this.dashboard});

  final Dashboard dashboard;

  static const _width = 150.0;

  @override
  Widget build(BuildContext context) {
    final gap = dashboard.plannedMinutes - dashboard.registeredMinutes;
    final figures = [
      if (gap != 0)
        (
          DashboardText.hours(context, gap.abs()),
          context.t(gap > 0 ? AdminTextKeys.dashboardFigureBelowPlan : AdminTextKeys.dashboardFigureAbovePlan),
        ),
      if (dashboard.travelMinutes > 0)
        (DashboardText.hours(context, dashboard.travelMinutes), context.t(AdminTextKeys.dashboardFigureTravel)),
      (DashboardText.number(dashboard.newPeople), context.t(AdminTextKeys.dashboardFigureNewPeople)),
      if (dashboard.visitors case final visitors?)
        (DashboardText.number(visitors.inPeriod), context.t(AdminTextKeys.dashboardFigureVisitors)),
    ];
    return Wrap(
      runSpacing: 14,
      children: [
        for (final (value, name) in figures)
          SizedBox(
            width: _width,
            child: Semantics(
              label: '$value $name',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    value,
                    style: JitanTextStyles.pageTitle.copyWith(
                      fontSize: 20,
                      height: 1.2,
                      letterSpacing: -0.3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: DashboardCard.noteStyle),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One day: worked against planned as a single bar.
class _Meter extends StatelessWidget {
  const _Meter({required this.worked, required this.planned});

  final int worked;
  final int planned;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(5),
    child: SizedBox(
      height: 10,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: JitanColors.ink.withValues(alpha: 0.08)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: planned == 0 ? (worked > 0 ? 1 : 0) : math.min(worked / planned, 1),
            child: const ColoredBox(color: JitanColors.ink),
          ),
        ],
      ),
    ),
  );
}

class _Key extends StatelessWidget {
  const _Key({required this.dashed, required this.label});

  final bool dashed;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomPaint(size: const Size(16, 4), painter: _KeyPainter(dashed: dashed)),
      const SizedBox(width: 6),
      Text(label, style: DashboardCard.noteStyle.copyWith(fontSize: 12)),
    ],
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter({required this.dashed});

  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = dashed ? 1.5 : 2
      ..color = JitanColors.ink.withValues(alpha: dashed ? 0.4 : 1);
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.dashed != dashed;
}

/// The chart itself, with the hovered day's, week's or month's tooltip.
class _Line extends StatefulWidget {
  const _Line({required this.buckets, required this.view, required this.onOpen});

  final List<DashboardHoursBucket> buckets;
  final DashboardChartView view;
  final ValueChanged<DashboardHoursBucket> onOpen;

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> {
  int? _hovered;

  List<DashboardHoursBucket> get _buckets => widget.buckets;

  bool get _bars => widget.view != DashboardChartView.cumulative;

  /// The point or bar under [x], measured in this box.
  int? _at(double x) {
    final width = context.size?.width;
    if (width == null) return null;
    final plotWidth = width - _LinePainter.axisWidth;
    if (plotWidth <= 0) return null;
    final n = _buckets.length;
    if (_bars) return ((x - _LinePainter.axisWidth) / (plotWidth / n)).floor().clamp(0, n - 1);
    final step = plotWidth / (n - 1);
    return ((x - _LinePainter.axisWidth) / step).round().clamp(0, n - 1);
  }

  String _title(BuildContext context, DashboardHoursBucket bucket) {
    if (bucket.from == bucket.to) return DashboardText.longDate(context, bucket.from);
    if (widget.view == DashboardChartView.byMonth) {
      return '${context.t(CommonTextKeys.monthLong[bucket.from.month - 1])} ${bucket.from.year}';
    }
    return context.t(AdminTextKeys.dashboardWorkedWeekOf, args: {'date': DashboardText.shortDate(context, bucket.from)});
  }

  @override
  Widget build(BuildContext context) {
    var worked = 0, planned = 0;
    final totals = [
      for (final b in _buckets)
        _bars ? (b.registeredMinutes, b.plannedMinutes) : (worked += b.registeredMinutes, planned += b.plannedMinutes),
    ];
    final hovered = _hovered;
    _Tip? tip;
    if (hovered != null) {
      final bucket = _buckets[hovered];
      String hours(int minutes) => DashboardText.hours(context, minutes);
      tip = (
        title: _title(context, bucket),
        rows: [
          (context.t(AdminTextKeys.dashboardWorkedLegend), hours(totals[hovered].$1)),
          (context.t(AdminTextKeys.dashboardPlannedLegend), hours(totals[hovered].$2)),
          if (!_bars)
            (
              context.t(
                bucket.from == bucket.to ? AdminTextKeys.dashboardWorkedThatDay : AdminTextKeys.dashboardWorkedThatWeek,
              ),
              context.t(
                AdminTextKeys.dashboardWorkedOf,
                args: {'worked': hours(bucket.registeredMinutes), 'planned': hours(bucket.plannedMinutes)},
              ),
            ),
        ],
      );
    }
    final first = _buckets.first.from, last = _buckets.last.from;
    final labelled = <int>{0, _buckets.length - 1, for (var i = 1; i < 4; i++) (_buckets.length - 1) * i ~/ 4};
    String label(DateTime d) => widget.view == DashboardChartView.byMonth
        ? context.t(CommonTextKeys.monthShort[d.month - 1])
        : '${d.day} ${context.t(CommonTextKeys.monthShort[d.month - 1])}';
    return Semantics(
      label: '${context.t(AdminTextKeys.dashboardWorkedTitle)}: '
          '${DashboardText.shortDate(context, first)} – ${DashboardText.shortDate(context, last)}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onHover: (event) => setState(() => _hovered = _at(event.localPosition.dx)),
        onExit: (_) => setState(() => _hovered = null),
        child: GestureDetector(
          onTapUp: (details) {
            if (_at(details.localPosition.dx) case final i?) widget.onOpen(_buckets[i]);
          },
          child: CustomPaint(
            painter: _LinePainter(
              totals: totals,
              bars: _bars,
              hovered: hovered,
              tip: tip,
              labels: {for (final i in labelled) i: label(_buckets[i].from)},
              hoursLabel: (minutes) => DashboardText.hours(context, minutes),
              textDirection: Directionality.of(context),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

typedef _Tip = ({String title, List<(String, String)> rows});

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.totals,
    required this.bars,
    required this.hovered,
    required this.tip,
    required this.labels,
    required this.hoursLabel,
    required this.textDirection,
  });

  /// (worked, planned) minutes per bucket: running totals, or each bar's.
  final List<(int, int)> totals;

  /// A bar per bucket rather than a line.
  final bool bars;
  final int? hovered;
  final _Tip? tip;
  final Map<int, String> labels;
  final String Function(int minutes) hoursLabel;
  final TextDirection textDirection;

  static const axisWidth = 52.0;
  static const _bottom = 22.0;
  static const _top = 8.0;

  static final _label = DashboardCard.noteStyle.copyWith(fontSize: 11);

  /// A round step for three gridlines over [max] minutes.
  static int _step(int max) {
    final hours = math.max(1, (max / 60 / 2).ceil());
    final magnitude = math.pow(10, (math.log(hours) / math.ln10).floor()).toInt();
    final step = [1, 2, 5, 10].map((m) => m * magnitude).firstWhere((s) => s >= hours, orElse: () => 10 * magnitude);
    return step * 60;
  }

  TextPainter _text(String text, TextStyle style) =>
      TextPainter(text: TextSpan(text: text, style: style), textDirection: textDirection)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final peak = totals.fold(0, (m, t) => math.max(m, math.max(t.$1, t.$2)));
    final step = _step(peak);
    final top = math.max(step * 2, ((peak / step).ceil()) * step);
    final plot = Rect.fromLTRB(axisWidth, _top, size.width, size.height - _bottom);
    final n = totals.length;
    double x(int i) => bars ? plot.left + plot.width * (i + 0.5) / n : plot.left + plot.width * i / (n - 1);
    double y(int minutes) => plot.bottom - plot.height * minutes / top;

    final grid = Paint()
      ..color = JitanColors.ink.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (var v = 0; v <= top; v += step) {
      canvas.drawLine(Offset(plot.left, y(v)), Offset(plot.right, y(v)), grid);
      final label = _text(v == 0 ? '0' : hoursLabel(v), _label);
      label.paint(canvas, Offset(0, y(v) - label.height / 2));
    }
    // The first and last day always; a label between that would touch
    // another is left out.
    final order = labels.keys.toList()..sort();
    if (order.length > 1) order.insert(1, order.removeLast());
    final taken = <(double, double)>[];
    for (final i in order) {
      final label = _text(labels[i]!, _label);
      final left = (x(i) - label.width / 2).clamp(plot.left, size.width - label.width);
      final right = left + label.width;
      if (taken.any((t) => left < t.$2 + 8 && right > t.$1 - 8)) continue;
      label.paint(canvas, Offset(left, plot.bottom + 6));
      taken.add((left, right));
    }

    if (bars) {
      _bars(canvas, plot, x, y);
      if (hovered case final at?) {
        if (tip case final tip?) _tooltip(canvas, size, plot, x(at) + plot.width / n / 2, tip);
      }
      return;
    }

    final worked = Path()..moveTo(x(0), y(totals.first.$1));
    final planned = Path()..moveTo(x(0), y(totals.first.$2));
    for (var i = 1; i < totals.length; i++) {
      worked.lineTo(x(i), y(totals[i].$1));
      planned.lineTo(x(i), y(totals[i].$2));
    }
    final area = Path.from(worked)
      ..lineTo(x(totals.length - 1), plot.bottom)
      ..lineTo(x(0), plot.bottom)
      ..close();
    canvas.drawPath(area, Paint()..color = JitanColors.ink.withValues(alpha: 0.07));
    _dashed(
      canvas,
      planned,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = JitanColors.ink.withValues(alpha: 0.35),
    );
    canvas.drawPath(
      worked,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = JitanColors.ink,
    );

    final at = hovered;
    if (at == null) return;
    final point = Offset(x(at), y(totals[at].$1));
    canvas.drawLine(Offset(point.dx, plot.top), Offset(point.dx, plot.bottom), Paint()..color = JitanColors.ink.withValues(alpha: 0.2));
    canvas.drawCircle(point, 6, Paint()..color = JitanColors.surface);
    canvas.drawCircle(point, 4.5, Paint()..color = JitanColors.ink);
    if (tip case final tip?) _tooltip(canvas, size, plot, point.dx, tip);
  }

  /// Each bucket's worked hours as a bar with its plan as a dashed mark
  /// across it; the hovered one on a soft column.
  void _bars(Canvas canvas, Rect plot, double Function(int) x, double Function(int) y) {
    final slot = plot.width / totals.length;
    final width = math.min(28.0, math.max(3.0, slot * 0.56));
    if (hovered case final at?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x(at), plot.center.dy), width: math.min(slot, width + 16), height: plot.height),
          const Radius.circular(6),
        ),
        Paint()..color = JitanColors.ink.withValues(alpha: 0.04),
      );
    }
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = JitanColors.ink.withValues(alpha: 0.45);
    for (var i = 0; i < totals.length; i++) {
      final (worked, planned) = totals[i];
      final left = x(i) - width / 2;
      if (worked > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(left, y(worked), left + width, plot.bottom),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = JitanColors.ink.withValues(alpha: hovered == null || hovered == i ? 0.85 : 0.55),
        );
      }
      if (planned > 0) {
        final path = Path()
          ..moveTo(left - 3, y(planned))
          ..lineTo(left + width + 3, y(planned));
        _dashed(canvas, path, mark);
      }
    }
  }

  void _tooltip(Canvas canvas, Size size, Rect plot, double atX, _Tip tip) {
    const pad = 12.0, gap = 16.0, rowGap = 4.0;
    final title = _text(tip.title, DashboardCard.noteStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: JitanColors.ink));
    final rows = [
      for (final (name, value) in tip.rows)
        (
          _text(name, DashboardCard.noteStyle.copyWith(fontSize: 12)),
          _text(value, DashboardCard.noteStyle.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: JitanColors.ink)),
        ),
    ];
    final width = math.max(
      title.width,
      rows.fold(0.0, (w, r) => math.max(w, r.$1.width + gap + r.$2.width)),
    ) + pad * 2;
    final height = pad * 2 + title.height + rows.fold(0.0, (h, r) => h + rowGap + r.$1.height);
    // Beside the line, on the side with room.
    final left = atX + 12 + width <= size.width ? atX + 12 : math.max(plot.left, atX - 12 - width);
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(left, plot.top + 4, width, height), const Radius.circular(10));
    canvas.drawRRect(
      box.shift(const Offset(0, 4)),
      Paint()
        ..color = JitanColors.ink.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(box, Paint()..color = JitanColors.surface);
    canvas.drawRRect(
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = JitanColors.ink.withValues(alpha: 0.08),
    );
    var y = box.top + pad;
    title.paint(canvas, Offset(box.left + pad, y));
    y += title.height;
    for (final (name, value) in rows) {
      y += rowGap;
      name.paint(canvas, Offset(box.left + pad, y));
      value.paint(canvas, Offset(box.right - pad - value.width, y));
      y += name.height;
    }
  }

  static void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 4, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.bars != bars || old.hovered != hovered || !_same(old.totals, totals) || old.tip?.title != tip?.title;

  static bool _same(List<(int, int)> a, List<(int, int)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
