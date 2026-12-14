import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';

import '../i18n/translation_scope.dart';
import '../theme/jitan_colors.dart';
import '../theme/jitan_text_styles.dart';

/// One month, Monday first, with the chosen day or period marked: a circle on
/// each end and one band between them, rounded where a week ends. Always six
/// rows, so a picker keeps its height from month to month.
class JitanMonthGrid extends StatelessWidget {
  const JitanMonthGrid({
    super.key,
    required this.month,
    required this.from,
    required this.to,
    required this.onPick,
    this.latest,
    this.selectable,
    this.previewTo,
    this.onHover,
    this.today,
  });

  final DateTime month;

  /// Both `null` when nothing is chosen yet.
  final DateTime? from;
  final DateTime? to;

  /// The last day that can be chosen; any day when `null`.
  final DateTime? latest;

  /// Rules out more days, on top of [latest].
  final bool Function(DateTime day)? selectable;
  final ValueChanged<DateTime> onPick;

  /// While a period is being ended: the days from [from] up to this one are
  /// shaded lightly, as what the next click would choose.
  final DateTime? previewTo;

  /// Marked with a small dot when it is not an end of the period.
  final DateTime? today;

  /// The pointer came over a day that can be chosen, or left it.
  final void Function(DateTime day, bool over)? onHover;

  static const _rowHeight = 34.0;

  /// The circle of a chosen day, and the height of the band between two.
  static const _mark = 32.0;
  static const _overlap = 0.5;

  /// The band of the days the next click would choose: lighter, and solid so
  /// its pieces can overlap.
  static final previewColour = Color.lerp(JitanColors.surface, JitanColors.dateRange, 0.55)!;

  /// [column] is 0 for Monday; [lastOfMonth] ends the band like a Sunday does.
  Widget _cell(DateTime? day, {required int column, required bool lastOfMonth}) {
    if (day == null) return const SizedBox(height: _rowHeight);
    final last = latest;
    final first = from, end = to;
    final enabled =
        (last == null || !day.isAfter(DateTime(last.year, last.month, last.day))) && (selectable?.call(day) ?? true);
    final isFirst = day == first, isLast = day == end;
    final isEnd = isFirst || isLast;
    final inside = first != null && end != null && day.isAfter(first) && day.isBefore(end);
    final ahead = previewTo;
    final previewing = first != null && ahead != null && ahead.isAfter(first);
    final previewed = !isEnd && !inside && previewing && day.isAfter(first) && !day.isAfter(ahead);
    final chosen = first != null && end != null && end.isAfter(first);
    final opensRow = column == 0 || day.day == 1;
    final closesRow = column == 6 || lastOfMonth;

    // The band's piece in this cell: all of it between the ends, the half
    // towards the other end under a circle.
    final preview = previewColour;
    Color? band;
    var fromLeft = true, toRight = true;
    if (inside) {
      band = JitanColors.dateRange;
    } else if (previewed) {
      band = preview;
    } else if (isFirst && !isLast && !closesRow && (chosen || previewing)) {
      band = chosen ? JitanColors.dateRange : preview;
      fromLeft = false;
    } else if (isLast && !isFirst && !opensRow) {
      band = JitanColors.dateRange;
      toRight = false;
    }
    const round = Radius.circular(_mark / 2);
    final roundLeft = opensRow && fromLeft;
    final roundRight = toRight && (closesRow || (previewed && day == ahead));
    final isToday = !isEnd && day == today;
    final colour = isEnd
        ? JitanColors.surface
        : enabled
        ? JitanColors.ink
        : JitanColors.disabledText;
    return SizedBox(
      height: _rowHeight,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (band != null)
            // Half a pixel over each side, so no hairline shows between two days.
            Positioned(
              left: -_overlap,
              right: -_overlap,
              top: 0,
              bottom: 0,
              child: FractionallySizedBox(
                widthFactor: fromLeft && toRight ? 1 : 0.5,
                alignment: fromLeft ? Alignment.centerLeft : Alignment.centerRight,
                child: Center(
                  child: Container(
                    height: _mark,
                    decoration: BoxDecoration(
                      color: band,
                      borderRadius: BorderRadius.horizontal(
                        left: roundLeft ? round : Radius.zero,
                        right: roundRight ? round : Radius.zero,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (isEnd)
            Container(
              width: _mark,
              height: _mark,
              decoration: const BoxDecoration(color: JitanColors.vermilion, shape: BoxShape.circle),
            ),
          if (isToday)
            Positioned(
              bottom: 3,
              child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(color: JitanColors.vermilion, shape: BoxShape.circle),
              ),
            ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const CircleBorder(),
                hoverColor: isEnd ? Colors.transparent : JitanColors.ink.withValues(alpha: 0.06),
                onTap: enabled ? () => onPick(day) : null,
                onHover: enabled && onHover != null ? (over) => onHover!(day, over) : null,
                child: Center(
                  child: Text(
                    '${day.day}',
                    style: JitanTextStyles.tableCell.copyWith(
                      fontSize: 13,
                      color: colour,
                      fontWeight: isEnd ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blanks = DateTime(month.year, month.month).weekday - 1;
    final length = DateTime(month.year, month.month + 1, 0).day;
    final days = <DateTime?>[
      for (var i = 0; i < blanks; i++) null,
      for (var d = 1; d <= length; d++) DateTime(month.year, month.month, d),
    ];
    days.addAll(List.filled(42 - days.length, null));
    return Column(
      children: [
        Row(
          children: [
            for (final key in CommonTextKeys.weekdayShort)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    context.t(key).characters.take(2).toString(),
                    textAlign: TextAlign.center,
                    style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
                  ),
                ),
              ),
          ],
        ),
        for (var row = 0; row < 6; row++)
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: _cell(
                    days[row * 7 + column],
                    column: column,
                    lastOfMonth: days[row * 7 + column]?.day == length,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
