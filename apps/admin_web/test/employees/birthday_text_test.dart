import 'package:admin_web/src/employees/birthday_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';

void main() {
  final text = BirthdayText(
    monthNames: [for (final key in CommonTextKeys.monthLong) builtInEnglish[key]!],
    shortMonthNames: [for (final key in CommonTextKeys.monthShort) builtInEnglish[key]!],
  );

  test('the ways HR types a birthday all read as 14 March', () {
    for (final typed in ['14 March', '14 mar', 'march 14', 'Mar 14', '14/3', '14-3', '14.3', '14.03', ' 14 MARCH ', '14 mar 1990', '14/3/1990']) {
      expect(text.parse(typed), Birthday.of(14, 3), reason: typed);
    }
    expect(text.parse('3 Sept'), Birthday.of(3, 9));
    expect(text.format(Birthday.of(14, 3)!), '14 March');
  });

  test('blank is no birthday; an impossible day or a word is refused', () {
    expect(text.read(''), (birthday: null, valid: true));
    expect(text.read('  '), (birthday: null, valid: true));
    for (final typed in ['30 February', '31/4', '0/1', '14/13', 'next week', '14 ma', 'March']) {
      expect(text.read(typed).valid, isFalse, reason: typed);
    }
    expect(text.parse('29 Feb'), Birthday.of(29, 2));
  });
}
