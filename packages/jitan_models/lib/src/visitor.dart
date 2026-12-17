import 'dart:convert';
import 'dart:typed_data';

import 'json_reading.dart';

/// The rules of a visitor's details, the same on the tablet and the server
/// (GAP-10: the proposed `tblVisit`, whose column sizes these are).
abstract final class VisitRules {
  static const maxNameLength = 100;
  static const maxPhoneLength = 30;
  static const maxCompanyLength = 100;
  static const maxHostLength = 100;
  static const maxPlateLength = 20;

  /// A phone number here only finds the visit again when the visitor leaves,
  /// so no country code is asked for: digits, with spaces and `+ ( ) - . /`.
  static const minPhoneDigits = 6;
  static const maxPhoneDigits = 15;

  static final _phoneSigns = RegExp(r'^[0-9 +()./\-]*$');

  /// Only the digits of [phone]: what two phone numbers are compared by.
  static String phoneDigits(String phone) => phone.replaceAll(RegExp('[^0-9]'), '');

  static bool isPhone(String phone) {
    final digits = phoneDigits(phone).length;
    return _phoneSigns.hasMatch(phone) && digits >= minPhoneDigits && digits <= maxPhoneDigits;
  }

  /// How long a visitor's face photo is kept, from their arrival (product
  /// owner, 2026-12-17). After that the server removes it and never shows it.
  static const photoKeptFor = Duration(days: 7);

  /// The largest photo the tablet may send: a JPEG of a face, not a poster.
  static const maxPhotoBytes = 300 * 1024;

  /// Whether [bytes] is a JPEG no larger than [maxPhotoBytes].
  static bool isPhoto(Uint8List bytes) =>
      bytes.length >= 3 && bytes.length <= maxPhotoBytes && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
}

/// Body of `POST /terminal/visits`: a visitor arriving at the tablet.
class VisitCheckInRequest {
  VisitCheckInRequest({
    required String name,
    required String phone,
    required String host,
    String? company,
    String? plate,
    this.photo,
    required this.at,
  }) : name = name.trim(),
       phone = phone.trim(),
       host = host.trim(),
       company = _blankToNull(company),
       plate = _blankToNull(plate);

  factory VisitCheckInRequest.fromJson(Map<String, Object?> json) => VisitCheckInRequest(
    name: json.readString(fieldName),
    phone: json.readString(fieldPhone),
    host: json.readString(fieldHost),
    company: json.readOptionalString(fieldCompany),
    plate: json.readOptionalString(fieldPlate),
    photo: json.readOptionalString(fieldPhoto),
    at: _moment(json, fieldAt),
  );

  static const fieldName = 'name';
  static const fieldPhone = 'phone';
  static const fieldHost = 'host';
  static const fieldCompany = 'company';
  static const fieldPlate = 'plate';
  static const fieldPhoto = 'photo';
  static const fieldAt = 'at';

  final String name;
  final String phone;

  /// Who they came for, as they typed it: the tablet shows no employee list.
  final String host;
  final String? company;
  final String? plate;

  /// Their face, a JPEG in base64, or `null` when they skipped it. Personal
  /// data: never logged, kept for [VisitRules.photoKeptFor].
  final String? photo;

  /// When they checked in, on the tablet's clock.
  final DateTime at;

  Map<String, Object?> toJson() => {
    fieldName: name,
    fieldPhone: phone,
    fieldHost: host,
    fieldCompany: company,
    fieldPlate: plate,
    fieldPhoto: photo,
    fieldAt: at.toUtc().toIso8601String(),
  };
}

/// Body of `POST /terminal/visits/find`: the phone number a visitor gave when
/// they arrived.
class VisitFindRequest {
  VisitFindRequest({required String phone}) : phone = phone.trim();

  factory VisitFindRequest.fromJson(Map<String, Object?> json) =>
      VisitFindRequest(phone: json.readString(VisitCheckInRequest.fieldPhone));

  final String phone;

  Map<String, Object?> toJson() => {VisitCheckInRequest.fieldPhone: phone};
}

/// Body of `POST /terminal/visits/check-out`. The phone number is sent again:
/// a visit's number alone checks nobody out.
class VisitCheckOutRequest {
  VisitCheckOutRequest({required this.visitId, required String phone, required this.at}) : phone = phone.trim();

  factory VisitCheckOutRequest.fromJson(Map<String, Object?> json) => VisitCheckOutRequest(
    visitId: json.readInt(fieldVisitId),
    phone: json.readString(VisitCheckInRequest.fieldPhone),
    at: _moment(json, VisitCheckInRequest.fieldAt),
  );

  static const fieldVisitId = 'visitId';

  final int visitId;
  final String phone;
  final DateTime at;

  Map<String, Object?> toJson() => {
    fieldVisitId: visitId,
    VisitCheckInRequest.fieldPhone: phone,
    VisitCheckInRequest.fieldAt: at.toUtc().toIso8601String(),
  };
}

/// A visit as the tablet shows it: no phone number, company or number plate.
/// [timeLocal] is the workplace's clock, `HH:mm`: when they arrived, or when
/// they left in the answer to a check-out.
class TabletVisit {
  const TabletVisit({required this.id, required this.name, required this.host, required this.timeLocal});

  factory TabletVisit.fromJson(Map<String, Object?> json) => TabletVisit(
    id: json.readInt('id'),
    name: json.readString('name'),
    host: json.readString('host'),
    timeLocal: json.readString('timeLocal'),
  );

  final int id;
  final String name;
  final String host;
  final String timeLocal;

  /// The first word of the name, for "Welcome, Sarah".
  String get firstName => name.split(RegExp(r'\s+')).first;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'host': host, 'timeLocal': timeLocal};
}

/// Response of `POST /terminal/visits/find`: the visitors still inside who
/// gave that phone number.
class TabletVisitList {
  const TabletVisitList({required this.visits});

  factory TabletVisitList.fromJson(Map<String, Object?> json) =>
      TabletVisitList(visits: json.readObjectList('visits').map(TabletVisit.fromJson).toList());

  final List<TabletVisit> visits;

  Map<String, Object?> toJson() => {'visits': visits.map((v) => v.toJson()).toList()};
}

/// A visit as HR sees it. Times are UTC; [day] and the `…Local` times are the
/// workplace's, worked out by the server.
class Visit {
  const Visit({
    required this.id,
    required this.name,
    required this.phone,
    required this.host,
    this.company,
    this.plate,
    required this.arrival,
    this.departure,
    required this.day,
    required this.isToday,
    required this.arrivalLocal,
    this.departureLocal,
    required this.terminalName,
    this.hasPhoto = false,
  });

  factory Visit.fromJson(Map<String, Object?> json) => Visit(
    id: json.readInt('id'),
    name: json.readString('name'),
    phone: json.readString('phone'),
    host: json.readString('host'),
    company: json.readOptionalString('company'),
    plate: json.readOptionalString('plate'),
    arrival: json.readOptionalDateTime('arrival') ?? (throw const FormatException('"arrival" is required.')),
    departure: json.readOptionalDateTime('departure'),
    day: json.readString('day'),
    isToday: json.readBool('isToday'),
    arrivalLocal: json.readString('arrivalLocal'),
    departureLocal: json.readOptionalString('departureLocal'),
    terminalName: json.readString('terminalName'),
    hasPhoto: json.readOptionalBool('hasPhoto') ?? false,
  );

  final int id;
  final String name;
  final String phone;
  final String host;
  final String? company;
  final String? plate;
  final DateTime arrival;

  /// `null` while they are still inside.
  final DateTime? departure;

  /// The day they arrived, `yyyy-MM-dd`.
  final String day;

  /// Whether [day] is today at the workplace.
  final bool isToday;
  final String arrivalLocal;
  final String? departureLocal;

  /// The tablet they checked in at.
  final String terminalName;

  /// Whether their face photo can be shown (`GET /visitors/{id}/photo`):
  /// they took one, and it is not older than [VisitRules.photoKeptFor].
  final bool hasPhoto;

  bool get isHere => departure == null;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'host': host,
    'company': company,
    'plate': plate,
    'arrival': arrival.toUtc().toIso8601String(),
    'departure': departure?.toUtc().toIso8601String(),
    'day': day,
    'isToday': isToday,
    'arrivalLocal': arrivalLocal,
    'departureLocal': departureLocal,
    'terminalName': terminalName,
    'hasPhoto': hasPhoto,
  };
}

/// Response of `GET /visitors/{id}/photo`: the visitor's face, a JPEG in
/// base64. Sent with `no-store`.
class VisitPhotoResponse {
  const VisitPhotoResponse({required this.photo});

  factory VisitPhotoResponse.fromJson(Map<String, Object?> json) =>
      VisitPhotoResponse(photo: json.readString(VisitCheckInRequest.fieldPhoto));

  final String photo;

  /// The JPEG's bytes; `null` when it is not valid base64.
  Uint8List? get bytes {
    try {
      return base64Decode(photo);
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?> toJson() => {VisitCheckInRequest.fieldPhoto: photo};
}

/// Response of `GET /visitors?from=…&to=…` (Figma `1762:2`): everyone still
/// inside, whenever they came, and the visits that began in the period (workplace
/// dates, both included), each newest first.
class VisitListResponse {
  const VisitListResponse({required this.inside, required this.visits});

  factory VisitListResponse.fromJson(Map<String, Object?> json) => VisitListResponse(
    inside: json.readObjectList('inside').map(Visit.fromJson).toList(),
    visits: json.readObjectList('visits').map(Visit.fromJson).toList(),
  );

  /// "Inside now": not checked out yet.
  final List<Visit> inside;

  /// "All visits": those that began in the period.
  final List<Visit> visits;

  Map<String, Object?> toJson() => {
    'inside': inside.map((v) => v.toJson()).toList(),
    'visits': visits.map((v) => v.toJson()).toList(),
  };
}

/// Response of `GET /features`: what this installation offers beyond IT's
/// database, so a client shows only what works.
class ServerFeatures {
  const ServerFeatures({this.visitors = false, this.birthdays = false});

  factory ServerFeatures.fromJson(Map<String, Object?> json) => ServerFeatures(
    visitors: json.readOptionalBool('visitors') ?? false,
    birthdays: json.readOptionalBool('birthdays') ?? false,
  );

  /// Visitors need the proposed `tblVisit` (GAP-10).
  final bool visitors;

  /// Birthdays need the proposed `tblUser.userBirthDay`/`userBirthMonth`
  /// (GAP-16).
  final bool birthdays;

  Map<String, Object?> toJson() => {'visitors': visitors, 'birthdays': birthdays};
}

String? _blankToNull(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? null : text;
}

DateTime _moment(Map<String, Object?> json, String field) {
  final value = json.readString(field);
  if (!RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(value)) {
    throw FormatException('"$field" must be a moment with an offset.');
  }
  return DateTime.parse(value).toUtc();
}
