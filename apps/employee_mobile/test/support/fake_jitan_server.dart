import 'dart:convert';

import 'package:employee_mobile/src/app/employee_services.dart';
import 'package:employee_mobile/src/device/device_settings.dart';
import 'package:employee_mobile/src/device/permissions_gateway.dart';
import 'package:employee_mobile/src/device/secure_store.dart';
import 'package:employee_mobile/src/device/session_manager.dart';
import 'package:employee_mobile/src/geofencing/automatic_registration.dart';
import 'package:employee_mobile/src/geofencing/away_reminder.dart';
import 'package:employee_mobile/src/geofencing/geofence_event_handler.dart';
import 'package:employee_mobile/src/geofencing/location_trust.dart';
import 'package:employee_mobile/src/geofencing/place_watcher.dart';
import 'package:employee_mobile/src/geofencing/location_watcher.dart';
import 'package:employee_mobile/src/geofencing/workplace_presence.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';

/// A temporary onboarding QR HR/Admin generated for the employee.
const testQr = 'onboarding-qr.AAAAAAAAAAAAAAAA.sig';

/// A temporary recovery QR HR/Admin generated after Reset account access.
const recoveryQr = 'recovery-qr.BBBBBBBBBBBBBBBB.sig';

/// The employee's permanent Terminal QR: it must never onboard or recover.
const terminalQr = 'terminal-qr-CCCCCCCCCCCCCCCC';


/// Tap target of the fake embedded camera ([TestHarness]).
const fakeCameraKey = ValueKey('fake-camera');

/// The Jitan API as the app sees it, in memory, over the real API client:
/// the same rules as the server (temporary QRs by purpose, single use,
/// expiry; re-onboarding guard; the same device finishing with the same
/// password; bearer token for `/me`).
class FakeJitanServer {
  /// Temporary QRs that expired or were replaced.
  final expiredQrs = <String>{};

  /// Temporary QRs that were used (with the password they set).
  final usedQrs = <String, String>{};

  /// Whether the employee behind [testQr] has set a password.
  String? password;
  bool active = true;

  /// The next request to these paths fails without a response.
  final dropNext = <String>{};

  /// The response to `/onboarding/complete` is lost after the server
  /// completed (the device sees a network failure).
  bool loseCompleteResponse = false;

  /// `/onboarding/complete` answers 409 as if another device won the race.
  bool anotherDeviceWins = false;

  /// `/onboarding/complete` refuses the password (server-side policy).
  bool rejectPassword = false;

  /// Languages served besides built-in English.
  List<Map<String, Object?>> languages = [
    {'id': 2, 'code': 'nl', 'name': 'Nederlands'},
    {'id': 3, 'code': 'fr', 'name': 'Français'},
    {'id': 4, 'code': 'de', 'name': 'Deutsch'},
  ];

  /// The signed-in user's language (`tblUserLanguage`); `PUT /me/language`
  /// changes it.
  String? userLanguage;

  final requests = <http.Request>[];
  final issuedTokens = <String>[];
  var _tokenCount = 0;

  /// The employee's birthday as `GET /me` gives it; `null` = none.
  Map<String, Object?>? birthday;

  Map<String, Object?> get _account => {
    'firstName': 'Disan',
    'lastName': 'Ssebowa',
    'code': 'SBW',
    'companies': ['Almeco'],
    'birthday': ?birthday,
  };

  late final client = MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (dropNext.remove(path)) throw http.ClientException('connection reset');
    return switch (path) {
      '/onboarding/start' => _start(request),
      '/onboarding/complete' => _complete(request),
      '/recovery/start' => _recoveryStart(request),
      '/recovery/complete' => _recoveryComplete(request),
      '/languages' => _json({'languages': languages}),
      '/translations' => _json({
        'language': request.url.queryParameters['language'],
        'translations': {'onboarding.password.title': 'Stel je wachtwoord in', 'language.name.fr': 'Frans', 'language.name.nl': 'Nederlands'},
      }),
      '/me' => _me(request),
      '/auth/sign-in' => _signIn(request),
      '/me/password' => _changePassword(request),
      '/me/language' => _json({
        'languageCode': request.method == 'PUT' ? userLanguage = (jsonDecode(request.body) as Map)['languageCode'] as String? : userLanguage,
      }),
      '/me/today' => _today(request),
      '/me/activity' => _json(activity.toJson()),
      '/me/activity/trip' => _trip(request),
      '/me/period' => _period(request),
      '/me/locations' => !_authorized(request)
          ? _error(401, 'unauthenticated')
          : _json(WatchedPlaceListResponse(places: [for (final l in locations) if (l.point != null) WatchedPlace.of(l)]).toJson()),
      '/me/terminal-qr' => !_authorized(request)
          ? _error(401, 'unauthenticated')
          : myTerminalQr == null
          ? _error(404, 'not_found')
          : _json({'qrCode': myTerminalQr}),
      '/me/time-registrations' => _register(request),
      _ => _error(404, 'not_found'),
    };
  });

  /// The common QR checks: the purpose's own QR, unexpired, unused.
  http.Response? _qrRefusal(Object? qr, {required String expected, required String other}) {
    if (qr == other) return _error(400, 'qr_wrong_purpose');
    if (qr != expected) return _error(400, 'invalid_qr_code');
    if (expiredQrs.contains(qr)) return _error(410, 'qr_expired');
    return null;
  }

  http.Response _start(http.Request request) {
    final qr = (jsonDecode(request.body) as Map)['qrCode'];
    final refusal = _qrRefusal(qr, expected: testQr, other: recoveryQr);
    if (refusal != null) return refusal;
    if (usedQrs.containsKey(qr)) return _error(409, 'qr_already_used');
    if (!active) return _error(403, 'account_inactive');
    if (password != null) return _error(409, 'onboarding_already_completed');
    return _json(_account);
  }

  http.Response _complete(http.Request request) {
    final body = jsonDecode(request.body) as Map;
    final refusal = _qrRefusal(body['qrCode'], expected: testQr, other: recoveryQr);
    if (refusal != null) return refusal;
    if (!active) return _error(403, 'account_inactive');
    if (rejectPassword) {
      return http.Response(
        jsonEncode({
          'error': {'code': 'validation_failed', 'message': 'x', 'field': 'password'},
        }),
        400,
      );
    }
    if (anotherDeviceWins) {
      password = 'someone else';
      return _error(409, 'onboarding_already_completed');
    }
    if (password != null && password != body['password']) return _error(409, 'onboarding_already_completed');
    password = body['password'] as String;
    usedQrs[testQr] = password!;
    if (loseCompleteResponse) {
      loseCompleteResponse = false;
      throw http.ClientException('response lost');
    }
    final token = 'token-${++_tokenCount}';
    issuedTokens.add(token);
    return _json({
      'account': _account,
      'session': {'accessToken': token, 'expiresAt': '2099-01-01T00:00:00.000Z'},
    });
  }

  http.Response _recoveryStart(http.Request request) {
    final qr = (jsonDecode(request.body) as Map)['qrCode'];
    final refusal = _qrRefusal(qr, expected: recoveryQr, other: testQr);
    if (refusal != null) return refusal;
    if (usedQrs.containsKey(qr)) return _error(409, 'qr_already_used');
    if (!active) return _error(403, 'account_inactive');
    if (password != null) return _error(409, 'account_not_reset');
    return _json(_account);
  }

  http.Response _recoveryComplete(http.Request request) {
    final body = jsonDecode(request.body) as Map;
    final refusal = _qrRefusal(body['qrCode'], expected: recoveryQr, other: testQr);
    if (refusal != null) return refusal;
    if (!active) return _error(403, 'account_inactive');
    if (anotherDeviceWins) {
      usedQrs[recoveryQr] = 'someone else';
      return _error(409, 'qr_already_used');
    }
    final usedWith = usedQrs[recoveryQr];
    if (usedWith != null && usedWith != body['password']) return _error(409, 'qr_already_used');
    if (usedWith == null && password != null) return _error(409, 'account_not_reset');
    password = body['password'] as String;
    usedQrs[recoveryQr] = password!;
    return _session();
  }

  bool _authorized(http.Request request) {
    final auth = request.headers['authorization'];
    return auth != null && issuedTokens.contains(auth.replaceFirst('Bearer ', ''));
  }

  http.Response _me(http.Request request) => _authorized(request) ? _json(_account) : _error(401, 'unauthenticated');

  http.Response _session() {
    final token = 'token-${++_tokenCount}';
    issuedTokens.add(token);
    return _json({
      'account': _account,
      'session': {'accessToken': token, 'expiresAt': '2099-01-01T00:00:00.000Z'},
    });
  }

  /// Same rules as the server: generic failure unless code and password
  /// match; an inactive account is reported only for the right password.
  http.Response _signIn(http.Request request) {
    final body = jsonDecode(request.body) as Map;
    if (body['code'] != 'SBW' || password == null || body['password'] != password) {
      return _error(401, 'invalid_credentials');
    }
    if (!active) return _error(403, 'account_inactive');
    return _session();
  }

  /// New password: every existing session ends, this device gets a new one.
  http.Response _changePassword(http.Request request) {
    if (!_authorized(request)) return _error(401, 'unauthenticated');
    final body = jsonDecode(request.body) as Map;
    final newPassword = body['newPassword'] as String;
    if (body['currentPassword'] != password) {
      return http.Response(
        jsonEncode({
          'error': {'code': 'validation_failed', 'message': 'x', 'field': 'currentPassword'},
        }),
        400,
      );
    }
    if (rejectPassword) {
      return http.Response(
        jsonEncode({
          'error': {'code': 'validation_failed', 'message': 'x', 'field': 'newPassword'},
        }),
        400,
      );
    }
    password = newPassword;
    issuedTokens.clear();
    return _session();
  }

  // Today (GET /me/today, POST /me/time-registrations), with the server's
  // rules: a corrected time waits for HR (D31); a finished day's registered
  // time is finish − start − break (D13). No rounding in this schedule.

  /// The employee's Terminal QR (My QR); `null` = the account has none.
  String? myTerminalQr = terminalQr;

  /// `GET /me/locations`.
  List<Location> locations = const [];

  /// The employee never registered: "When did you arrive?" (first day).
  bool firstDay = false;
  String? scheduledStart = '08:00';
  String? scheduledFinish = '16:30';
  int? breakMinutes = 30;
  String? breakStart = '12:00';
  String? breakFinish = '12:30';

  /// The registration bodies received, in order.
  final registrations = <Map<String, Object?>>[];

  /// `GET /me/activity`: switched off unless a test sets it.
  MyActivity activity = MyActivity.disabled;

  /// `POST /me/activity/trip` bodies received, in order.
  final trips = <Map<String, Object?>>[];

  /// The day isn't running: the trip is refused.
  bool refuseTrips = false;

  /// The server fails (503) on the next trips this many times.
  int failTrips = 0;

  http.Response _trip(http.Request request) {
    if (refuseTrips) return _error(409, 'workday_not_running');
    if (failTrips > 0) {
      failTrips--;
      return _error(503, 'database_unavailable');
    }
    trips.add(jsonDecode(request.body) as Map<String, Object?>);
    return _json(MyActivity.disabled.toJson());
  }

  /// The next registration is refused with this error code (e.g.
  /// `validation_failed`).
  String? refuseNextRegistration;

  http.Response _register(http.Request request) {
    if (!_authorized(request)) return _error(401, 'unauthenticated');
    if (refuseNextRegistration case final code?) {
      refuseNextRegistration = null;
      return _error(400, code);
    }
    final body = (jsonDecode(request.body) as Map).cast<String, Object?>();
    registrations.add(body);
    firstDay = false;
    final corrected = body['entry'] == 'corrected';
    return http.Response(
      jsonEncode({
        'boundary': body['boundary'],
        'actualId': registrations.length * 2,
        'actualAt': body['at'],
        'roundedId': corrected ? null : registrations.length * 2 + 1,
        'roundedAt': corrected ? null : body['at'],
      }),
      201,
    );
  }

  /// Days other than today (22 October 2026), by `yyyy-MM-dd`: the day's
  /// JSON and its registered minutes.
  final pastDays = <String, (Map<String, Object?>, int?)>{};

  /// What a correction waiting for HR would count as after rounding, as the
  /// server previews it; `null` sends no preview.
  DateTime? pendingRounded;

  /// What other days went on (Period's timeline), by `yyyy-MM-dd`.
  final pastActivities = <String, List<ActivityEntry>>{};

  /// How other days' time splits, by `yyyy-MM-dd`.
  final pastSplits = <String, ActivityBreakdown>{};

  /// Planned Monday to Friday from the schedule; today from [_today];
  /// other days from [pastDays].
  http.Response _period(http.Request request) {
    if (!_authorized(request)) return _error(401, 'unauthenticated');
    final from = DateTime.parse(request.url.queryParameters['from']!);
    final to = DateTime.parse(request.url.queryParameters['to']!);
    int? planned;
    if (scheduledStart != null && scheduledFinish != null) {
      int m(String t) => int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3));
      planned = m(scheduledFinish!) - m(scheduledStart!) - (breakMinutes ?? 0);
    }
    final today = jsonDecode(_today(request).body) as Map<String, Object?>;
    String text(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return _json({
      'from': text(from),
      'to': text(to),
      'days': [
        for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1))
          {
            'date': text(d),
            'scheduledStart': d.weekday <= 5 ? scheduledStart : null,
            'scheduledFinish': d.weekday <= 5 ? scheduledFinish : null,
            'plannedMinutes': d.weekday <= 5 ? planned : null,
            if (d.weekday <= 5 && today['breakStart'] != null) 'breakStart': today['breakStart'],
            if (d.weekday <= 5 && breakMinutes != null) 'breakMinutes': breakMinutes,
            if (pastActivities[text(d)] case final lines?) 'activities': [for (final a in lines) a.toJson()],
            if (pastSplits[text(d)] case final split?) 'breakdown': split.toJson(),
            if (text(d) == '2026-10-22') ...{'day': today['day'], 'registeredMinutes': today['registeredMinutes']}
            else if (pastDays[text(d)] case (final day, final minutes)) ...{'day': day, 'registeredMinutes': minutes},
          },
      ],
    });
  }

  http.Response _today(http.Request request) {
    if (!_authorized(request)) return _error(401, 'unauthenticated');
    String local(DateTime at) =>
        '${at.toLocal().hour.toString().padLeft(2, '0')}:${at.toLocal().minute.toString().padLeft(2, '0')}';
    final times = <String, Map<String, Object?>>{};
    final pending = <Map<String, Object?>>[];
    for (final (i, r) in registrations.indexed) {
      final at = DateTime.parse(r['at']! as String);
      if (r['entry'] == 'corrected') {
        pending.add({
          'id': i + 1,
          'boundary': r['boundary'],
          'requested': at.toIso8601String(),
          'requestedLocal': local(at),
          'reason': r['reason'],
          if (pendingRounded case final rounded?) ...{'rounded': rounded.toUtc().toIso8601String(), 'roundedLocal': local(rounded)},
        });
      } else {
        times[r['boundary']! as String] = {
          'actualId': i + 1,
          'actual': at.toIso8601String(),
          'rounded': at.toIso8601String(),
          'method': 'manual',
          'enteredByHand': false,
          'actualLocal': local(at),
          'roundedLocal': local(at),
        };
      }
    }
    final start = times['start'];
    final finish = times['finish'];
    final status = pending.isNotEmpty
        ? 'pending_review'
        : start != null && finish != null
        ? 'complete'
        : start != null
        ? 'working'
        : 'missing_start';
    int? minutes;
    if (start != null && finish != null && pending.isEmpty) {
      final whole = DateTime.parse(finish['rounded']! as String).difference(DateTime.parse(start['rounded']! as String)).inMinutes;
      // The break only off a day of more than 4 hours (D13a).
      minutes = whole - (BreakRule.applies(whole) ? breakMinutes ?? 0 : 0);
    }
    return _json({
      'date': '2026-10-22',
      'firstDay': firstDay,
      'scheduledStart': scheduledStart,
      'scheduledFinish': scheduledFinish,
      'breakMinutes': breakMinutes,
      'breakStart': breakStart,
      'breakFinish': breakFinish,
      'day': registrations.isEmpty
          ? null
          : {
              'employeeId': 1,
              'employeeCode': '',
              'date': '2026-10-22',
              'status': status,
              'start': start,
              'finish': finish,
              'pending': pending,
              'events': [
                for (final r in registrations)
                  {
                    'atLocal': local(DateTime.parse(r['at']! as String)),
                    'boundary': r['boundary'],
                    'kind': r['entry'] == 'corrected' ? 'correction_requested' : 'registered',
                    'active': true,
                    'method': 'manual',
                    'reason': r['reason'],
                  },
              ],
            },
      'registeredMinutes': minutes,
    });
  }

  static http.Response _json(Object body) =>
      http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});

  static http.Response _error(int status, String code) => http.Response(
    jsonEncode({
      'error': {'code': code, 'message': code},
    }),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  /// Requests to [path], in order.
  List<http.Request> requestsTo(String path) => [for (final r in requests) if (r.url.path == path) r];
}

class MemorySecureStore implements SecureStore {
  final values = <String, String>{};

  /// Writes fail (e.g. Keystore unavailable).
  bool failWrites = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    if (failWrites) throw StateError('secure storage unavailable');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<List<String>> keysStartingWith(String prefix) async => [
    for (final key in values.keys)
      if (key.startsWith(prefix)) key,
  ];
}

/// A phone whose location is never faked.
class NeverFakedLocation implements LocationTrust {
  const NeverFakedLocation();

  @override
  Future<bool> lastLocationFaked() async => false;
}

/// A phone whose location is faked while [faked] says so.
class FakedLocation implements LocationTrust {
  bool faked = true;

  @override
  Future<bool> lastLocationFaked() async => faked;
}

class FakeAwayReminder implements AwayReminder {
  DateTime? scheduled;

  @override
  Future<void> schedule(DateTime at) async => scheduled = at;

  @override
  Future<void> cancel() async => scheduled = null;
}

/// No device here: detection does nothing in the app's tests.
class NoLocationWatcher implements LocationWatcher {
  const NoLocationWatcher();

  @override
  Future<bool> watch(List<WatchedPlace> places) async => true;

  @override
  int get maxPlaces => 100;

  @override
  Future<void> stop() async {}
}

class FakePermissions implements PermissionsGateway {
  bool grantLocation = true;
  bool grantNotifications = true;
  bool backgroundLocationGranted = true;

  /// The employee said no for good: no prompt any more, only settings.
  bool locationBlocked = false;
  final asked = <String>[];

  @override
  Future<bool> requestLocation() async {
    asked.add('location');
    return grantLocation;
  }

  @override
  Future<bool> requestBackgroundLocation() async {
    asked.add('background location');
    return backgroundLocationGranted;
  }

  @override
  Future<bool> requestNotifications() async {
    asked.add('notifications');
    return grantNotifications;
  }

  @override
  Future<LocationAccess> locationAccess() async => (whileInUse: grantLocation, always: backgroundLocationGranted);

  @override
  Future<bool> canAskLocation() async => !locationBlocked;

  @override
  Future<void> openSettings() async => asked.add('settings');
}

/// The app's services against [FakeJitanServer], plus device fakes.
class TestHarness {
  TestHarness({DateTime Function()? clock}) {
    session = SessionManager(store, clock: clock);
    final transport = ApiTransport(
      baseUri: Uri.parse('http://api.test/'),
      httpClient: server.client,
      accessToken: () => session.accessToken,
    );
    final languagesApi = LanguagesApi(transport);
    services = EmployeeServices(
      onboardingApi: OnboardingApi(transport),
      recoveryApi: RecoveryApi(transport),
      authApi: AuthApi(transport),
      languagesApi: languagesApi,
      meApi: MeApi(transport),
      timeRegistrationsApi: TimeRegistrationsApi(transport),
      activityApi: ActivityApi(transport),
      locationsApi: LocationsApi(transport),
      presence: WorkplacePresence(store),
      reminder: reminder,
      automaticRegistration: AutomaticRegistration(
        settings: DeviceSettings(store),
        permissions: permissions,
        places: PlaceWatcher(locations: LocationsApi(transport), watcher: const NoLocationWatcher(), presence: WorkplacePresence(store)),
        watcher: const NoLocationWatcher(),
        presence: WorkplacePresence(store),
        reminder: reminder,
        events: GeofenceEventHandler(api: TimeRegistrationsApi(transport), activities: ActivityApi(transport), presence: WorkplacePresence(store), reminder: reminder, trust: const NeverFakedLocation()),
      ),
      // 09:00 on Thursday 22 October 2026 unless a test says otherwise.
      clock: clock ?? () => DateTime(2026, 10, 22, 9),
      translationService: TranslationService(languagesApi),
      session: session,
      settings: DeviceSettings(store),
      permissions: permissions,
      // The embedded camera of "Recover with QR": a button that "reads"
      // [scannedValue].
      qrScannerView: (onDetected) => Center(
        child: TextButton(
          key: fakeCameraKey,
          onPressed: () {
            final value = scannedValue;
            if (value != null) onDetected(value);
          },
          child: const Text('fake camera'),
        ),
      ),
    );
  }

  final server = FakeJitanServer();
  final store = MemorySecureStore();
  final permissions = FakePermissions();
  final reminder = FakeAwayReminder();
  late final SessionManager session;
  late final EmployeeServices services;

  /// What the fake camera reads; `null` = the employee closed the scanner.
  String? scannedValue = testQr;
}
