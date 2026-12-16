import 'package:jitan_models/jitan_models.dart';

import '../reports/report_export.dart';

/// Time records as a file (Excel or CSV, written as the reports are): one
/// row per employee per day, the detail behind a report's totals. Nothing
/// is stored (D24). Times are the workplace's local `HH:mm`, as the server
/// gave them; a time that is not there is an empty cell.
abstract final class TimeRecordExport {
  /// [status] and [method] are the words HR sees on the page.
  static List<Object> row(TimeRecordDay day, {required String status, required String method}) => [
    TimeRecordDay.dateText(day.date),
    day.employeeCode,
    day.firstName ?? '',
    day.lastName ?? '',
    day.start?.roundedLocal ?? '',
    day.finish?.roundedLocal ?? '',
    day.start?.actualLocal ?? '',
    day.finish?.actualLocal ?? '',
    method,
    status,
    _reason(day),
  ];

  /// Why a time was corrected or the day is not a work day; two different
  /// reasons are both given.
  static String _reason(TimeRecordDay day) => {
    for (final reason in [day.nonWorkReason, day.start?.reason, day.finish?.reason])
      if (reason != null && reason.trim().isNotEmpty) reason.trim(),
  }.join(' / ');

  static List<int> excel(List<String> titles, List<List<Object>> rows) => ReportExport.excelOf(titles, rows);

  static List<int> csv(List<String> titles, List<List<Object>> rows) => ReportExport.csvOf(titles, rows);

  /// `jitan-time-records-2026-12-10_2026-12-16.xlsx`.
  static String fileName(DateTime from, DateTime to, String extension) =>
      'jitan-time-records-${TimeRecordDay.dateText(from)}_${TimeRecordDay.dateText(to)}.$extension';
}
