import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:jitan_models/jitan_models.dart';

/// An address the map knows: what HR picks from the suggestions, or what is
/// at the spot HR clicked.
class AddressSuggestion {
  const AddressSuggestion({
    required this.title,
    required this.detail,
    required this.street,
    required this.point,
    this.number,
    this.zipcode,
    this.city,
  });

  /// "Industriepark 12".
  final String title;

  /// "8790 Waregem, West Flanders, Belgium".
  final String detail;

  final String street;
  final String? number;
  final String? zipcode;
  final String? city;
  final GeoPoint point;

  /// "Industriepark 12, 8790 Waregem": what the search box says once picked.
  String get line => [
    title,
    [zipcode, city].whereType<String>().join(' '),
  ].where((t) => t.isNotEmpty).join(', ');
}

/// Finds addresses on the map (Mapbox Geocoding), so HR picks a real address
/// in place of typing one. Only what HR typed, or the spot HR clicked, goes
/// to Mapbox. A failure is never an error: nothing is found, and HR places
/// the pin by hand.
class AddressGeocoder {
  AddressGeocoder(this._token, {http.Client? httpClient}) : _http = httpClient ?? http.Client();

  final String _token;
  final http.Client _http;

  static const _host = 'api.mapbox.com';
  static const _suggestionCount = 5;

  /// The best match for [address]; `null` when there is none or Mapbox can't
  /// be reached.
  Future<GeoPoint?> find(String address) async {
    final features = await _features('/search/geocode/v6/forward', {'q': address, 'limit': '1'});
    return features.isEmpty ? null : _point(features.first);
  }

  /// Addresses that start like [text], the nearest to [near] first (or to
  /// where HR is, without a pin yet). Empty when there is none.
  Future<List<AddressSuggestion>> suggest(String text, {GeoPoint? near}) async {
    final features = await _features('/search/geocode/v6/forward', {
      'q': text,
      'autocomplete': 'true',
      'types': 'address,street',
      'limit': '$_suggestionCount',
      'proximity': near == null ? 'ip' : '${near.longitude},${near.latitude}',
    });
    return [for (final feature in features) ?_suggestion(feature)];
  }

  /// The address at [point]; `null` when the map knows none there.
  Future<AddressSuggestion?> at(GeoPoint point) async {
    final features = await _features('/search/geocode/v6/reverse', {
      'longitude': '${point.longitude}',
      'latitude': '${point.latitude}',
      'types': 'address',
      'limit': '1',
    });
    return features.isEmpty ? null : _suggestion(features.first);
  }

  Future<List<Map<String, Object?>>> _features(String path, Map<String, String> query) async {
    try {
      final response = await _http.get(Uri.https(_host, path, {...query, 'access_token': _token}));
      if (response.statusCode != 200) return const [];
      final features = (jsonDecode(response.body) as Map<String, Object?>)['features']! as List<Object?>;
      return features.cast<Map<String, Object?>>();
    } on Exception {
      return const [];
    } on TypeError {
      return const [];
    }
  }

  static GeoPoint? _point(Map<String, Object?> feature) {
    try {
      final geometry = feature['geometry']! as Map<String, Object?>;
      final coordinates = geometry['coordinates']! as List<Object?>;
      return GeoPoint(latitude: (coordinates[1]! as num).toDouble(), longitude: (coordinates[0]! as num).toDouble());
    } on TypeError {
      return null;
    }
  }

  /// `null` for an answer without a street or a usable spot.
  static AddressSuggestion? _suggestion(Map<String, Object?> feature) {
    final point = _point(feature);
    final properties = feature['properties'];
    if (point == null || !point.isValid || properties is! Map<String, Object?>) return null;
    final context = properties['context'];
    Map<String, Object?> part(String name) {
      final value = context is Map<String, Object?> ? context[name] : null;
      return value is Map<String, Object?> ? value : const {};
    }

    String? text(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;
    final street = text(part('address')['street_name']) ?? text(part('street')['name']);
    final title = text(properties['name']);
    if (street == null || title == null) return null;
    return AddressSuggestion(
      title: title,
      detail: text(properties['place_formatted']) ?? '',
      street: street,
      number: text(part('address')['address_number']),
      zipcode: text(part('postcode')['name']),
      city: text(part('place')['name']) ?? text(part('locality')['name']),
      point: point,
    );
  }
}
