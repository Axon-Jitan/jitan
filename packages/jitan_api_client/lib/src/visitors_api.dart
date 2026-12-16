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

  /// Everyone still inside and the last [VisitListResponse.days] days.
  Future<List<Visit>> list() async {
    final json = await _transport.getJson('visitors');
    try {
      return VisitListResponse.fromJson(json).visits;
    } on FormatException catch (e) {
      throw ApiClientException.invalidResponse(200, 'Visitors: ${e.message}');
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
