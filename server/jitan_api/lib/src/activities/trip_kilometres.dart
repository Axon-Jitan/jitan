import 'package:jitan_models/jitan_models.dart';

import '../database/sql_executor.dart';
import '../locations/location_repository.dart';
import '../routing/driving_distance.dart';
import '../time_registration/workplace_clock.dart';
import 'activity_repository.dart';

/// Trips and their distance. [unknown]: trips counted without one, because a
/// place or the route is not known, so [metres] may be too low.
typedef TripTotals = ({int trips, int metres, int unknown});

/// One trip, between two `tblAddress` rows; `null` for a place not known.
typedef Trip = ({int? from, int? to});

/// The Starts and Finishes of one day as registered, oldest first, each with
/// its place when it has one.
typedef DayPlaces = List<BoundaryRow>;

/// [DayPlaces] per employee and workplace day.
typedef PlacesByDay = Map<(int, DateTime), DayPlaces>;

/// Kilometres, calculated when asked and never stored (D23, D40): the normal
/// route of each transport, from where the employee was to where they arrive.
/// The road they actually drove is not known to Jitan.
class TripKilometres {
  TripKilometres({
    required this._activities,
    required this._locations,
    required this._distance,
    required this._executor,
    required this._clock,
  });

  final ActivityRepository _activities;
  final LocationRepository _locations;
  final DrivingDistance _distance;
  final SqlExecutor _executor;
  final WorkplaceClock _clock;

  static const DayPlaces noPlaces = [];

  /// The trips of [day], one day's activities oldest first. Transports in a
  /// row are one trip. Out and back to one place says nothing about where
  /// they went, so that arrival is not known.
  ///
  /// It leaves from the place the phone gave it (D40). A Transport the
  /// employee chose carries their project instead (or nothing), so it leaves
  /// from where they were: the place of the activity before, and for work
  /// on a client's project in-house or the first activity after a start, the
  /// place that start was registered at, from [places] (D53). It arrives at
  /// the place of the activity after (a client project's site is its place,
  /// D44), and with a finish before any other activity, at the place of
  /// that finish. Arriving to work on a client's project in-house, they are
  /// where they stay until they travel again: the place of the finish, of
  /// other work they switch to, or the place the phone gives the next trip.
  static List<Trip> tripsOf(List<ActivityRow> day, [DayPlaces places = noPlaces]) {
    bool isTransport(int i) => day[i].typeName == ActivityRepository.transportType;
    BoundaryRow? startBefore(int i) => places.where((b) => b.isStart && !b.at.isAfter(day[i].at)).lastOrNull;
    // Nothing was registered between the start and activity i.
    bool opens(int i, BoundaryRow? start) => i == 0 || (start != null && day[i - 1].at.isBefore(start.at));
    // Where they were during activity i, which is no transport.
    int? placeOf(int i) {
      final start = startBefore(i);
      final first = opens(i, start);
      if (first && start?.addressId != null) return start!.addressId;
      if (day[i].typeName != ActivityRepository.inHouseType) return day[i].addressId;
      return first || isTransport(i - 1) ? null : placeOf(i - 1);
    }

    BoundaryRow? finishAfter(int i) => places.where((b) => !b.isStart && !b.at.isBefore(day[i].at)).firstOrNull;
    // Where a trip arrives whose last transport is activity i.
    int? arrivesAfter(int i) {
      final finish = finishAfter(i);
      for (var k = i + 1; k < day.length && (finish == null || !day[k].at.isAfter(finish.at)); k++) {
        final place = day[k].addressId;
        if (isTransport(k)) return place != null && place != day[k - 1].addressId ? place : null;
        if (day[k].typeName != ActivityRepository.inHouseType) return place;
      }
      return finish?.addressId;
    }

    final trips = <Trip>[];
    for (var i = 0; i < day.length; i++) {
      if (!isTransport(i) || (i > 0 && isTransport(i - 1))) continue;
      var last = i;
      while (last + 1 < day.length && isTransport(last + 1)) {
        last++;
      }
      final own = day[i].addressId;
      final start = startBefore(i);
      final from = opens(i, start)
          ? own ?? start?.addressId
          : own != null && own != day[i - 1].addressId
          ? own
          : placeOf(i - 1);
      final arrives = arrivesAfter(last);
      trips.add((from: from, to: arrives == from ? null : arrives));
    }
    return trips;
  }

  /// The Starts and Finishes of [userIds] from [from] up to [to], per
  /// employee and workplace day.
  Future<PlacesByDay> placesOf(List<int> userIds, DateTime from, DateTime to) async {
    final places = <(int, DateTime), DayPlaces>{};
    for (final MapEntry(key: userId, value: rows) in (await _activities.boundaries(_executor, userIds, from, to)).entries) {
      for (final row in rows) {
        places.putIfAbsent((userId, dateOf(row.at)), () => []).add(row);
      }
    }
    return places;
  }

  /// The workplace day of [at].
  DateTime dateOf(DateTime at) {
    final local = _clock.wallClockOf(at);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// Each trip of one day's activities with its distance, in order.
  Future<List<({Trip trip, int? metres})>> distancesOf(List<ActivityRow> day, [DayPlaces places = noPlaces]) async {
    final points = await _points();
    return [for (final trip in tripsOf(day, places)) (trip: trip, metres: await _metres(trip, points))];
  }

  Future<int?> _metres(Trip trip, Map<int, GeoPoint> points) async {
    final from = points[trip.from], to = points[trip.to];
    return from == null || to == null ? null : _distance.metres(from, to);
  }

  /// The normal route of each of [trips]; `null` where a place or the route
  /// is not known. Each pair is asked once.
  Future<Map<Trip, int?>> metresOf(Iterable<Trip> trips) async {
    final points = await _points();
    return {for (final trip in trips.toSet()) trip: await _metres(trip, points)};
  }

  /// The totals of one day's activities.
  Future<TripTotals> ofDay(List<ActivityRow> day, [DayPlaces places = noPlaces]) async => _total(tripsOf(day, places), await _points());

  /// Every trip of [userIds] from [from] up to [to], oldest first, each with
  /// its places and its distance or why it has none (the hours report).
  Future<Map<int, List<ReportTrip>>> listOfUsers(List<int> userIds, DateTime from, DateTime to) async {
    final rows = await _activities.ofUsers(_executor, userIds, from, to);
    if (rows.isEmpty) return const {};
    final places = {for (final location in await _locations.all(_executor)) location.id: location};
    final dayPlaces = await placesOf(userIds, from, to);
    final lists = <int, List<ReportTrip>>{};
    for (final MapEntry(key: userId, value: activities) in rows.entries) {
      final days = <DateTime, List<ActivityRow>>{};
      for (final row in activities) {
        final local = _clock.wallClockOf(row.at);
        days.putIfAbsent(DateTime.utc(local.year, local.month, local.day), () => []).add(row);
      }
      final list = <ReportTrip>[];
      for (final MapEntry(key: date, value: day) in days.entries) {
        for (final trip in tripsOf(day, dayPlaces[(userId, date)] ?? noPlaces)) {
          list.add(await describe(date, trip, places));
        }
      }
      if (list.isNotEmpty) lists[userId] = list;
    }
    return lists;
  }

  /// [trip] of [date] among [places]: its distance, or the first thing that
  /// keeps Jitan from telling it. A place that is not known comes before a
  /// place without a location, and that before the route.
  Future<ReportTrip> describe(DateTime date, Trip trip, Map<int, Location> places) async {
    final from = places[trip.from], to = places[trip.to];
    int? metres;
    TripDistanceMissing? missing;
    String? placeName;
    if (from == null || to == null) {
      missing = TripDistanceMissing.unknownPlace;
    } else if (from.point == null || to.point == null) {
      missing = TripDistanceMissing.noLocation;
      placeName = (from.point == null ? from : to).name;
    } else {
      metres = await _distance.metres(from.point!, to.point!);
      if (metres == null) missing = TripDistanceMissing.noRoute;
    }
    return ReportTrip(date: date, fromName: from?.name, toName: to?.name, metres: metres, missing: missing, placeName: placeName);
  }

  /// The totals of [userIds] from [from] up to [to], per employee and
  /// workplace day: one read of the activities and one of the places for
  /// all of them, however many days (the dashboard, Time records).
  Future<Map<(int, DateTime), TripTotals>> byUserDay(List<int> userIds, DateTime from, DateTime to) async {
    final rows = await _activities.ofUsers(_executor, userIds, from, to);
    if (rows.isEmpty) return const {};
    final points = await _points();
    final dayPlaces = await placesOf(userIds, from, to);
    final totals = <(int, DateTime), TripTotals>{};
    for (final MapEntry(key: userId, value: activities) in rows.entries) {
      final days = <DateTime, List<ActivityRow>>{};
      for (final row in activities) {
        final local = _clock.wallClockOf(row.at);
        days.putIfAbsent(DateTime.utc(local.year, local.month, local.day), () => []).add(row);
      }
      for (final MapEntry(key: date, value: day) in days.entries) {
        totals[(userId, date)] = await _total(tripsOf(day, dayPlaces[(userId, date)] ?? noPlaces), points);
      }
    }
    return totals;
  }

  Future<Map<int, GeoPoint>> _points() async => {
    for (final location in await _locations.all(_executor))
      if (location.point != null) location.id: location.point!,
  };

  Future<TripTotals> _total(List<Trip> trips, Map<int, GeoPoint> points) async {
    var metres = 0, unknown = 0;
    for (final trip in trips) {
      final distance = await _metres(trip, points);
      if (distance == null) {
        unknown++;
      } else {
        metres += distance;
      }
    }
    return (trips: trips.length, metres: metres, unknown: unknown);
  }
}
