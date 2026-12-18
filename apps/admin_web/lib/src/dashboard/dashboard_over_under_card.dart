import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_person_row.dart';
import 'dashboard_tap_row.dart';
import 'dashboard_text.dart';

/// Over and under plan (Figma V11 `1799:2`): each person's hours registered
/// minus planned on the period's days that are over, as bars either side of
/// zero: over plan to the right in ink, under plan to the left in grey,
/// neither good nor bad. The most over and the most under until See all. A
/// row opens the person's days.
class DashboardOverUnderCard extends StatefulWidget {
  const DashboardOverUnderCard({
    super.key,
    required this.people,
    required this.folded,
    required this.onFold,
    required this.onOpenPerson,
  });

  /// Most over plan first, most under last, as the server sends them.
  final List<DashboardPeriodPerson> people;
  final bool folded;
  final ValueChanged<bool> onFold;

  /// Opens the person's days in the period, by their code.
  final ValueChanged<String> onOpenPerson;

  /// How many of each side show until See all.
  static const eachSide = 4;

  /// The name column; narrower on a phone.
  static const _nameWidth = 140.0;
  static const _valueWidth = 72.0;
  static const _rowHeight = 34.0;

  @override
  State<DashboardOverUnderCard> createState() => _DashboardOverUnderCardState();
}

class _DashboardOverUnderCardState extends State<DashboardOverUnderCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final people = widget.people;
    final over = [for (final p in people) if (p.differenceMinutes > 0) p];
    final under = [for (final p in people) if (p.differenceMinutes < 0) p];
    const n = DashboardOverUnderCard.eachSide;
    final shown = _all
        ? people
        : [...over.take(n), ...under.sublist(math.max(0, under.length - n))];
    final more = people.length > math.min(over.length, n) + math.min(under.length, n);
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardOverUnderTitle),
      note: context.t(AdminTextKeys.dashboardOverUnderNote),
      folded: widget.folded,
      onFold: widget.onFold,
      noteBelow: true,
    );
    final most = shown.fold(1, (m, p) => math.max(m, p.differenceMinutes.abs()));
    final axisLabel = DashboardCard.noteStyle.copyWith(fontSize: 12, color: JitanColors.ink.withValues(alpha: 0.4));
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 20, 16),
      child: widget.folded
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final nameWidth = math.min(DashboardOverUnderCard._nameWidth, constraints.maxWidth * 0.32);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ExcludeSemantics(
                            child: Row(
                              children: [
                                SizedBox(width: nameWidth),
                                Expanded(child: Text(context.t(AdminTextKeys.dashboardUnderPlan), style: axisLabel)),
                                Expanded(
                                  child: Text(
                                    context.t(AdminTextKeys.dashboardOverPlan),
                                    textAlign: TextAlign.right,
                                    style: axisLabel,
                                  ),
                                ),
                                const SizedBox(width: DashboardOverUnderCard._valueWidth),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final person in shown) _row(context, person, nameWidth: nameWidth, most: most),
                        ],
                      );
                    },
                  ),
                ),
                if (more)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => _all = !_all),
                      style: TextButton.styleFrom(
                        foregroundColor: JitanColors.inkMuted,
                        padding: const EdgeInsets.symmetric(horizontal: 0),
                        textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                      ),
                      child: Text(
                        _all
                            ? context.t(AdminTextKeys.dashboardShowFewer)
                            : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(people.length)}),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
    );
  }

  /// "+12 h", "−25 min".
  static String _difference(BuildContext context, int minutes) {
    final size = minutes.abs();
    final duration = size >= 60
        ? context.t(AdminTextKeys.dashboardWholeHours, args: {'hours': DashboardText.number((size / 60).round())})
        : DashboardText.duration(context, size);
    return context.t(minutes > 0 ? AdminTextKeys.dashboardOverBy : AdminTextKeys.dashboardUnderBy, args: {'duration': duration});
  }

  Widget _row(BuildContext context, DashboardPeriodPerson person, {required double nameWidth, required int most}) {
    final name = DashboardPersonRow.nameOf(person.firstName, person.lastName, person.code);
    final difference = person.differenceMinutes;
    final over = difference > 0;
    final value = _difference(context, difference);
    return Semantics(
      button: true,
      label: '$name, $value',
      excludeSemantics: true,
      child: DashboardTapRow(
        onTap: () => widget.onOpenPerson(person.code),
        child: SizedBox(
          height: DashboardOverUnderCard._rowHeight,
          child: Row(
            children: [
              SizedBox(
                width: nameWidth,
                child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
              ),
              Expanded(
                child: CustomPaint(
                  painter: _DivergingBar(share: difference.abs() / most, over: over),
                  child: const SizedBox.expand(),
                ),
              ),
              SizedBox(
                width: DashboardOverUnderCard._valueWidth,
                child: Text(
                  value,
                  maxLines: 1,
                  textAlign: TextAlign.right,
                  style: JitanTextStyles.tableCell.copyWith(
                    fontWeight: over ? FontWeight.w500 : FontWeight.w400,
                    color: over ? JitanColors.ink : JitanColors.ink.withValues(alpha: 0.5),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One row's bar from the zero line in the middle: over plan to the right
/// in ink, under plan to the left in grey.
class _DivergingBar extends CustomPainter {
  const _DivergingBar({required this.share, required this.over});

  /// Of the longest bar shown, 0..1.
  final double share;
  final bool over;

  static const _height = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    canvas.drawLine(
      Offset(middle, 0),
      Offset(middle, size.height),
      Paint()..color = JitanColors.ink.withValues(alpha: 0.16),
    );
    final length = math.max(3.0, (middle - 8) * share);
    final top = (size.height - _height) / 2;
    const r = Radius.circular(3);
    final bar = over
        ? RRect.fromRectAndCorners(Rect.fromLTWH(middle + 1, top, length, _height), topRight: r, bottomRight: r)
        : RRect.fromRectAndCorners(Rect.fromLTWH(middle - length, top, length, _height), topLeft: r, bottomLeft: r);
    canvas.drawRRect(bar, Paint()..color = JitanColors.ink.withValues(alpha: over ? 0.8 : 0.28));
  }

  @override
  bool shouldRepaint(_DivergingBar old) => old.share != share || old.over != over;
}
