import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';
import 'address_geocoder.dart';

/// The fields of the location dialog. Checks only what the form needs for
/// quick feedback; the server validates everything.
class LocationFormController extends ChangeNotifier {
  LocationFormController({required this._api, required this.location, this._geocoder}) {
    name.text = location?.name ?? '';
    street.text = location?.street ?? '';
    number.text = location?.number ?? '';
    box.text = location?.box ?? '';
    zipcode.text = location?.zipcode ?? '';
    city.text = location?.city ?? '';
    _point = location?.point;
    _radius = location?.radiusMeters ?? defaultRadiusMeters;
    _pinPlaced = _point != null;
    for (final field in [street, number, zipcode, city]) {
      field.addListener(_addressChanged);
    }
    name.addListener(notifyListeners);
    box.addListener(notifyListeners);
  }

  /// A new location's area: the low end of the recommended 50–100 m.
  static const defaultRadiusMeters = 50;

  /// HR chooses the area freely, to the metre (product owner, 2026-12-15).
  static const radiusStepMeters = 1;
  static const _searchDelay = Duration(milliseconds: 700);

  final LocationsApi _api;
  final AddressGeocoder? _geocoder;

  /// `null` when adding.
  final Location? location;

  final name = TextEditingController();
  final street = TextEditingController();
  final number = TextEditingController();
  final box = TextEditingController();
  final zipcode = TextEditingController();
  final city = TextEditingController();

  GeoPoint? _point;
  GeoPoint? get point => _point;

  late int _radius;
  int get radiusMeters => _radius;

  /// The search found no address for what HR typed.
  bool _addressNotFound = false;
  bool get addressNotFound => _addressNotFound;

  /// An address can be searched for (the build has a map).
  bool get canSearch => _geocoder != null;

  /// Shorter than this, a search would match half the country.
  static const minSearchLength = 3;
  static const _lookupDelay = Duration(milliseconds: 500);
  Timer? _lookup;

  /// While a picked address is written into the fields.
  bool _filling = false;

  /// HR set the pin (or it was stored), so the address no longer moves it.
  late bool _pinPlaced;
  Timer? _search;
  String _lastAddress = '';

  bool _busy = false;
  bool get busy => _busy;

  /// Text keys of errors per field.
  String? nameError;
  String? streetError;
  ApiClientException? failure;

  bool get canSave => !_busy && name.text.trim().isNotEmpty && street.text.trim().isNotEmpty && _point != null;

  /// Something differs from the stored location (always true when adding).
  bool get changed {
    final l = location;
    if (l == null) return true;
    String norm(String? v) => (v ?? '').trim();
    return norm(name.text) != norm(l.name) ||
        norm(street.text) != norm(l.street) ||
        norm(number.text) != norm(l.number) ||
        norm(box.text) != norm(l.box) ||
        norm(zipcode.text) != norm(l.zipcode) ||
        norm(city.text) != norm(l.city) ||
        _point != l.point ||
        _radius != l.radiusMeters;
  }

  /// A street and a pin: enough for a place another form names (a project's
  /// client site, D44).
  bool get hasPlace => street.text.trim().isNotEmpty && _point != null;

  /// The address, pin and area as a request named [placeName]; `null`
  /// without a pin.
  LocationRequest? request(String placeName) {
    final point = _point;
    if (point == null) return null;
    return LocationRequest(
      name: placeName,
      street: street.text,
      number: number.text,
      box: box.text,
      zipcode: zipcode.text,
      city: city.text,
      point: point,
      radiusMeters: _radius,
    );
  }

  /// The addresses the map knows for [text], for the list under the search.
  Future<List<AddressSuggestion>> suggest(String text) async {
    final geocoder = _geocoder;
    final typed = text.trim();
    if (geocoder == null || typed.length < minSearchLength) {
      _setNotFound(false);
      return const [];
    }
    final found = await geocoder.suggest(typed, near: _point);
    _setNotFound(found.isEmpty);
    return found;
  }

  void _setNotFound(bool value) {
    if (_addressNotFound == value || _disposed) return;
    _addressNotFound = value;
    notifyListeners();
  }

  /// HR picked [address]: the fields are filled in and the pin goes there.
  void pick(AddressSuggestion address) {
    _fill(address);
    _pinPlaced = true;
    _search?.cancel();
    _lookup?.cancel();
    _point = address.point;
    _addressNotFound = false;
    notifyListeners();
  }

  void _fill(AddressSuggestion address) {
    String cut(String? value, int max) {
      final text = value ?? '';
      return text.length <= max ? text : text.substring(0, max);
    }

    _filling = true;
    street.text = cut(address.street, LocationRequest.maxStreetLength);
    number.text = cut(address.number, LocationRequest.maxNumberLength);
    zipcode.text = cut(address.zipcode, LocationRequest.maxZipcodeLength);
    city.text = cut(address.city, LocationRequest.maxCityLength);
    _filling = false;
  }

  void placePin(GeoPoint point) {
    _pinPlaced = true;
    _search?.cancel();
    _point = point;
    _addressNotFound = false;
    notifyListeners();
    _lookUpAddressAt(point);
  }

  /// With no address typed yet, the one at the pin is filled in. An address
  /// HR typed or picked is never replaced by moving the pin.
  void _lookUpAddressAt(GeoPoint point) {
    final geocoder = _geocoder;
    _lookup?.cancel();
    if (geocoder == null || street.text.trim().isNotEmpty) return;
    _lookup = Timer(_lookupDelay, () async {
      final found = await geocoder.at(point);
      if (found == null || _disposed || street.text.trim().isNotEmpty || _point != point) return;
      _fill(found);
      notifyListeners();
    });
  }

  void setRadius(int meters) {
    _radius = meters;
    notifyListeners();
  }

  void _addressChanged() {
    if (_filling) return;
    notifyListeners();
    final geocoder = _geocoder;
    if (geocoder == null || _pinPlaced) return;
    final address = [
      [street.text.trim(), number.text.trim()].where((t) => t.isNotEmpty).join(' '),
      [zipcode.text.trim(), city.text.trim()].where((t) => t.isNotEmpty).join(' '),
    ].where((t) => t.isNotEmpty).join(', ');
    if (address == _lastAddress || street.text.trim().isEmpty) return;
    _search?.cancel();
    _search = Timer(_searchDelay, () async {
      _lastAddress = address;
      final found = await geocoder.find(address);
      if (found != null && !_pinPlaced && !_disposed) {
        _point = found;
        notifyListeners();
      }
    });
  }

  /// The saved location, or `null` with [nameError] or [failure] set.
  Future<Location?> save() async {
    final point = _point;
    if (point == null) return null;
    _busy = true;
    nameError = streetError = null;
    failure = null;
    notifyListeners();
    final request = this.request(name.text)!;
    try {
      final current = location;
      return current == null ? await _api.create(request) : await _api.update(current.id, request);
    } on ApiClientException catch (e) {
      switch (e.error) {
        case ApiError(code: ApiErrorCode.duplicateLocationName):
          nameError = AdminTextKeys.locationErrorNameDuplicate;
        case ApiError(code: ApiErrorCode.validationFailed, field: LocationRequest.fieldName):
          nameError = AdminTextKeys.locationErrorName;
        case ApiError(code: ApiErrorCode.validationFailed, field: LocationRequest.fieldStreet):
          streetError = AdminTextKeys.locationErrorStreet;
        default:
          failure = e;
      }
      return null;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _search?.cancel();
    _lookup?.cancel();
    for (final field in [name, street, number, box, zipcode, city]) {
      field.dispose();
    }
    super.dispose();
  }
}
