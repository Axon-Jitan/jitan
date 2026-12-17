import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'chosen_period.dart';
import 'period_text.dart';

/// Opens the period picker (Figma `1475:16`; its dates `1657:2`) under
/// [anchor]: shortcuts, Start and End that take a click on a day or a date
/// typed any way, a month chooser behind each month's name, and the period
/// with its length beside the buttons. Returns the new
/// period on Apply; `null` on Cancel, Escape or a click outside.
Future<ChosenPeriod?> showPeriodPicker(
  BuildContext context, {
  required Rect anchor,
  required ChosenPeriod period,
  required DateTime today,
}) => showGeneralDialog<ChosenPeriod>(
  context: context,
  barrierDismissible: true,
  barrierLabel: context.t(AdminTextKeys.periodDismiss),
  barrierColor: Colors.transparent,
  transitionDuration: Duration.zero,
  pageBuilder: (context, _, _) {
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= _PeriodPicker.width + 32;
    final picker = _PeriodPicker(period: period, today: today, wide: wide);
    // Under the button, toward the side with room: from its left edge when it
    // fits (Reports), else ending at its right edge (the Dashboard).
    final fromLeft = wide && anchor.left + _PeriodPicker.width <= window.width - 16;
    return SafeArea(
      child: Stack(
        children: [
          Positioned(
            top: anchor.bottom + 8,
            bottom: 16,
            right: !wide ? 16 : (fromLeft ? null : window.width - anchor.right),
            left: !wide ? 16 : (fromLeft ? anchor.left : null),
            child: Align(
              alignment: fromLeft ? Alignment.topLeft : Alignment.topRight,
              child: SingleChildScrollView(child: picker),
            ),
          ),
        ],
      ),
    );
  },
);

class _PeriodPicker extends StatefulWidget {
  const _PeriodPicker({required this.period, required this.today, required this.wide});

  final ChosenPeriod period;
  final DateTime today;

  /// Two months with the shortcuts beside them; else one month under them.
  final bool wide;

  static const width = 765.0;

  @override
  State<_PeriodPicker> createState() => _PeriodPickerState();
}

/// Which end of the period the next click or the typing sets.
enum _End { start, end }

class _PeriodPickerState extends State<_PeriodPicker> {
  late PeriodPreset _preset = widget.period.preset;

  /// The shortcut the keyboard is on.
  PeriodPreset? _focusedPreset;
  late DateTime _from = widget.period.from;
  late DateTime _to = widget.period.to;

  /// The month on the right (the only one when narrow).
  late DateTime _month = DateTime(_to.year, _to.month);

  /// The month on the left when wide. Its own, always before [_month] but
  /// not always just before: Start and End can be months or years apart,
  /// and choosing one side's month never moves the other's to its year.
  late DateTime _left = _leftFor(_from, _month);

  /// The start's month when it is before [right], else the month before it.
  static DateTime _leftFor(DateTime from, DateTime right) {
    final start = DateTime(from.year, from.month);
    return start.isBefore(right) ? start : DateTime(right.year, right.month - 1);
  }

  /// The end the next click on a day sets; its field has the dark border.
  _End _active = _End.start;

  /// HR clicked a field: the next click changes only that end.
  bool _pinned = false;

  /// The day under the pointer, to preview the period while ending it.
  DateTime? _hover;

  /// What is typed right now can't be used yet.
  bool _typedUnusable = false;

  /// Why a typed date was refused, once HR left the field or pressed Enter.
  String? _error;

  /// Enter on the start is moving the cursor on to the end.
  bool _movingOn = false;

  /// The month chooser: open over the left month, the right one, or closed.
  bool? _chooserOnLeft;
  int _chooserYear = 0;

  final _fields = {_End.start: TextEditingController(), _End.end: TextEditingController()};
  late final _focus = {
    for (final end in _End.values) end: FocusNode()..addListener(() => _focusChanged(end)),
  };
  var _fieldsFilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_fieldsFilled) {
      _fieldsFilled = true;
      _fillFields();
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  DateTime get _today => DateTime(widget.today.year, widget.today.month, widget.today.day);
  DateTime get _thisMonth => DateTime(widget.today.year, widget.today.month);
  DateTime _dateOf(_End end) => end == _End.start ? _from : _to;

  void _fillFields() {
    _fields[_End.start]!.text = PeriodText.date(context, _from);
    _fields[_End.end]!.text = PeriodText.date(context, _to);
    _typedUnusable = false;
    _error = null;
  }

  ChosenPeriod get _draft => ChosenPeriod(_preset, _from, _to);

  bool _valid(DateTime from, DateTime to) => ChosenPeriod(PeriodPreset.custom, from, to).isValid(widget.today);

  bool get _mayApply => !_typedUnusable && _error == null && _draft.isValid(widget.today);

  void _apply() {
    if (_mayApply) Navigator.of(context).pop(_draft);
  }

  /// Brings [date]'s month into view; a start goes to the left month, an
  /// end to the right one, and the other side stays where it is.
  void _show(DateTime date, {required bool asStart}) {
    final month = DateTime(date.year, date.month);
    if (month == _month || (widget.wide && month == _left)) return;
    widget.wide && asStart ? _showLeft(month) : _showRight(month);
  }

  /// The right month becomes [month] (never after this one); the left one
  /// moves only when it would no longer be before it.
  void _showRight(DateTime month) {
    _month = month.isAfter(_thisMonth) ? _thisMonth : month;
    if (!_left.isBefore(_month)) _left = DateTime(_month.year, _month.month - 1);
  }

  /// The left month becomes [month] (never this one or later); the right one
  /// moves only when it would no longer be after it.
  void _showLeft(DateTime month) {
    final latest = DateTime(_thisMonth.year, _thisMonth.month - 1);
    _left = month.isAfter(latest) ? latest : month;
    if (!_month.isAfter(_left)) _month = DateTime(_left.year, _left.month + 1);
  }

  void _pickPreset(PeriodPreset preset) => setState(() {
    _preset = preset;
    _active = _End.start;
    _pinned = false;
    _chooserOnLeft = null;
    if (preset != PeriodPreset.custom) {
      final period = ChosenPeriod.of(preset, widget.today);
      _from = period.from;
      _to = period.to;
      _month = DateTime(_to.year, _to.month);
      _left = _leftFor(_from, _month);
      _fillFields();
    }
  });

  /// Two clicks choose a period, in either order. After a click on a field,
  /// the next click changes only that end.
  void _pickDay(DateTime day) {
    setState(() {
      _preset = PeriodPreset.custom;
      if (_active == _End.start) {
        if (_pinned && !day.isAfter(_to) && _valid(day, _to)) {
          _from = day;
        } else {
          _from = _to = day;
        }
        _active = _End.end;
      } else {
        if (day.isBefore(_from)) {
          _from = day;
          if (!_valid(_from, _to)) _to = day;
        } else {
          _to = day;
        }
        _active = _End.start;
      }
      _pinned = false;
      _hover = null;
      _fillFields();
    });
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _hovered(DateTime day, bool over) {
    final next = over ? day : (_hover == day ? null : _hover);
    if (next != _hover) setState(() => _hover = next);
  }

  /// A field got the cursor: it is the end being set, and its month shows.
  /// It lost it: what was typed is read.
  void _focusChanged(_End end) {
    if (!mounted) return;
    if (_focus[end]!.hasFocus) {
      setState(() {
        _active = end;
        _pinned = true;
        _chooserOnLeft = null;
        // Enter on the start moves on to the end, and the calendar stays.
        if (!_movingOn) _show(_dateOf(end), asStart: end == _End.start);
        _movingOn = false;
      });
    } else {
      _commit(end);
    }
  }

  /// While typing: a date that fits is taken at once, so the calendar
  /// follows; anything else only holds Apply back until the field is left.
  void _typed(_End end) {
    final date = PeriodText.parseDate(context, _fields[end]!.text, today: widget.today);
    final from = end == _End.start ? date : _from, to = end == _End.end ? date : _to;
    setState(() {
      _error = null;
      _typedUnusable = date == null || !_valid(from!, to!);
      if (_typedUnusable) return;
      _preset = PeriodPreset.custom;
      _from = from!;
      _to = to!;
      _show(date!, asStart: end == _End.start);
    });
  }

  /// Reads what was typed in [end]'s field and tidies it; says why when it
  /// can't be used. A date beyond the other end moves that end with it.
  bool _commit(_End end) {
    final text = _fields[end]!.text;
    if (text == PeriodText.date(context, _dateOf(end)) && !_typedUnusable) return _error == null;
    final date = PeriodText.parseDate(context, text, today: widget.today);
    String? error;
    if (date == null) {
      error = context.t(AdminTextKeys.periodDateUnreadable);
    } else if (date.isAfter(_today)) {
      error = context.t(AdminTextKeys.periodDateFuture);
    } else {
      var from = end == _End.start ? date : _from, to = end == _End.end ? date : _to;
      if (to.isBefore(from)) from = to = date;
      if (_valid(from, to)) {
        setState(() {
          _preset = PeriodPreset.custom;
          _from = from;
          _to = to;
          _show(date, asStart: end == _End.start);
          _fillFields();
        });
        return true;
      }
      error = context.t(AdminTextKeys.periodTooLong, args: {'days': Dashboard.maxDays});
    }
    setState(() {
      _error = error;
      _typedUnusable = true;
    });
    return false;
  }

  /// Enter: the start moves on to the end; the end applies.
  void _submitted(_End end) {
    if (!_commit(end)) return;
    if (end == _End.start) {
      _movingOn = true;
      _focus[_End.end]!.requestFocus();
    } else {
      _apply();
    }
  }

  void _moveMonth(int by) => setState(() {
    _chooserOnLeft = null;
    _month = DateTime(_month.year, _month.month + by);
    _left = DateTime(_left.year, _left.month + by);
  });

  bool get _atThisMonth => _month == _thisMonth;

  /// While ending a period, days too far from its start can't be chosen.
  bool _selectable(DateTime day) => _active == _End.start || day.isBefore(_from) || _valid(_from, day);

  /// The days the next click would add, shaded while the pointer is on one.
  DateTime? get _previewTo {
    final hover = _hover;
    return _active == _End.end && hover != null && hover.isAfter(_from) ? hover : null;
  }

  Widget _shortcut(PeriodPreset preset, {required bool list}) {
    final selected = preset == _preset;
    // Reached with the keyboard: a thin outline, never a fill, so only the chosen shortcut looks chosen.
    final outlined = _focusedPreset == preset && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Material(
      color: selected ? JitanColors.inputFill : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: outlined ? const BorderSide(color: JitanColors.ink, width: 1.5) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        focusColor: Colors.transparent,
        onFocusChange: (focused) => setState(() {
          if (focused) {
            _focusedPreset = preset;
          } else if (_focusedPreset == preset) {
            _focusedPreset = null;
          }
        }),
        onTap: () => _pickPreset(preset),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: list ? 9 : 7),
          child: Text(
            context.t(preset.labelKey),
            style: JitanTextStyles.tableCell.copyWith(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  static final _labelStyle = JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted);
  static final _noteStyle = JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted);

  /// A labelled date; the end being set has the dark border.
  /// [info]: how to use the fields, behind an ⓘ beside the label.
  Widget _dateField(_End end, String labelKey, {String? info}) {
    final active = _active == end;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(JitanDimensions.inputRadius),
      borderSide: BorderSide(color: active ? JitanColors.ink : JitanColors.inputBorder, width: active ? 1.5 : 1),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        // Both labels keep one height, with or without the ⓘ.
        SizedBox(
          height: 16,
          child: Row(
            children: [
              ExcludeSemantics(child: Text(context.t(labelKey), style: _labelStyle)),
              if (info != null)
                SizedBox(
                  width: 24,
                  child: OverflowBox(maxHeight: 24, child: JitanInfoIcon(message: info)),
                ),
            ],
          ),
        ),
        Semantics(
          label: context.t(labelKey),
          child: TextField(
            controller: _fields[end],
            focusNode: _focus[end],
            onChanged: (_) => _typed(end),
            onSubmitted: (_) => _submitted(end),
            style: JitanTextStyles.tableCell,
            decoration: jitanFieldDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            ).copyWith(enabledBorder: border, focusedBorder: border),
          ),
        ),
      ],
    );
  }

  /// Start → End, and an ⓘ that says how to use them. Nothing else: why a
  /// date was refused stands by the buttons ([_summary]).
  Widget _dateFields() => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Flexible(
        child: SizedBox(
          width: 170,
          child: _dateField(_End.start, AdminTextKeys.periodStart, info: context.t(AdminTextKeys.periodHint)),
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(10, 0, 10, 12),
        child: Icon(Icons.arrow_forward, size: 16, color: JitanColors.inkMuted),
      ),
      Flexible(child: SizedBox(width: 170, child: _dateField(_End.end, AdminTextKeys.periodEnd))),
    ],
  );

  /// "5 Jan – 11 Dec 2026 · 341 days"; or why a typed date was refused,
  /// here so the picker keeps its size.
  Widget _summary() {
    if (_error case final error?) {
      return Text(error, maxLines: 2, overflow: TextOverflow.ellipsis, style: _noteStyle.copyWith(color: JitanColors.error));
    }
    final days = DateTime.utc(_to.year, _to.month, _to.day).difference(DateTime.utc(_from.year, _from.month, _from.day)).inDays + 1;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: PeriodText.range(context, _from, _to),
            style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          TextSpan(
            text: '  ·  ${context.tPlural(AdminTextKeys.periodDays, days)}',
            style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _arrow(IconData icon, String key, VoidCallback? onPressed) => IconButton(
    tooltip: context.t(key),
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
    color: JitanColors.ink,
    disabledColor: JitanColors.inputBorder,
    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
    padding: EdgeInsets.zero,
  );

  /// The month's name, with a ⌄, opens the chooser, to jump months and years at once.
  Widget _monthHeader(DateTime month, {required bool left, required bool previous, required bool next}) {
    final title = Center(
      child: Tooltip(
        message: context.t(AdminTextKeys.periodChooseMonth),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() {
            _chooserOnLeft = _chooserOnLeft == left ? null : left;
            _chooserYear = month.year;
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${context.t(CommonTextKeys.monthLong[month.month - 1])} ${month.year}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: JitanTextStyles.tableCellStrong,
                  ),
                ),
                // Says the name opens the months and years (Figma `1769:1138`).
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down, size: 16, color: JitanColors.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        previous ? _arrow(Icons.chevron_left, AdminTextKeys.periodPreviousMonth, () => _moveMonth(-1)) : const SizedBox(width: 32),
        Expanded(child: title),
        next
            ? _arrow(Icons.chevron_right, AdminTextKeys.periodNextMonth, _atThisMonth ? null : () => _moveMonth(1))
            : const SizedBox(width: 32),
      ],
    );
  }

  /// A year and its twelve months, over the days; months to come are off.
  Widget _monthChooser(DateTime shown, {required bool left}) {
    void choose(int month) => setState(() {
      final chosen = DateTime(_chooserYear, month);
      left && widget.wide ? _showLeft(chosen) : _showRight(chosen);
      _chooserOnLeft = null;
    });
    return DecoratedBox(
      decoration: BoxDecoration(
        color: JitanColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: JitanColors.inputBorder),
        boxShadow: [BoxShadow(color: JitanColors.ink.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _arrow(Icons.chevron_left, AdminTextKeys.periodPreviousYear, () => setState(() => _chooserYear--)),
                  Expanded(
                    child: Text('$_chooserYear', textAlign: TextAlign.center, style: JitanTextStyles.tableCellStrong),
                  ),
                  _arrow(
                    Icons.chevron_right,
                    AdminTextKeys.periodNextYear,
                    _chooserYear >= widget.today.year ? null : () => setState(() => _chooserYear++),
                  ),
                ],
              ),
              for (var row = 0; row < 3; row++)
                Row(
                  spacing: 6,
                  children: [
                    for (var month = row * 4 + 1; month <= row * 4 + 4; month++)
                      Expanded(
                        child: _monthCell(
                          month,
                          selected: shown.year == _chooserYear && shown.month == month,
                          // The left month is always before the right one, so never this month.
                          enabled: left && widget.wide
                              ? DateTime(_chooserYear, month).isBefore(_thisMonth)
                              : !DateTime(_chooserYear, month).isAfter(_thisMonth),
                          onTap: () => choose(month),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _monthCell(int month, {required bool selected, required bool enabled, required VoidCallback onTap}) => Material(
    color: selected ? JitanColors.vermilion : Colors.transparent,
    borderRadius: BorderRadius.circular(9),
    child: InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: enabled ? onTap : null,
      child: SizedBox(
        height: 34,
        child: Center(
          child: Text(
            context.t(CommonTextKeys.monthShort[month - 1]),
            style: JitanTextStyles.tableCell.copyWith(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected
                  ? JitanColors.surface
                  : enabled
                  ? JitanColors.ink
                  : JitanColors.inputBorder,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _monthView(DateTime month, {required bool left, required bool previous, required bool next}) => Column(
    spacing: 8,
    children: [
      _monthHeader(month, left: left, previous: previous, next: next),
      Stack(
        children: [
          JitanMonthGrid(
            month: month,
            from: _from,
            to: _to,
            latest: widget.today,
            today: _today,
            selectable: _selectable,
            onPick: _pickDay,
            previewTo: _previewTo,
            onHover: _hovered,
          ),
          if (_chooserOnLeft == left) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _chooserOnLeft = null),
              ),
            ),
            // Over the whole month, so no day shows half under its edge.
            Positioned.fill(child: _monthChooser(month, left: left)),
          ],
        ],
      ),
    ],
  );

  Widget _buttons() => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 10,
    children: [
      JitanSecondaryButton(
        label: context.t(AdminTextKeys.periodCancel),
        height: JitanDimensions.controlHeight,
        onPressed: () => Navigator.of(context).pop(),
      ),
      JitanPrimaryButton(
        label: context.t(AdminTextKeys.periodApply),
        height: JitanDimensions.controlHeight,
        onPressed: _mayApply ? _apply : null,
      ),
    ],
  );

  /// The period and its length beside the buttons; above them when narrow.
  Widget _footer() => Padding(
    padding: const EdgeInsets.fromLTRB(22, 16, 16, 16),
    child: widget.wide
        ? Row(
            children: [
              Expanded(child: _summary()),
              const SizedBox(width: 16),
              _buttons(),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 12,
            children: [
              Align(alignment: Alignment.centerLeft, child: _summary()),
              _buttons(),
            ],
          ),
  );

  Widget _wide() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 160,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final preset in PeriodPreset.values) _shortcut(preset, list: true)],
                ),
              ),
            ),
            const VerticalDivider(width: 1, color: JitanColors.inputBorder),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    _dateFields(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 24,
                      children: [
                        Expanded(
                          child: _monthView(
                            _left,
                            left: true,
                            previous: true,
                            next: false,
                          ),
                        ),
                        Expanded(child: _monthView(_month, left: false, previous: false, next: true)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const Divider(height: 1, color: JitanColors.inputBorder),
      _footer(),
    ],
  );

  Widget _narrow() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Wrap(
              spacing: 2,
              runSpacing: 2,
              children: [for (final preset in PeriodPreset.values) _shortcut(preset, list: false)],
            ),
            _dateFields(),
            _monthView(_month, left: false, previous: true, next: true),
          ],
        ),
      ),
      const Divider(height: 1, color: JitanColors.inputBorder),
      _footer(),
    ],
  );

  /// A hairline and a soft, light shadow: calm, like the page's cards.
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(JitanDimensions.tableCardRadius);
    return SizedBox(
      width: widget.wide ? _PeriodPicker.width : double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          // A wide soft shadow and a small close one, so the picker stands off the page behind it.
          boxShadow: [
            BoxShadow(
              color: JitanColors.ink.withValues(alpha: 0.16),
              blurRadius: 56,
              spreadRadius: -12,
              offset: const Offset(0, 24),
            ),
            BoxShadow(color: JitanColors.ink.withValues(alpha: 0.07), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Material(
          color: JitanColors.surface,
          shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: JitanColors.inputBorder)),
          clipBehavior: Clip.antiAlias,
          child: widget.wide ? _wide() : _narrow(),
        ),
      ),
    );
  }
}
