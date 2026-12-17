import 'dart:typed_data';

import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

/// A visit for tests: Sarah, still inside, arrived today at 09:48.
Visit visit({
  int id = 1,
  String name = 'Sarah Johnson',
  String? company = 'Coolair',
  String host = 'Kevin De Vos',
  String? plate = '1-ABC-234',
  bool isToday = true,
  String day = '2026-12-16',
  String arrivalLocal = '09:48',
  String? departureLocal,
  bool hasPhoto = false,
}) => Visit(
  id: id,
  name: name,
  phone: '0470 12 34 56',
  host: host,
  company: company,
  plate: plate,
  arrival: DateTime.utc(2026, 12, 16, 8, 48),
  departure: departureLocal == null ? null : DateTime.utc(2026, 12, 16, 9, 5),
  day: day,
  isToday: isToday,
  arrivalLocal: arrivalLocal,
  departureLocal: departureLocal,
  terminalName: 'Almeco Reception',
  hasPhoto: hasPhoto,
);

/// Stand-in for [VisitorsApi].
class FakeVisitorsApi implements VisitorsApi {
  /// Whether this server has visitors at all.
  bool offered = false;
  List<Visit> visits = [];
  ApiClientException? fail;
  ApiClientException? failCheckOut;
  final checkedOut = <int>[];

  /// The photos the server still keeps, by visit.
  Map<int, Uint8List> photos = {};
  final photosAsked = <int>[];

  @override
  Future<ServerFeatures> features() async => ServerFeatures(visitors: offered);

  /// The periods asked for, as `from:to`.
  final periodsAsked = <String>[];

  /// Everyone without a departure is inside; [visits] whose day is in the
  /// period are its visits.
  @override
  Future<VisitListResponse> list(DateTime from, DateTime to) async {
    final first = TimeRecordDay.dateText(from), last = TimeRecordDay.dateText(to);
    periodsAsked.add('$first:$last');
    if (fail case final failure?) throw failure;
    return VisitListResponse(
      inside: [for (final v in visits) if (v.departureLocal == null) v],
      visits: [for (final v in visits) if (v.day.compareTo(first) >= 0 && v.day.compareTo(last) <= 0) v],
    );
  }

  @override
  Future<Uint8List?> photo(Visit of) async {
    photosAsked.add(of.id);
    return photos[of.id];
  }

  final photosRemoved = <int>[];
  ApiClientException? failRemovePhoto;

  @override
  Future<Visit> removePhoto(Visit of) async {
    if (failRemovePhoto case final failure?) throw failure;
    photosRemoved.add(of.id);
    photos.remove(of.id);
    final now = visit(id: of.id, name: of.name, company: of.company, host: of.host, departureLocal: of.departureLocal);
    visits = [for (final other in visits) other.id == of.id ? now : other];
    return now;
  }

  @override
  Future<Visit> checkOut(Visit left) async {
    if (failCheckOut case final failure?) throw failure;
    checkedOut.add(left.id);
    final out = visit(id: left.id, name: left.name, company: left.company, host: left.host, departureLocal: '10:05');
    visits = [for (final other in visits) other.id == left.id ? out : other];
    return out;
  }
}
