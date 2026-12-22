import 'dart:convert';

import 'package:jitan_models/jitan_models.dart';

import '../device/secure_store.dart';

/// The employee has left a location and the day is still open (D32).
class AwayFromWorkplace {
  const AwayFromWorkplace({required this.addressId, required this.leftAt, this.name, this.onBreak = false});

  final int addressId;
  final DateTime leftAt;

  /// Answered "Break / personal": nothing more to ask until they return.
  final bool onBreak;

  /// The location's name; `null` if the phone no longer knows it.
  final String? name;
}

/// What the phone remembers between geofence events, which wake the app one
/// at a time: when it entered a location, and that it left one. Never sent
/// anywhere; a leaving is only stored on the server once it is a finish, or
/// part of a trip when another location follows (D40).
class WorkplacePresence {
  const WorkplacePresence(this._store);

  final SecureStore _store;

  /// Each location entered has its own key, so entering a second, overlapping
  /// location never overwrites the first one's moment (geofencing review,
  /// 2026-12-22). `presence.entered` alone is the one stored before.
  static const _enteredPrefix = 'presence.entered.';
  static const _oldEnteredKey = 'presence.entered';

  /// Arrivals waiting for the server, each under its own key like trips.
  static const _arrivalPrefix = 'presence.arrival.';

  /// A location entered while the phone's location was faked, kept with its
  /// moment of entering (2026-12-22).
  static const _fakedPrefix = 'presence.faked.';

  /// The local date of a day the phone last saw running ("yyyy-mm-dd").
  static const _workingKey = 'presence.workingOn';

  /// When the places to watch were last loaded.
  static const _placesAtKey = 'presence.placesLoadedAt';
  static const _awayKey = 'presence.away';
  static const _insideKey = 'presence.inside';
  static const _namesKey = 'presence.names';
  static const _refusedKey = 'presence.refused';
  static const _tripOriginKey = 'presence.tripOrigin';
  /// Each trip waiting has its own key, named after the moment it began:
  /// adding or confirming one touches only that key, so the app and the
  /// background isolate (two geofence events at once) can't lose or remove
  /// each other's trips (review 2026-11-16).
  static const _tripPrefix = 'presence.trip.';

  /// Trips as stored before: one (`presence.trip`) or a list
  /// (`presence.trips`); moved to their own keys once read.
  static const _oldTripKey = 'presence.trip';
  static const _oldTripsKey = 'presence.trips';

  /// The employee code the remembered events belong to.
  static const _ownerKey = 'presence.owner';

  /// Called when [code] signs in: events remembered for someone else are
  /// dropped, never sent with this employee's session. Events with no owner
  /// (stored before owners were kept) can't be told apart, so they are
  /// dropped too. The same employee signing in again keeps theirs.
  Future<void> belongTo(String code) async {
    if (await _store.read(_ownerKey) != code) {
      for (final key in [_oldEnteredKey, _awayKey, _insideKey, _tripOriginKey, _oldTripKey, _oldTripsKey, _workingKey]) {
        await _store.delete(key);
      }
      for (final prefix in [_tripPrefix, _enteredPrefix, _arrivalPrefix, _fakedPrefix]) {
        for (final key in await _store.keysStartingWith(prefix)) {
          await _store.delete(key);
        }
      }
    }
    await _store.write(_ownerKey, code);
  }

  /// The places the phone watches, for their names and pins.
  Future<void> savePlaces(List<WatchedPlace> places) => _store.write(
    _namesKey,
    jsonEncode({
      for (final p in places) '${p.id}': {'name': p.name, 'lat': p.point.latitude, 'lng': p.point.longitude},
    }),
  );

  Future<Map<String, Object?>?> _place(int addressId) async {
    final stored = await _store.read(_namesKey);
    if (stored == null) return null;
    final place = (jsonDecode(stored) as Map<String, Object?>)['$addressId'];
    // Stored before pins were kept: the name alone.
    return place is String ? {'name': place} : place as Map<String, Object?>?;
  }

  /// Where [addressId] is, if the phone knows.
  Future<GeoPoint?> pointOf(int addressId) async {
    final place = await _place(addressId);
    final lat = place?['lat'], lng = place?['lng'];
    return lat is num && lng is num ? GeoPoint(latitude: lat.toDouble(), longitude: lng.toDouble()) : null;
  }

  Future<String?> nameOf(int addressId) async => (await _place(addressId))?['name'] as String?;

  Future<void> entered(int addressId, DateTime at) =>
      _store.write('$_enteredPrefix$addressId', at.toUtc().toIso8601String());

  /// The locations entered and not yet registered or left, and when, the
  /// latest last.
  Future<List<({int addressId, DateTime at})>> allEntered() async {
    await _moveOldEntered();
    final entered = <({int addressId, DateTime at})>[];
    for (final key in await _store.keysStartingWith(_enteredPrefix)) {
      final id = int.tryParse(key.substring(_enteredPrefix.length));
      final at = DateTime.tryParse(await _store.read(key) ?? '');
      if (id != null && at != null) entered.add((addressId: id, at: at));
    }
    return entered..sort((a, b) => a.at.compareTo(b.at));
  }

  /// The location entered last and not yet registered or left, and when.
  Future<({int addressId, DateTime at})?> lastEntered() async => (await allEntered()).lastOrNull;

  /// When the phone entered [addressId]; `null` if it did not see it.
  Future<DateTime?> enteredAt(int addressId) async {
    await _moveOldEntered();
    return DateTime.tryParse(await _store.read('$_enteredPrefix$addressId') ?? '');
  }

  Future<void> clearEntered(int addressId) async {
    await _store.delete('$_enteredPrefix$addressId');
    await _store.delete('$_fakedPrefix$addressId');
  }

  /// The phone's location was faked when it entered [addressId].
  Future<void> enteredFaked(int addressId) => _store.write('$_fakedPrefix$addressId', '1');

  Future<bool> wasFaked(int addressId) async => await _store.read('$_fakedPrefix$addressId') != null;

  Future<void> _moveOldEntered() async {
    final stored = await _store.read(_oldEnteredKey);
    if (stored == null) return;
    final json = jsonDecode(stored) as Map<String, Object?>;
    await entered(json['addressId']! as int, DateTime.parse(json['at']! as String));
    await _store.delete(_oldEnteredKey);
  }

  /// An arrival the server hasn't confirmed yet, kept like a trip: the
  /// moment of entering is a fact, and sending it again changes nothing on
  /// the server (geofencing review, 2026-12-22).
  Future<void> holdArrival(RegisterTimeRequest arrival) => _store.write(
    '$_arrivalPrefix${arrival.at.millisecondsSinceEpoch.toString().padLeft(15, '0')}.${arrival.addressId}',
    jsonEncode(arrival.toJson()),
  );

  /// The arrivals waiting, oldest first, each with its key.
  Future<List<({String key, RegisterTimeRequest arrival})>> heldArrivals() async {
    final keys = (await _store.keysStartingWith(_arrivalPrefix))..sort();
    return [
      for (final key in keys)
        if (await _store.read(key) case final stored?)
          (key: key, arrival: RegisterTimeRequest.fromJson(jsonDecode(stored) as Map<String, Object?>)),
    ];
  }

  Future<void> clearHeldArrival(String key) => _store.delete(key);

  /// The day of [date] runs ([running]) or not, as the phone last saw it.
  Future<void> setWorkingOn(DateTime date, {required bool running}) =>
      running ? _store.write(_workingKey, _dateKey(date)) : _store.delete(_workingKey);

  /// Whether the phone last saw the day of [date] running.
  Future<bool> workingOn(DateTime date) async => await _store.read(_workingKey) == _dateKey(date);

  static String _dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// The location the phone is in now: kept from entering until leaving, so
  /// a switch to a client project knows whether it is at one of our own
  /// workplaces. `null` when the phone doesn't know (not on Automatic).
  Future<int?> inside() async => int.tryParse(await _store.read(_insideKey) ?? '');

  Future<void> nowInside(int addressId) => _store.write(_insideKey, '$addressId');

  Future<void> clearInside() => _store.delete(_insideKey);

  Future<void> left(int addressId, DateTime at, {bool onBreak = false}) => _store.write(
    _awayKey,
    jsonEncode({'addressId': addressId, 'leftAt': at.toUtc().toIso8601String(), 'onBreak': onBreak}),
  );

  Future<AwayFromWorkplace?> away() async {
    final stored = await _store.read(_awayKey);
    if (stored == null) return null;
    final json = jsonDecode(stored) as Map<String, Object?>;
    final addressId = json['addressId']! as int;
    return AwayFromWorkplace(
      addressId: addressId,
      leftAt: DateTime.parse(json['leftAt']! as String),
      name: await nameOf(addressId),
      onBreak: json['onBreak'] == true,
    );
  }

  Future<void> clearAway() => _store.delete(_awayKey);

  /// Where the employee came from when they entered a new location. It is a
  /// trip once they stay there; driving past, they are simply still away.
  Future<void> rememberTripOrigin(AwayFromWorkplace away) => _store.write(
    _tripOriginKey,
    jsonEncode({'addressId': away.addressId, 'leftAt': away.leftAt.toUtc().toIso8601String()}),
  );

  Future<({int addressId, DateTime leftAt})?> tripOrigin() async {
    final stored = await _store.read(_tripOriginKey);
    if (stored == null) return null;
    final json = jsonDecode(stored) as Map<String, Object?>;
    return (addressId: json['addressId']! as int, leftAt: DateTime.parse(json['leftAt']! as String));
  }

  Future<void> clearTripOrigin() => _store.delete(_tripOriginKey);

  /// A trip the server hasn't confirmed yet. It never replaces another one
  /// (kilometres are paid); the same trip held twice is one.
  Future<void> holdTrip(TripRequest trip) => _store.write(_keyOf(trip), jsonEncode(trip.toJson()));

  /// The trips waiting, oldest first.
  Future<List<TripRequest>> heldTrips() async {
    await _moveOldTrips();
    final keys = (await _store.keysStartingWith(_tripPrefix))..sort();
    return [
      for (final key in keys)
        if (await _store.read(key) case final stored?) TripRequest.fromJson(jsonDecode(stored) as Map<String, Object?>),
    ];
  }

  /// The oldest trip waiting, or `null`.
  Future<TripRequest?> heldTrip() async => (await heldTrips()).firstOrNull;

  /// [trip] is done: the server confirmed or refused it. Only that trip.
  Future<void> clearHeldTrip(TripRequest trip) => _store.delete(_keyOf(trip));

  /// Zero-padded milliseconds since 1970 of the leaving and the arrival:
  /// sorts in time order, and one trip always has the same key.
  static String _keyOf(TripRequest trip) =>
      '$_tripPrefix${trip.leftAt.millisecondsSinceEpoch.toString().padLeft(15, '0')}'
      '.${trip.arrivedAt.millisecondsSinceEpoch.toString().padLeft(15, '0')}';

  Future<void> _moveOldTrips() async {
    final one = await _store.read(_oldTripKey);
    final list = await _store.read(_oldTripsKey);
    if (one == null && list == null) return;
    for (final json in [
      if (list != null) ...[for (final t in jsonDecode(list) as List<Object?>) t! as Map<String, Object?>],
      if (one != null) jsonDecode(one) as Map<String, Object?>,
    ]) {
      await holdTrip(TripRequest.fromJson(json));
    }
    await _store.delete(_oldTripKey);
    await _store.delete(_oldTripsKey);
  }

  Future<DateTime?> placesLoadedAt() async => DateTime.tryParse(await _store.read(_placesAtKey) ?? '');

  Future<void> setPlacesLoadedAt(DateTime at) => _store.write(_placesAtKey, at.toUtc().toIso8601String());

  /// The phone refused the geofences (Google Location Accuracy off, …).
  Future<bool> geofencesRefused() async => await _store.read(_refusedKey) != null;

  Future<void> setGeofencesRefused(bool refused) =>
      refused ? _store.write(_refusedKey, 'true') : _store.delete(_refusedKey);
}
