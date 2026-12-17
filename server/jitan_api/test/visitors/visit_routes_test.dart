import 'package:jitan_api/src/auth/permission.dart';
import 'package:test/test.dart';

import '../support/test_app.dart';

/// HR's visitor paths on a server without the proposed `tblVisit` (GAP-10):
/// the permission is still checked first, then they answer 404. Their
/// behaviour with the table is in `integration/visitor_integration_test.dart`.
void main() {
  test('GET /features says there are no visitors', () async {
    final app = TestApp();

    expect(await jsonBody(await app.get('/features')), containsPair('visitors', false));
  });

  test('a visitor\'s photo needs the right to see visitors, and is not there without them', () async {
    final app = TestApp(devUserId: 7, activeUserIds: {7});

    final response = await app.get('/visitors/12/photo');

    expect(response.statusCode, 404);
    expect(app.permissions.checked, [(7, Permission.viewVisitors, null)]);
  });

  test('removing a photo needs the right to manage visitors', () async {
    final app = TestApp(devUserId: 7, activeUserIds: {7});

    final response = await app.delete('/visitors/12/photo');

    expect(response.statusCode, 404);
    expect(app.permissions.checked, [(7, Permission.manageVisitors, null)]);
  });
}
