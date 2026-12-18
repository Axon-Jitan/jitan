import '../customise/kept_choices.dart';

/// A column of Time records that HR may switch on or off (Figma `1807:2`,
/// product owner 2026-12-18), in the table's order. Employee is not one: it
/// is always shown. [flex] is its width against the others.
enum TimeRecordColumn {
  counted(170),
  actual(150),
  planned(130),
  worked(170),
  overUnder(130),
  lateOrEarly(170),
  status(385),
  method(130),
  corrected(110),
  nonWorkReason(150),
  away(100),
  transport(100),
  trips(70),
  kilometres(110),
  code(90),
  company(150),
  group(140),
  project(170);

  const TimeRecordColumn(this.flex);

  final int flex;

  /// Counted, Worked and Status, as the page was before Customise (`1766:2`).
  static const defaults = {counted, worked, status};

  /// Kept in this browser.
  static const kept = KeptChoices<TimeRecordColumn>('jitan.timeRecords.columns', values, defaults);
}
