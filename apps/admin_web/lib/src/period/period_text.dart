import 'package:flutter/widgets.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// How a period and its days are written, on the Dashboard and in Reports.
abstract final class PeriodText {
  static String _month(BuildContext context, DateTime date) => context.t(CommonTextKeys.monthShort[date.month - 1]);

  /// "26 Oct".
  static String shortDate(BuildContext context, DateTime date) => '${date.day} ${_month(context, date)}';

  /// "25 Oct 2026".
  static String date(BuildContext context, DateTime date) => '${shortDate(context, date)} ${date.year}';

  /// "25 – 31 Oct 2026", "28 Sep – 4 Oct 2026", "31 Oct 2026".
  static String range(BuildContext context, DateTime from, DateTime to) {
    if (from == to) return date(context, to);
    if (from.year != to.year) return '${date(context, from)} – ${date(context, to)}';
    if (from.month != to.month) return '${shortDate(context, from)} – ${date(context, to)}';
    return '${from.day} – ${date(context, to)}';
  }

  /// A date however HR types it, as a local date; `null` when it isn't one.
  /// Day first: "25 Oct 2026", "25 october", "oct 25", "25/10/2026",
  /// "25-10-26", "25.10"; also "2026-10-25". Without a year it is the latest
  /// such day up to [today].
  static DateTime? parseDate(BuildContext context, String text, {DateTime? today}) {
    final parts = text.trim().toLowerCase().split(RegExp(r'[\s/.,\-]+')).where((p) => p.isNotEmpty).toList();
    if (parts.length < 2 || parts.length > 3) return null;

    int? monthOf(String word) {
      if (word.length < 3) return null;
      for (var i = 0; i < 12; i++) {
        final short = context.t(CommonTextKeys.monthShort[i]).toLowerCase();
        final long = context.t(CommonTextKeys.monthLong[i]).toLowerCase();
        if (word == short || long.startsWith(word)) return i + 1;
      }
      return null;
    }

    final numbers = [for (final p in parts) int.tryParse(p)];
    final words = [for (final (i, n) in numbers.indexed) if (n == null) i];
    int? day, month, year;
    String? yearText;
    if (words.isEmpty) {
      if (parts.length == 3 && parts[0].length == 4) {
        (year, month, day, yearText) = (numbers[0], numbers[1], numbers[2], parts[0]);
      } else {
        (day, month) = (numbers[0], numbers[1]);
        if (parts.length == 3) (year, yearText) = (numbers[2], parts[2]);
      }
    } else if (words.length == 1 && words.single < 2) {
      month = monthOf(parts[words.single]);
      day = numbers[1 - words.single];
      if (parts.length == 3) (year, yearText) = (numbers[2], parts[2]);
    } else {
      return null;
    }
    if (day == null || month == null || day < 1 || month < 1 || month > 12) return null;

    final now = today ?? DateTime.now();
    if (yearText == null) {
      year = now.year;
      if (DateTime(year, month, day).isAfter(DateTime(now.year, now.month, now.day))) year--;
    } else if (yearText.length == 2) {
      year = 2000 + year!;
    } else if (yearText.length != 4) {
      return null;
    }
    final date = DateTime(year!, month, day);
    return date.month == month && date.day == day ? date : null;
  }
}
