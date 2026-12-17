import 'dart:convert';
import 'dart:typed_data';

import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

Map<String, Object?> _wire(Map<String, Object?> json) => jsonDecode(jsonEncode(json)) as Map<String, Object?>;

void main() {
  test('a check-in is trimmed, and blank optional fields are left out', () {
    final request = VisitCheckInRequest(
      name: '  Sarah Johnson ',
      phone: ' 0470 12 34 56 ',
      host: ' Kevin De Vos',
      company: '   ',
      plate: ' 1-ABC-234 ',
      at: DateTime.utc(2026, 12, 16, 8, 48),
    );

    final back = VisitCheckInRequest.fromJson(_wire(request.toJson()));

    expect((back.name, back.phone, back.host), ('Sarah Johnson', '0470 12 34 56', 'Kevin De Vos'));
    expect(back.company, isNull);
    expect(back.plate, '1-ABC-234');
    expect(back.at, DateTime.utc(2026, 12, 16, 8, 48));
  });

  test('a photo travels as base64 and is only a JPEG of a sensible size', () {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    final request = VisitCheckInRequest(
      name: 'Sarah Johnson',
      phone: '0470123456',
      host: 'Kevin',
      photo: base64Encode(jpeg),
      at: DateTime.utc(2026, 12, 16, 8, 48),
    );

    final back = VisitCheckInRequest.fromJson(_wire(request.toJson()));

    expect(VisitPhotoResponse(photo: back.photo!).bytes, jpeg);
    expect(VisitRules.isPhoto(jpeg), isTrue);
    expect(VisitRules.isPhoto(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isFalse, reason: 'a PNG');
    expect(VisitRules.isPhoto(Uint8List(VisitRules.maxPhotoBytes + 1)..setAll(0, [0xFF, 0xD8, 0xFF])), isFalse);
    expect(const VisitPhotoResponse(photo: 'not base64!').bytes, isNull);
    expect(VisitRules.photoKeptFor, const Duration(days: 7));
  });

  test('a moment without an offset is refused', () {
    expect(
      () => VisitCheckInRequest.fromJson({'name': 'A', 'phone': '0470123456', 'host': 'B', 'at': '2026-12-16T08:48:00'}),
      throwsFormatException,
    );
  });

  test('phone numbers are compared by their digits', () {
    expect(VisitRules.phoneDigits('0470 12 34 56'), VisitRules.phoneDigits('0470/12.34.56'));
    expect(VisitRules.isPhone('0470 12 34 56'), isTrue);
    expect(VisitRules.isPhone('+32 470 12 34 56'), isTrue);
    expect(VisitRules.isPhone('12345'), isFalse, reason: 'too short');
    expect(VisitRules.isPhone('0470 12 34 56 x'), isFalse);
    expect(VisitRules.isPhone("0470'; DROP TABLE tblVisit; --"), isFalse);
  });

  test('a visit survives the wire, and says whether they are still inside', () {
    final visit = Visit(
      id: 7,
      name: 'Sarah Johnson',
      phone: '0470 12 34 56',
      host: 'Kevin De Vos',
      company: 'Coolair',
      arrival: DateTime.utc(2026, 12, 16, 8, 48),
      day: '2026-12-16',
      isToday: true,
      arrivalLocal: '09:48',
      terminalName: 'Almeco Reception',
    );

    final back = Visit.fromJson(_wire(visit.toJson()));

    expect(back.isHere, isTrue);
    expect(back.hasPhoto, isFalse, reason: 'no photo unless the server says so');
    expect((back.company, back.plate, back.departureLocal), ('Coolair', null, null));
    expect(back.arrival, DateTime.utc(2026, 12, 16, 8, 48));
  });

  test('the tablet greets a visitor by their first name', () {
    const visit = TabletVisit(id: 1, name: 'Sarah Johnson', host: 'Kevin De Vos', timeLocal: '09:48');
    expect(TabletVisit.fromJson(_wire(visit.toJson())).firstName, 'Sarah');
  });

  test('an older server offers no visitors', () {
    expect(ServerFeatures.fromJson(const {}).visitors, isFalse);
    expect(TerminalInfo.fromJson(const {'id': 1, 'name': 'Reception', 'canScan': true}).visitors, isFalse);
  });
}
