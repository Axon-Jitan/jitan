import 'dart:typed_data';

import 'package:jitan_models/jitan_models.dart';

import 'api_client_exception.dart';
import 'api_transport.dart';

/// HR/Admin's Visitors page.
class VisitorsApi {
  const VisitorsApi(this._transport);

  final ApiTransport _transport;

  /// What this server offers beyond IT's database. A server that doesn't
  /// know the question offers none of it.
  Future<ServerFeatures> features() async {
    try {
      return ServerFeatures.fromJson(await _transport.getJson('features'));
    } on ApiClientException catch (e) {
      if (e.statusCode == 404) return const ServerFeatures();
      rethrow;
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Features: ${e.message}');
    }
  }

  /// Everyone still inside, and the visits that began from [from] to [to]
  /// (workplace dates, both included).
  Future<VisitListResponse> list(DateTime from, DateTime to) async {
    final json = await _transport.getJson(
      'visitors',
      query: {'from': TimeRecordDay.dateText(from), 'to': TimeRecordDay.dateText(to)},
    );
    try {
      return VisitListResponse.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visitors: ${e.message}');
    }
  }

  /// [visit]'s face photo, a JPEG; `null` when there is none any more (it is
  /// kept a week).
  Future<Uint8List?> photo(Visit visit) async {
    final Map<String, Object?> json;
    try {
      json = await _transport.getJson('visitors/${visit.id}/photo');
    } on ApiClientException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
    try {
      return VisitPhotoResponse.fromJson(json).bytes ?? (throw const FormatException('the photo is not base64'));
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visitor photo: ${e.message}');
    }
  }

  /// Removes [visit]'s photo at the visitor's request; the visit as it is
  /// now.
  Future<Visit> removePhoto(Visit visit) async {
    final json = await _transport.deleteJson('visitors/${visit.id}/photo');
    try {
      return Visit.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visit: ${e.message}');
    }
  }

  /// Checks out a visitor who left without doing so.
  Future<Visit> checkOut(Visit visit) async {
    final json = await _transport.postJson('visitors/${visit.id}/check-out', const {});
    try {
      return Visit.fromJson(json);
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visit: ${e.message}');
    }
  }
}
