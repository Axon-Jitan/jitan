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

/// Worked hours in the form the period asks for. One day (Figma `1654:201`):
/// a single line, worked of planned. Longer (Figma `1646:2`, a bar per week
/// `1654:2`): a bar per day, calendar week or month, as the server cut the
/// period, never more than 14; what was planned is a soft column and what
/// was worked fills it, so a gap at the top fell short. The bar holding today
/// is in the brand colour. Pointing at a bar fades the others and shows a
/// card with its days, worked, planned and the difference; a click opens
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

  /// From this width per bar, each shows its hours.
  static const labelledFrom = 34.0;

  @override
  State<DashboardHoursChart> createState() => _DashboardHoursChartState();
}

class _DashboardHoursChartState extends State<DashboardHoursChart> {
  int? _hovered;

  static const _maxBarWidth = 26.0;
  static const _labelWidth = 48.0;
  static const _weekLabelWidth = 92.0;
  static const _valueHeight = 22.0;
  static const _nameHeight = 24.0;

  String _name(BuildContext context, DashboardHoursBucket bucket) => switch (widget.size) {
    DashboardBucketSize.month => context.t(CommonTextKeys.monthShort[bucket.from.month - 1]),
    DashboardBucketSize.day when widget.buckets.length <= 7 => context.t(
      CommonTextKeys.weekdayShort[bucket.from.weekday - 1],
    ),
    DashboardBucketSize.week when bucket.from != bucket.to =>
      bucket.from.month == bucket.to.month
          ? '${bucket.from.day} – ${PeriodText.shortDate(context, bucket.to)}'
          : '${PeriodText.shortDate(context, bucket.from)} – ${PeriodText.shortDate(context, bucket.to)}',
    _ => PeriodText.shortDate(context, bucket.from),
  };

  /// The card under the pointer: the days, worked, planned and the gap.
  InlineSpan _card(BuildContext context, DashboardHoursBucket bucket) {
    final gap = bucket.plannedMinutes - bucket.registeredMinutes;
    final planned = [
      context.t(AdminTextKeys.dashboardHoursNote, args: {'hours': ReportText.hours(context, bucket.plannedMinutes)}),
      if (gap > 0) context.t(AdminTextKeys.dashboardBarShort, args: {'gap': ReportText.hours(context, gap)}),
      if (gap < 0) context.t(AdminTextKeys.dashboardBarOver, args: {'gap': ReportText.hours(context, -gap)}),
    ].join(' · ');
    final base = JitanTextStyles.tableCell.copyWith(fontSize: 12, height: 1.5, color: JitanColors.surface);
    return TextSpan(
      style: base,
      children: [
        TextSpan(
          text: '${PeriodText.range(context, bucket.from, bucket.to)}\n',
          style: base.copyWith(color: JitanColors.surface.withValues(alpha: 0.6), fontWeight: FontWeight.w500),
        ),
        TextSpan(
          text:
              '${context.t(AdminTextKeys.dashboardBarWorked, args: {'hours': ReportText.hours(context, bucket.registeredMinutes)})}\n',
          style: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        TextSpan(
          text: planned,
          style: base.copyWith(color: JitanColors.surface.withValues(alpha: 0.75)),
        ),
      ],
    );
  }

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
    if (buckets.length == 1 && widget.size == DashboardBucketSize.day) {
      return SizedBox(
        height: _valueHeight + DashboardHoursChart.barsHeight + _nameHeight,
        child: _Meter(bucket: buckets.single, today: _holdsToday(buckets.single), onOpen: widget.onOpen),
      );
    }
    final labelWidth = widget.size == DashboardBucketSize.week ? _weekLabelWidth : _labelWidth;
    final small = JitanTextStyles.tableCell.copyWith(fontSize: 12, height: 1.2);
    return SizedBox(
      height: _valueHeight + DashboardHoursChart.barsHeight + _nameHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final step = constraints.maxWidth / buckets.length;
          final barWidth = math.min(_maxBarWidth, math.max(step - 3, 2.0));
          final nameEvery = math.max((labelWidth / step).ceil(), 1);
          final labelled = step >= DashboardHoursChart.labelledFrom;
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
                        richMessage: _card(context, bucket),
                        waitDuration: Duration.zero,
                        preferBelow: false,
                        verticalOffset: 78,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: JitanColors.ink,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: JitanColors.ink.withValues(alpha: 0.18),
                              offset: const Offset(0, 8),
                              blurRadius: 24,
                            ),
                          ],
                        ),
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
                                          maxWidth: labelWidth,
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

/// One day (Figma `1654:201`): worked of planned as a single line, with the
/// share and what is left under it. A click opens the day in Time records.
class _Meter extends StatelessWidget {
  const _Meter({required this.bucket, required this.today, required this.onOpen});

  final DashboardHoursBucket bucket;
  final bool today;
  final ValueChanged<DashboardHoursBucket> onOpen;

  static const _height = 14.0;

  @override
  Widget build(BuildContext context) {
    final planned = bucket.plannedMinutes, worked = bucket.registeredMinutes;
    final share = planned == 0 ? (worked > 0 ? 1.0 : 0.0) : math.min(worked / planned, 1.0);
    final left = planned - worked;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(bucket),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(_height / 2),
              child: ColoredBox(
                color: JitanColors.ink.withValues(alpha: 0.08),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: share,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: today ? JitanColors.vermilion : JitanColors.ink,
                        borderRadius: BorderRadius.circular(_height / 2),
                      ),
                      child: const SizedBox(height: _height),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                if (planned > 0)
                  Text(
                    context.t(
                      today ? AdminTextKeys.dashboardMeterToday : AdminTextKeys.dashboardMeterDay,
                      args: {'percent': '${(worked / planned * 100).round()}'},
                    ),
                    style: DashboardCard.noteStyle,
                  ),
                if (left != 0 && planned > 0)
                  Text(
                    context.t(
                      left > 0 ? AdminTextKeys.dashboardMeterToGo : AdminTextKeys.dashboardMeterOver,
                      args: {'hours': ReportText.hours(context, left.abs())},
                    ),
                    style: DashboardCard.noteStyle,
                  ),
              ],
            ),
          ],
        ),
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
