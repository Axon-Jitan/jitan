import 'dart:convert';
import 'package:admin_web/src/app/admin_app.dart';
import 'package:admin_web/src/auth/admin_session.dart';
import 'package:admin_web/src/auth/browser_setup_controller.dart';
import 'package:admin_web/src/auth/browser_setup_screen.dart';
import 'package:admin_web/src/auth/browser_setup_link.dart';
import 'package:admin_web/src/l10n/admin_text_keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';
import '../support/test_services.dart';
import '../support/fake_auth.dart';

void main() {
  late List<http.Request> requests;
  late ApiTransport transport;
  var refuse = false;
  setUp(() {
    requests = [];
    refuse = false;
    transport = ApiTransport(
      baseUri: Uri.parse('http://test/'),
      httpClient: MockClient((r) async {
        requests.add(r);
        if (refuse) {
          return http.Response(
            jsonEncode({
              'error': {'code': 'qr_expired', 'message': 'expired'},
            }),
            400,
          );
        }
        final account = {'firstName': 'External', 'lastName': 'Administrator', 'code': 'EXT', 'companies': []};
        return http.Response(
          jsonEncode(
            r.url.path.endsWith('/start')
                ? account
                : {
                    'account': account,
                    'session': {'accessToken': 'not-adopted', 'expiresAt': '2027-01-01T00:00:00Z'},
                  },
          ),
          200,
        );
      }),
    );
  });
  BrowserSetupController controller({bool recovery = false}) => BrowserSetupController(
    token: 'temporary-credential',
    recovery: recovery,
    onboarding: OnboardingApi(transport),
    recoveryApi: RecoveryApi(transport),
    deviceId: 'browser-id',
  );

  test('setup credential is only in URL fragment, including subpath deployments', () {
    final link = browserSetupLink(Uri.parse('https://host/hr/?old=value#/employees'), 'a+b/c', recovery: true);
    expect(link.path, '/hr/');
    expect(link.query, isEmpty);
    final route = Uri.parse(link.fragment);
    expect(route.path, '/account-setup');
    expect(route.queryParameters, {'token': 'a+b/c', 'recovery': '1'});
  });
  for (final recovery in [false, true]) {
    test('browser ${recovery ? 'recovery' : 'setup'} uses existing purpose-specific endpoints only', () async {
      final c = controller(recovery: recovery);
      addTearDown(c.dispose);
      await c.load();
      await c.save('a long password', 'different');
      expect(c.error, AdminTextKeys.setupMismatch);
      expect(requests, hasLength(1));
      await c.save('a long password', 'a long password');
      expect(c.done, isTrue);
      expect(requests.map((r) => r.url.path), [
        '/${recovery ? 'recovery' : 'onboarding'}/start',
        '/${recovery ? 'recovery' : 'onboarding'}/complete',
      ]);
      expect(jsonDecode(requests.last.body), containsPair('password', 'a long password'));
      await c.save('a long password', 'a long password');
      expect(requests, hasLength(2));
    });
  }
  test('expired or invalid links cannot complete', () async {
    refuse = true;
    final c = controller();
    addTearDown(c.dispose);
    await c.load();
    await c.save('a long password', 'a long password');
    expect(c.account, isNull);
    expect(c.done, isFalse);
    expect(c.error, AdminTextKeys.setupFailed);
    expect(requests, hasLength(1));
  });
  testWidgets('setup link opens without sign-in and grants no session or rights', (tester) async {
    final store = MemorySessionStore();
    final session = AdminSession(auth: FakeAuthApi(), me: FakeMeApi(), companies: AllCompaniesApi(), store: store);
    addTearDown(session.dispose);
    final services = TestServices(session: session, onboardingApi: OnboardingApi(transport));
    await tester.pumpWidget(
      TranslationScope(
        translations: Translations.english(),
        child: AdminApp(services: services.services, initialLocation: '/account-setup?token=temporary-credential'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Set up browser access'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(session.status, AdminSessionStatus.signedOut);
    expect(store.read('jitan.session.token'), isNull);
  });
  for (final width in [390.0, 1440.0, 2400.0]) {
    testWidgets('password setup at $width without a mobile step', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        TranslationScope(
          translations: Translations.english(),
          child: MaterialApp(
            theme: JitanTheme.web(),
            home: BrowserSetupScreen(
              token: 'temporary-credential',
              recovery: false,
              onboarding: OnboardingApi(transport),
              recoveryApi: RecoveryApi(transport),
              deviceId: 'browser-id',
              onSignIn: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'a long password');
      await tester.enterText(find.byType(TextField).at(1), 'a long password');
      await tester.ensureVisible(find.byType(JitanPrimaryButton));
      await tester.tap(find.byType(JitanPrimaryButton));
      await tester.pumpAndSettle();
      expect(find.textContaining('Your password is set.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
