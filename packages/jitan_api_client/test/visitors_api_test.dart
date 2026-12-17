import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:test/test.dart';

void main() {
  final visit = Visit(
    id: 7,
    name: 'Sarah Johnson',
    phone: '0470 12 34 56',
    host: 'Kevin De Vos',
    arrival: DateTime.utc(2026, 12, 16, 8, 48),
    day: '2026-12-16',
    isToday: true,
    arrivalLocal: '09:48',
    terminalName: 'Almeco Reception',
  );

  ApiTransport transport(List<http.Request> requests, {int features = 200}) => ApiTransport(
    baseUri: Uri.parse('http://api.test/'),
    httpClient: MockClient((r) async {
      requests.add(r);
      final (status, body) = switch (r.method == 'DELETE' ? 'DELETE ${r.url.path}' : r.url.path) {
        'DELETE /visitors/7/photo' => (200, visit.toJson()),
        '/features' => (features, features == 200 ? const ServerFeatures(visitors: true).toJson() : {'code': 'not_found', 'message': 'x'}),
        '/visitors' => (200, VisitListResponse(inside: [visit], visits: [visit]).toJson()),
        '/visitors/7/photo' => (200, VisitPhotoResponse(photo: base64Encode([0xFF, 0xD8, 0xFF])).toJson()),
        '/visitors/8/photo' => (404, {'code': 'not_found', 'message': 'No photo.'}),
        '/terminal/visits/find' => (200, const TabletVisitList(visits: []).toJson()),
        '/terminal/visits' ||
        '/terminal/visits/check-out' => (200, const TabletVisit(id: 7, name: 'Sarah Johnson', host: 'Kevin De Vos', timeLocal: '09:48').toJson()),
        _ => (200, visit.toJson()),
      };
      return http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
    }),
  );

  test('HR lists visitors and checks one out', () async {
    final requests = <http.Request>[];
    final api = VisitorsApi(transport(requests));

    expect((await api.features()).visitors, isTrue);
    final list = await api.list(DateTime(2026, 12, 10), DateTime(2026, 12, 16));
    expect((list.inside.single.host, list.visits.single.host), ('Kevin De Vos', 'Kevin De Vos'));
    expect(requests[1].url.queryParameters, {'from': '2026-12-10', 'to': '2026-12-16'});
    expect((await api.checkOut(visit)).id, 7);

    expect(requests.map((r) => '${r.method} ${r.url.path}'), ['GET /features', 'GET /visitors', 'POST /visitors/7/check-out']);
  });

  test('HR sees a photo while it is kept, and nothing after', () async {
    final api = VisitorsApi(transport([]));

    expect(await api.photo(visit), [0xFF, 0xD8, 0xFF]);
    final requests = <http.Request>[];
    expect((await VisitorsApi(transport(requests)).removePhoto(visit)).id, 7);
    expect(requests.single.method, 'DELETE');
    expect(requests.single.url.path, '/visitors/7/photo');
    expect(
      await api.photo(Visit(
        id: 8,
        name: 'Marc',
        phone: '0470 99 99 99',
        host: 'Hanne',
        arrival: DateTime.utc(2026, 12, 1),
        day: '2026-12-01',
        isToday: false,
        arrivalLocal: '09:00',
        terminalName: 'Almeco Reception',
      )),
      isNull,
    );
  });

  test('a server that does not know features offers no visitors', () async {
    expect((await VisitorsApi(transport([], features: 404)).features()).visitors, isFalse);
  });

  test('the tablet checks a visitor in, finds them and checks them out', () async {
    final requests = <http.Request>[];
    final api = TerminalDeviceApi(transport(requests));
    final at = DateTime.utc(2026, 12, 16, 8, 48);

    final arrived = await api.visitorIn(VisitCheckInRequest(name: 'Sarah Johnson', phone: '0470 12 34 56', host: 'Kevin De Vos', at: at));
    await api.visitorFind(VisitFindRequest(phone: '0470 12 34 56'));
    await api.visitorOut(VisitCheckOutRequest(visitId: 7, phone: '0470 12 34 56', at: at));

    expect(arrived.firstName, 'Sarah');
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /terminal/visits',
      'POST /terminal/visits/find',
      'POST /terminal/visits/check-out',
    ]);
    expect(jsonDecode(requests.last.body), {'visitId': 7, 'phone': '0470 12 34 56', 'at': '2026-12-16T08:48:00.000Z'});
  });
}
