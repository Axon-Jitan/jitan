import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/phone_widgets.dart';
import 'period_controller.dart';
import 'period_stamps.dart';
import 'period_text.dart';

// The pieces of Period in the calm phone style (Figma `1595:577`,
// 2026-11-13).

/// Day | Week | Month as plain words on the page (product owner,
/// 2026-12-19; Figma `1869:2`): the chosen one dark with a short dark line
/// under it, which slides to the word that is tapped; one thin line under
/// the row. No box.
class PeriodViewSwitch extends StatelessWidget {
  const PeriodViewSwitch({super.key, required this.view, required this.onSelected});

  final PeriodView view;
  final ValueChanged<PeriodView> onSelected;

  static String label(BuildContext context, PeriodView v) => context.t(switch (v) {
    PeriodView.day => EmployeeTextKeys.periodViewDay,
    PeriodView.week => EmployeeTextKeys.periodViewWeek,
    PeriodView.month => EmployeeTextKeys.periodViewMonth,
  });

  /// A full touch target; the words stand at its bottom, on the line.
  static const _height = 44.0;
  static const _between = 28.0;
  static const _slide = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final chosen = JitanMobileTextStyles.rowTitle.copyWith(fontSize: 16, height: 22 / 16);
    final other = chosen.copyWith(fontWeight: FontWeight.w500, color: JitanColors.inkMuted);
    // Each word keeps the room of its bold form, so nothing moves when the
    // choice changes; the line under it is as wide as the word.
    final scaler = MediaQuery.textScalerOf(context);
    final widths = [
      for (final v in PeriodView.values)
        (TextPainter(
          text: TextSpan(text: label(context, v), style: chosen),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          maxLines: 1,
        )..layout()).width.ceilToDouble(),
    ];
    final index = PeriodView.values.indexOf(view);
    var left = 0.0;
    for (var i = 0; i < index; i++) {
      left += widths[i] + _between;
    }
    return SizedBox(
      height: _height,
      child: Stack(
        children: [
          const Positioned(left: 0, right: 0, bottom: 0, height: 1, child: ColoredBox(color: JitanColors.inputBorder)),
          Row(
            children: [
              for (final (i, v) in PeriodView.values.indexed)
                Semantics(
                  button: true,
                  selected: v == view,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(v),
                    child: Container(
                      height: _height,
                      width: widths[i] + (i == PeriodView.values.length - 1 ? 0 : _between),
                      alignment: Alignment.bottomLeft,
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: widths[i],
                        child: Text(label(context, v), maxLines: 1, softWrap: false, textAlign: TextAlign.center, style: v == view ? chosen : other),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedPositioned(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : _slide,
            curve: Curves.easeOutCubic,
            left: left,
            width: widths[index],
            bottom: 0,
            height: 2,
            child: const DecoratedBox(
              decoration: BoxDecoration(color: JitanColors.ink, borderRadius: BorderRadius.all(Radius.circular(1))),
            ),
          ),
        ],
      ),
    );
  }
}

/// A day's timeline with its stamps: the time, a dot on a line, the title
/// and how or where under it (Figma `1595:362`).
class PeriodTimeline extends StatelessWidget {
  const PeriodTimeline({super.key, required this.stamps, this.label = EmployeeTextKeys.periodTimelineLabel});

  final List<PeriodStamp> stamps;

  /// The heading's text key: "Timeline", or "Today" beside Home on a tablet.
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(context.t(label), style: JitanMobileTextStyles.label),
      const SizedBox(height: 12),
      for (final (i, stamp) in stamps.indexed) _stamp(stamp, last: i == stamps.length - 1),
    ],
  );

  Widget _stamp(PeriodStamp stamp, {required bool last}) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 52,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              stamp.time,
              style: JitanMobileTextStyles.rowText.copyWith(
                fontSize: 14,
                color: stamp.waiting
                    ? JitanColors.waitingText
                    : stamp.isPause
                    ? JitanColors.inkMuted
                    : JitanColors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        SizedBox(
          width: 24,
          child: Column(
            children: [
              const SizedBox(height: 6),
              _dot(stamp.dot),
              if (!last) Expanded(child: Container(width: 1.5, color: JitanColors.inputBorder)),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: 10, bottom: last ? 0 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  stamp.title,
                  style: stamp.waiting
                      ? JitanMobileTextStyles.rowTitle.copyWith(color: JitanColors.waitingText)
                      : stamp.isPause
                      ? JitanMobileTextStyles.rowTitle.copyWith(fontWeight: FontWeight.w500, color: JitanColors.inkMuted)
                      : JitanMobileTextStyles.rowTitle,
                ),
                if (stamp.detail case final detail?)
                  Text(
                    detail,
                    style: JitanMobileTextStyles.detail.copyWith(color: stamp.detailColor),
                  ),
                if (stamp.reason case final reason?) Text('“$reason”', style: JitanMobileTextStyles.detail),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  /// Brand colours only (Figma 1897:192): Started vermilion, Finished and a
  /// time HR confirmed a full ink dot; amber only while HR has to look.
  static Widget _dot(StampDot dot) {
    final (size, color) = switch (dot) {
      StampDot.start => (10.0, JitanColors.vermilion),
      StampDot.finish => (10.0, JitanColors.ink),
      StampDot.activity => (8.0, JitanColors.ink),
      StampDot.waiting => (10.0, JitanColors.warning),
      StampDot.confirmed => (10.0, JitanColors.ink),
      StampDot.quiet => (10.0, JitanColors.radioBorder),
      StampDot.pause => (10.0, JitanColors.warmWhite),
    };
    return SizedBox(
      height: 10,
      child: Center(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: dot == StampDot.pause ? Border.all(color: JitanColors.radioBorder, width: 1.5) : null,
          ),
        ),
      ),
    );
  }
}

/// The week's days as plain rows on the page (Figma `1857:2`), a thin line
/// between them: registered time, or what the day needs in amber. A tap
/// opens the day, so each row has its chevron.
class PeriodDayList extends StatelessWidget {
  const PeriodDayList({super.key, required this.days, required this.onOpen});

  final List<MyPeriodDay> days;
  final ValueChanged<MyPeriodDay> onOpen;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final d in days)
        if (d.plannedMinutes != null || d.day != null) d,
    ];
    if (shown.isEmpty) return Text(context.t(EmployeeTextKeys.periodWeekNone), style: JitanMobileTextStyles.pageSubtitle);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, d) in shown.indexed) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => onOpen(d),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: Text(PeriodText.shortDay(context, d.date), style: JitanMobileTextStyles.rowText),
                      ),
                      // Room for the day on a small phone; a long value ends in "…".
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: Text(
                          PeriodText.dayValue(context, d),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: JitanMobileTextStyles.rowText.copyWith(
                            color: d.needsAttention ? JitanColors.warning : null,
                            fontWeight: d.needsAttention ? FontWeight.w500 : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const PhoneChevron(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The grey shapes while a period loads: the total card and a list.
class PeriodSkeleton extends StatelessWidget {
  const PeriodSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget block(double height, double radius) => Container(
      height: height,
      decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(radius)),
    );
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [block(141, 20), block(160, 18)]),
    );
  }
}
