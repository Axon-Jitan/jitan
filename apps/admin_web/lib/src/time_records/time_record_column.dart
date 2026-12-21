import '../customise/kept_choices.dart';

/// A column of Time records that HR may switch on or off (Figma `1807:2`,
/// product owner 2026-12-18), in the table's order. Employee is not one: it
/// is always shown. [flex] is its width against the others where they fit.
enum TimeRecordColumn {
  counted(170, 120),
  actual(150, 120),
  planned(130, 120),
  worked(170, 90),
  overUnder(150, 150), // "Over or under plan" whole (2026-12-21)
  lateOrEarly(170, 170),
  status(385, 230),
  method(130, 120),
  corrected(110, 100),
  nonWorkReason(170, 175),
  away(100, 90),
  transport(100, 90),
  trips(70, 60),
  kilometres(110, 100),
  code(90, 70),
  company(150, 160),
  group(140, 140),
  project(170, 180);

  const TimeRecordColumn(this.flex, this.minWidth);

  final int flex;

  /// The narrowest it stays readable: with more columns than fit, the
  /// columns keep this and slide sideways (product owner, 2026-12-18).
  final double minWidth;

  /// Counted, Worked and Status, as the page was before Customise (`1766:2`).
  static const defaults = {counted, worked, status};

  /// Kept in this browser.
  static const kept = KeptChoices<TimeRecordColumn>('jitan.timeRecords.columns', values, defaults);
}
