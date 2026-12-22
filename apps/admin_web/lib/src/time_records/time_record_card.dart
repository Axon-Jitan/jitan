import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// One line of a [TimeRecordCard]: what it is ("Start"), an optional small
/// line under it ("Automatic", "Not registered"), and its values.
class TimeRecordCardRow {
  const TimeRecordCardRow({
    required this.label,
    required this.values,
    this.detail,
    this.detailColor,
    this.warning,
    this.leading,
    this.onTap,
  });

  final String label;

  /// Shown in place of [label] (a name with its code), which then only
  /// names the row.
  final Widget? leading;
  final String? detail;
  final Color? detailColor;

  /// An amber line under [detail], for something HR should look at.
  final String? warning;
  final List<Widget> values;

  /// Where a tap on the row leads; a plain row when `null`.
  final VoidCallback? onTap;
}

/// The times of a Time records or Reports panel (Figma `HR / Time records
/// V3 — a day` `1710:2`, `1711:2`, `1711:566`, `1711:842`; a grey card
/// before): small column headings, then a row per time with its values in
/// fixed columns, on thin lines across the panel.
class TimeRecordCard extends StatelessWidget {
  const TimeRecordCard({
    super.key,
    required this.widths,
    required this.rows,
    this.headings,
    this.labelHeading,
    this.compact = false,
  });

  /// The width of each value column; the label takes the rest.
  final List<double> widths;
  final List<String>? headings;

  /// Over the label column ("Day"); none when `null`.
  final String? labelHeading;
  final List<TimeRecordCardRow> rows;

  /// Lower rows, for a long list (a report's days).
  final bool compact;

  /// A time or duration as the card shows it: [strong] for what counts,
  /// [muted] for what does not (yet).
  static Widget value(String text, {bool strong = false, bool muted = false}) => Text(
    text,
    maxLines: 1,
    style: (strong ? JitanTextStyles.tableCellStrong : JitanTextStyles.tableCell).copyWith(
      fontSize: 15,
      color: muted ? JitanColors.inkMuted : JitanColors.ink,
    ),
  );

  static const _line = Divider(height: 1, thickness: 1, color: JitanColors.inputBorder);

  @override
  Widget build(BuildContext context) {
    final headings = this.headings;
    return LayoutBuilder(builder: (context, constraints) => _card(headings, _fitted(constraints.maxWidth)));
  }

  /// The value columns, narrower on a phone so the label keeps room.
  List<double> _fitted(double inner) {
    final total = widths.fold(0.0, (a, b) => a + b);
    final room = inner - _labelMin;
    return total <= room ? widths : [for (final w in widths) w * room / total];
  }

  static const _labelMin = 72.0;

  Widget _card(List<String>? headings, List<double> widths) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line,
        if (headings != null)
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 6),
            child: _columns(widths, labelHeading == null ? const SizedBox.shrink() : _headingText(labelHeading!), [
              for (final heading in headings) _headingText(heading),
            ]),
          ),
        for (final (i, row) in rows.indexed) ...[
          if (i > 0 || headings != null) _line,
          _tappable(
            row.onTap,
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 44 : 52),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
                child: _columns(widths, row.leading ?? _label(row), row.values),
              ),
            ),
          ),
        ],
        _line,
      ],
    );
  }

  static Widget _tappable(VoidCallback? onTap, Widget child) => onTap == null
      ? child
      : Semantics(
          button: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
          ),
        );

  static Widget _headingText(String text) =>
      Text(text, maxLines: 1, style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted));

  Widget _label(TimeRecordCardRow row) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        row.label,
        style: JitanTextStyles.tableCell.copyWith(fontSize: 15, color: JitanColors.ink, fontWeight: FontWeight.w500),
      ),
      if (row.detail case final detail?) ...[
        const SizedBox(height: 2),
        Text(
          detail,
          style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: row.detailColor ?? JitanColors.inkMuted),
        ),
      ],
      if (row.warning case final warning?) ...[
        const SizedBox(height: 2),
        Text(warning, style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.warning)),
      ],
    ],
  );

  Widget _columns(List<double> widths, Widget label, List<Widget> values) => Row(
    children: [
      Expanded(
        child: Align(alignment: Alignment.centerLeft, child: label),
      ),
      for (final (i, value) in values.indexed)
        SizedBox(
          width: widths[i],
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: value),
          ),
        ),
    ],
  );
}

/// The small ⓘ line at the bottom of a Time records pop-up ("What was
/// registered is always kept.").
class TimeRecordNote extends StatelessWidget {
  const TimeRecordNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 1),
        child: Icon(Icons.info_outline, size: 14, color: JitanColors.inkMuted),
      ),
      Expanded(child: Text(text, style: JitanTextStyles.stateMessage.copyWith(fontSize: 13))),
    ],
  );
}

/// A soft coloured box with one sentence: amber for what HR should know
/// before saving ("The day won’t count as work…"), grey otherwise.
class TimeRecordNotice extends StatelessWidget {
  const TimeRecordNotice(this.text, {super.key, this.warning = true});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: warning ? JitanColors.warningSurface : JitanColors.noteSurface,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: JitanTextStyles.stateMessage.copyWith(
        fontSize: 13,
        color: warning ? JitanColors.warning : JitanColors.ink,
      ),
    ),
  );
}
