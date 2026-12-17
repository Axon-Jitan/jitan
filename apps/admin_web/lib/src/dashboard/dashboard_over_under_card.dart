import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'dashboard_card.dart';
import 'dashboard_fold_header.dart';
import 'dashboard_person_row.dart';
import 'dashboard_text.dart';

/// Over and under plan (Figma V10.3 `1787:399`): each person's hours
/// registered against planned on the period's days so far, from one line:
/// over plan to the right in ink, under to the left in grey. Folded to the
/// three most over and the three most under until See all.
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
  static const eachSide = 3;

  @override
  State<DashboardOverUnderCard> createState() => _DashboardOverUnderCardState();
}

class _DashboardOverUnderCardState extends State<DashboardOverUnderCard> {
  bool _all = false;

  static final _under = JitanColors.ink.withValues(alpha: 0.25);

  List<DashboardPeriodPerson> get _shown {
    final people = widget.people;
    if (_all) return people;
    final over = [for (final p in people) if (p.differenceMinutes > 0) p];
    final under = [for (final p in people) if (p.differenceMinutes < 0) p];
    return [
      ...over.take(DashboardOverUnderCard.eachSide),
      ...under.skip(math.max(0, under.length - DashboardOverUnderCard.eachSide)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final header = DashboardFoldHeader(
      title: context.t(AdminTextKeys.dashboardOverUnderTitle),
      note: context.t(AdminTextKeys.dashboardOverUnderNote),
      folded: widget.folded,
      onFold: widget.onFold,
    );
    final shown = _shown;
    final widest = shown.fold(1, (most, p) => math.max(most, p.differenceMinutes.abs()));
    return DashboardCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
      child: widget.folded
          ? header
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 8),
                for (final person in shown) _row(context, person, widest),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          _Key(colour: JitanColors.ink, label: context.t(AdminTextKeys.dashboardOverPlan)),
                          _Key(colour: _under, label: context.t(AdminTextKeys.dashboardUnderPlan)),
                        ],
                      ),
                    ),
                    if (widget.people.length > shown.length || _all)
                      TextButton(
                        onPressed: () => setState(() => _all = !_all),
                        style: TextButton.styleFrom(
                          foregroundColor: JitanColors.inkMuted,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: DashboardCard.noteStyle.copyWith(fontWeight: FontWeight.w500),
                        ),
                        child: Text(
                          _all
                              ? context.t(AdminTextKeys.dashboardShowFewer)
                              : context.t(AdminTextKeys.dashboardSeeAll, args: {'count': DashboardText.number(widget.people.length)}),
                        ),
                      ),
                  ],
                ),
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

  Widget _row(BuildContext context, DashboardPeriodPerson person, int widest) {
    final name = DashboardPersonRow.nameOf(person.firstName, person.lastName, person.code);
    final difference = person.differenceMinutes;
    final over = difference > 0;
    final value = _difference(context, difference);
    return Semantics(
      button: true,
      label: '$name, $value',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        hoverColor: JitanColors.tableHover,
        onTap: () => widget.onOpenPerson(person.code),
        child: SizedBox(
          height: 36,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final nameWidth = constraints.maxWidth < 480 ? 110.0 : 220.0;
              return Row(
                children: [
                  SizedBox(
                    width: nameWidth,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  Expanded(
                    child: CustomPaint(
                      painter: _BarPainter(share: difference.abs() / widest, over: over, under: _under),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      value,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      style: JitanTextStyles.tableCell.copyWith(
                        fontWeight: over ? FontWeight.w600 : FontWeight.w400,
                        color: over ? JitanColors.ink : JitanColors.inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 16, color: JitanColors.inkMuted),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One bar from the middle line: right when over plan, left when under.
class _BarPainter extends CustomPainter {
  _BarPainter({required this.share, required this.over, required this.under});

  final double share;
  final bool over;
  final Color under;

  static const _height = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    canvas.drawLine(
      Offset(middle, 0),
      Offset(middle, size.height),
      Paint()
        ..color = JitanColors.ink.withValues(alpha: 0.12)
        ..strokeWidth = 1,
    );
    final length = math.max(2.0, (middle - 4) * share);
    final top = (size.height - _height) / 2;
    final rect = over
        ? Rect.fromLTWH(middle + 2, top, length, _height)
        : Rect.fromLTWH(middle - 2 - length, top, length, _height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()..color = over ? JitanColors.ink : under,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.share != share || old.over != over;
}

class _Key extends StatelessWidget {
  const _Key({required this.colour, required this.label});

  final Color colour;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(3)),
        child: const SizedBox(width: 14, height: 8),
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: DashboardCard.noteStyle.copyWith(fontSize: 12))),
    ],
  );
}
