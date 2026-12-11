import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../period/period_text.dart';
import '../reports/report_text.dart';
import 'dashboard_card.dart';
import 'dashboard_text.dart';

/// Worked hours per bar (Figma `1646:2`): what was planned as a soft column,
/// what was worked filling it, so a gap at the top is a day that fell short.
/// The bar holding today is in the brand colour. A few bars carry their
/// hours; pointing at any bar shows the exact numbers, and a click opens
/// those days in Time records.
class DashboardHoursChart extends StatefulWidget {
  const DashboardHoursChart({
    super.key,
    required this.buckets,
    required this.size,
    required this.today,
    required this.onOpen,
  });

  final List<DashboardHoursBucket> buckets;
  final DashboardBucketSize size;
  final DateTime today;
  final ValueChanged<DashboardHoursBucket> onOpen;

  /// The tallest column.
  static const barsHeight = 92.0;

  /// Up to this many bars, each shows its hours.
  static const labelledBars = 12;

  @override
  State<DashboardHoursChart> createState() => _DashboardHoursChartState();
}

class _DashboardHoursChartState extends State<DashboardHoursChart> {
  int? _hovered;

  static const _maxBarWidth = 26.0;
  static const _labelWidth = 48.0;
  static const _valueHeight = 22.0;
  static const _nameHeight = 24.0;

  String _name(BuildContext context, DashboardHoursBucket bucket) => switch (widget.size) {
    DashboardBucketSize.month => context.t(CommonTextKeys.monthShort[bucket.from.month - 1]),
    DashboardBucketSize.day when widget.buckets.length <= 7 => context.t(
      CommonTextKeys.weekdayShort[bucket.from.weekday - 1],
    ),
    _ => PeriodText.shortDate(context, bucket.from),
  };

  String _tooltip(BuildContext context, DashboardHoursBucket bucket) => context.t(
    AdminTextKeys.dashboardBarTooltip,
    args: {
      'date': PeriodText.range(context, bucket.from, bucket.to),
      'registered': ReportText.hours(context, bucket.registeredMinutes),
      'planned': ReportText.hours(context, bucket.plannedMinutes),
    },
  );

  bool _holdsToday(DashboardHoursBucket bucket) {
    final today = DateTime.utc(widget.today.year, widget.today.month, widget.today.day);
    return !today.isBefore(bucket.from) && !today.isAfter(bucket.to);
  }

  @override
  Widget build(BuildContext context) {
    final buckets = widget.buckets;
    if (buckets.isEmpty) return const SizedBox(height: _valueHeight + DashboardHoursChart.barsHeight + _nameHeight);
    final top = buckets.fold(0, (most, b) => math.max(most, math.max(b.registeredMinutes, b.plannedMinutes)));
    double heightOf(int minutes) => top == 0 ? 0 : minutes / top * DashboardHoursChart.barsHeight;
    final labelled = buckets.length <= DashboardHoursChart.labelledBars;
    final small = JitanTextStyles.tableCell.copyWith(fontSize: 12, height: 1.2);
    return SizedBox(
      height: _valueHeight + DashboardHoursChart.barsHeight + _nameHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final step = constraints.maxWidth / buckets.length;
          final barWidth = math.min(_maxBarWidth, math.max(step - 3, 2.0));
          final nameEvery = math.max((_labelWidth / step).ceil(), 1);
          final radius = BorderRadius.circular(math.min(6, barWidth / 2));
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, bucket) in buckets.indexed)
                SizedBox(
                  width: step,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hovered = i),
                    onExit: (_) => setState(() => _hovered = null),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onOpen(bucket),
                      child: Tooltip(
                        message: _tooltip(context, bucket),
                        waitDuration: Duration.zero,
                        child: Opacity(
                          opacity: _hovered == null || _hovered == i ? 1 : 0.45,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (labelled)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: OverflowBox(
                                    maxWidth: _labelWidth,
                                    fit: OverflowBoxFit.deferToChild,
                                    child: Text(
                                      bucket.registeredMinutes == 0
                                          ? '–'
                                          : DashboardText.number((bucket.registeredMinutes / 60).round()),
                                      maxLines: 1,
                                      style: small.copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: bucket.registeredMinutes == 0 ? JitanColors.inkMuted : JitanColors.ink,
                                      ),
                                    ),
                                  ),
                                ),
                              _Column(
                                width: barWidth,
                                planned: heightOf(bucket.plannedMinutes),
                                worked: heightOf(bucket.registeredMinutes),
                                radius: radius,
                                today: _holdsToday(bucket),
                              ),
                              SizedBox(
                                height: _nameHeight,
                                child: i % nameEvery == 0
                                    ? Align(
                                        alignment: Alignment.bottomCenter,
                                        child: OverflowBox(
                                          maxWidth: _labelWidth,
                                          fit: OverflowBoxFit.deferToChild,
                                          child: Text(
                                            _name(context, bucket),
                                            maxLines: 1,
                                            overflow: TextOverflow.clip,
                                            style: _holdsToday(bucket)
                                                ? small.copyWith(fontWeight: FontWeight.w600)
                                                : small.copyWith(color: JitanColors.inkMuted),
                                          ),
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One bar: the planned height as a soft column, the worked height over it.
class _Column extends StatelessWidget {
  const _Column({
    required this.width,
    required this.planned,
    required this.worked,
    required this.radius,
    required this.today,
  });

  final double width;
  final double planned;
  final double worked;
  final BorderRadius radius;
  final bool today;

  /// A bar with any hours stays visible.
  static const _least = 4.0;

  @override
  Widget build(BuildContext context) {
    final height = math.max(math.max(planned, worked), _least);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: JitanColors.ink.withValues(alpha: 0.08), borderRadius: radius),
            child: SizedBox(width: width, height: height),
          ),
          if (worked > 0)
            DecoratedBox(
              decoration: BoxDecoration(color: today ? JitanColors.vermilion : JitanColors.ink, borderRadius: radius),
              child: SizedBox(width: width, height: math.max(worked, _least)),
            ),
        ],
      ),
    );
  }
}

/// The chart's heading: what the bars are, and the period's total against
/// what was planned (with the travel next to it, never part of it: D46).
class DashboardHoursHeading extends StatelessWidget {
  const DashboardHoursHeading({super.key, required this.label, required this.dashboard});

  /// "Worked, last 7 days".
  final String label;
  final Dashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final note = [
      context.t(
        AdminTextKeys.dashboardHoursNote,
        args: {'hours': DashboardText.hours(context, dashboard.plannedMinutes)},
      ),
      if (dashboard.travelMinutes > 0)
        context.t(
          AdminTextKeys.dashboardHoursTravel,
          args: {'hours': DashboardText.hours(context, dashboard.travelMinutes)},
        ),
    ].join(' · ');
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 6,
      children: [
        Text(label.toUpperCase(), style: DashboardCard.labelStyle),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: DashboardText.hours(context, dashboard.registeredMinutes),
                style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 18, letterSpacing: -0.3),
              ),
              const TextSpan(text: '  '),
              TextSpan(text: note, style: DashboardCard.noteStyle),
            ],
          ),
        ),
      ],
    );
  }
}
