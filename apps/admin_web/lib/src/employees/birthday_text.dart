import 'package:jitan_models/jitan_models.dart';

/// Reads and writes a birthday as HR types it: "14 March", "14 mar",
/// "March 14", "14/3", "14-3" or "14.3" (day first), with or without a year,
/// which is dropped (only day and month are kept, product owner 2026-12-17).
/// Month names are the shown language's, long ([monthNames]) or short
/// ([shortMonthNames]), January first; any start of three letters or more of
/// a long name counts ("Sept").
class BirthdayText {
  const BirthdayText({required this.monthNames, required this.shortMonthNames});

  final List<String> monthNames;
  final List<String> shortMonthNames;

  static final _numeric = RegExp(r'^(\d{1,2})\s*[/.\-\s]\s*(\d{1,2})(?:\s*[/.\-\s]\s*(\d{2}|\d{4}))?$');
  static final _dayFirst = RegExp(r'^(\d{1,2})\.?\s*([^\d\s,.]+)\.?(?:[\s,]+\d{4})?$', unicode: true);
  static final _monthFirst = RegExp(r'^([^\d\s,.]+)\.?\s*(\d{1,2})(?:[\s,]+\d{4})?$', unicode: true);

  /// `null` for a blank text.
  Birthday? parse(String text) => switch (read(text)) {
    (birthday: final b, valid: true) => b,
    _ => null,
  };

  /// The birthday in [text]; `valid` is false when something was typed that
  /// is not a real day and month (30 February, "next week").
  ({Birthday? birthday, bool valid}) read(String text) {
    final value = text.trim();
    if (value.isEmpty) return (birthday: null, valid: true);
    final (int, int)? dayMonth;
    if (_numeric.firstMatch(value) case final m?) {
      dayMonth = (int.parse(m[1]!), int.parse(m[2]!));
    } else if (_dayFirst.firstMatch(value) case final m?) {
      dayMonth = switch (_month(m[2]!)) {
        final month? => (int.parse(m[1]!), month),
        null => null,
      };
    } else if (_monthFirst.firstMatch(value) case final m?) {
      dayMonth = switch (_month(m[1]!)) {
        final month? => (int.parse(m[2]!), month),
        null => null,
      };
    } else {
      dayMonth = null;
    }
    final birthday = dayMonth == null ? null : Birthday.of(dayMonth.$1, dayMonth.$2);
    return (birthday: birthday, valid: birthday != null);
  }

  /// "14 March".
  String format(Birthday birthday) => '${birthday.day} ${monthNames[birthday.month - 1]}';

  int? _month(String word) {
    final w = word.toLowerCase();
    for (var i = 0; i < 12; i++) {
      final long = monthNames[i].toLowerCase();
      if (w == long || w == shortMonthNames[i].toLowerCase() || (w.length >= 3 && long.startsWith(w))) return i + 1;
    }
    return null;
  }
}
