import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

void main() {
  test('only real days: 29 February yes, 30 February, day 0 and month 13 no', () {
    expect(Birthday.of(29, 2), isNotNull);
    expect(Birthday.of(31, 12), isNotNull);
    expect(Birthday.of(30, 2), isNull);
    expect(Birthday.of(31, 4), isNull);
    expect(Birthday.of(0, 1), isNull);
    expect(Birthday.of(1, 13), isNull);
  });

  test('29 February is celebrated on 28 February in a year without one', () {
    final leap = Birthday.of(29, 2)!;
    expect(leap.inYear(2027), DateTime.utc(2027, 2, 28));
    expect(leap.inYear(2028), DateTime.utc(2028, 2, 29));
    expect(leap.isOn(DateTime(2027, 2, 28)), isTrue);
    expect(leap.isOn(DateTime(2028, 2, 28)), isFalse);
  });

  test('next: today counts, a passed day moves to next year', () {
    final b = Birthday.of(14, 3)!;
    expect(b.next(DateTime(2026, 3, 14, 23)), DateTime.utc(2026, 3, 14));
    expect(b.next(DateTime(2026, 3, 15)), DateTime.utc(2027, 3, 14));
  });

  test('JSON both ways; an impossible date fails loudly; never printed', () {
    final b = Birthday.of(14, 3)!;
    expect(Birthday.fromJson(b.toJson()), b);
    expect(() => Birthday.fromJson({'day': 30, 'month': 2}), throwsFormatException);
    expect(b.toString(), isNot(contains('14')));
    final request = CreateEmployeeRequest(firstName: 'A', lastName: 'B', code: 'C', birthday: b);
    expect(CreateEmployeeRequest.fromJson(request.toJson()).birthday, b);
    expect(CreateEmployeeRequest.fromJson(const CreateEmployeeRequest(firstName: 'A', lastName: 'B', code: 'C').toJson()).birthday, isNull);
  });
}
