import 'dart:convert';

import 'package:employee_mobile/src/app/employee_app.dart';
import 'package:employee_mobile/src/widgets/phone_step_page.dart';
import 'package:employee_mobile/src/widgets/phone_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../support/fake_jitan_server.dart';

const _password = 'correct horse battery';

void main() {
  late TestHarness h;

  /// An activated employee (SBW) whose device has no session, e.g. after a
  /// reinstall or sign-out.
  setUp(() {
    h = TestHarness();
    h.server.password = _password;
    h.store.values['device.signedInBefore'] = 'true';
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> startApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) => tap(tester, find.text(text));

  /// Sign-in form: code field, password field, "Sign in" button.
  Future<void> signIn(WidgetTester tester, {String code = 'SBW', String password = _password}) async {
    await tester.enterText(find.byType(TextField).at(0), code);
    await tester.enterText(find.byType(TextField).at(1), password);
    await tester.pump();
    await tap(tester, find.widgetWithText(FilledButton, 'Sign in'));
  }

  group('Auth / 01 Sign in', () {
    testWidgets('code + password opens Home directly with an authenticated device session', (tester) async {
      await startApp(tester);
      expect(find.text('Use your employee code and password.'), findsOneWidget);
      // The code and the password stand on a thin line, not in a white box
      // (Figma 1879:4).
      final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields, hasLength(2));
      for (final field in fields) {
        expect(field.decoration!.filled, isFalse);
        expect(field.decoration!.enabledBorder, isA<UnderlineInputBorder>());
      }

      await signIn(tester);

      expect(find.text('Good morning,\nDisan.'), findsOneWidget);
      final token = h.store.values['session.token'];
      expect(h.server.issuedTokens, contains(token));
      final body = jsonDecode(h.server.requestsTo('/auth/sign-in').single.body) as Map;
      expect(body['deviceId'], h.store.values['device.id'], reason: 'session for this device');
    });

    testWidgets('wrong password and unknown code: the same "Couldn’t sign in", then try again', (tester) async {
      await startApp(tester);

      await signIn(tester, password: 'wrong password');
      expect(find.text('Couldn’t sign in'), findsOneWidget);
      // The message stands centred in the room under an 88 sign, vermilion
      // for a dead end (Figma 1894:4).
      final sign = find.byType(PhoneStatusIcon);
      expect(tester.getSize(sign), const Size(88, 88));
      final title = tester.getCenter(find.text('Couldn’t sign in'));
      expect(title.dx, closeTo(tester.getCenter(find.byType(Scaffold)).dx, 1));
      expect(tester.getTopLeft(find.text('Couldn’t sign in')).dy - tester.getBottomLeft(sign).dy, 24);
      expect(tester.widget<Icon>(find.descendant(of: sign, matching: find.byType(Icon))).color, JitanColors.error);
      expect(find.text('Jitan doesn’t say which one, to keep your account safe.'), findsOneWidget);

      await tapText(tester, 'Try again');
      await signIn(tester, code: 'NOBODY');
      expect(find.text('Couldn’t sign in'), findsOneWidget);

      await tapText(tester, 'Try again');
      await signIn(tester);
      expect(find.text('Good morning,\nDisan.'), findsOneWidget);
    });

    testWidgets('inactive or MFD account: "Account unavailable"', (tester) async {
      h.server.active = false;
      await startApp(tester);

      await signIn(tester);

      expect(find.text('Account unavailable'), findsOneWidget);
      expect(h.store.values.containsKey('session.token'), isFalse);
    });

    testWidgets('network failure: "Can’t reach Jitan", retry signs in; the password is untouched', (tester) async {
      await startApp(tester);
      h.server.dropNext.add('/auth/sign-in');

      await signIn(tester);
      expect(find.text('Can’t reach Jitan'), findsOneWidget);
      // "Try again" is ink on warm grey, a brand colour (Figma 1894:90).
      final retry = find.descendant(of: find.byType(PhoneStatusIcon), matching: find.byType(Icon));
      expect(tester.widget<Icon>(retry).color, JitanColors.ink);
      expect(find.text('Your password hasn’t changed.'), findsOneWidget);
      expect(h.server.password, _password);

      await tapText(tester, 'Try again');
      expect(find.text('Good morning,\nDisan.'), findsOneWidget);
    });

    testWidgets('a first-time employee goes back to onboarding from sign-in', (tester) async {
      await startApp(tester);

      await tapText(tester, 'First time? Set up with my QR');

      expect(find.text('Get started'), findsOneWidget);
      await tapText(tester, 'Already set up? Sign in');
      expect(find.text('Use your employee code and password.'), findsOneWidget);
    });
  });

  testWidgets('sign-in and recovery fit a small phone (320 × 568) without overflowing', (tester) async {
    h.server.password = null;
    h.scannedValue = recoveryQr;
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(EmployeeApp(services: h.services));
    await settle(tester);

    await signIn(tester, password: 'wrong password');
    expect(find.text('Couldn’t sign in'), findsOneWidget);
    await tapText(tester, 'Forgot password?');
    expect(find.text('Forgot your password?'), findsOneWidget);
    await tap(tester, find.byKey(fakeCameraKey));
    expect(find.text('Set a new password'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('Forgot password (only HR can reset access)', () {
    testWidgets('opens the recovery scanner at once; nothing is sent or reset', (tester) async {
      await startApp(tester);
      await tapText(tester, 'Forgot password?');

      expect(find.text('Forgot your password?'), findsOneWidget);
      expect(
        find.text('Only HR can reset it. Ask HR to reset your access and show you a recovery QR, then scan it here.'),
        findsOneWidget,
      );
      expect(h.server.requests, isEmpty);
      expect(h.server.password, _password);

      await tester.tap(find.byTooltip('Back'));
      await settle(tester);
      expect(find.text('Use your employee code and password.'), findsOneWidget);
    });

    testWidgets('reachable from "Couldn’t sign in"', (tester) async {
      await startApp(tester);
      await signIn(tester, password: 'wrong password');

      await tapText(tester, 'Forgot password?');
      expect(find.text('Forgot your password?'), findsOneWidget);
    });
  });

  group('Profile', () {
    /// Current / new / confirm, then "Change password".
    Future<void> fillChange(WidgetTester tester, {required String current, required String password, String? confirmation}) async {
      await tester.enterText(find.byType(TextField).at(0), current);
      await tester.enterText(find.byType(TextField).at(1), password);
      await tester.enterText(find.byType(TextField).at(2), confirmation ?? password);
      // The button turns on with the frame after typing.
      await tester.pump();
      await tap(tester, find.widgetWithText(FilledButton, 'Change password'));
    }

    Future<void> openPasswordScreen(WidgetTester tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));
      expect(find.textContaining('SBW'), findsOneWidget);
      await tapText(tester, 'Password');
    }

    testWidgets('a signed-in employee changes the password; this device stays signed in, others are signed out', (
      tester,
    ) async {
      await openPasswordScreen(tester);
      expect(find.text('Current password'), findsOneWidget);
      // Each password stands on a thin line, not in a white box (Figma 1877:4).
      for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
        expect(field.decoration!.filled, isFalse);
        expect(field.decoration!.enabledBorder, isA<UnderlineInputBorder>());
      }
      final oldToken = h.store.values['session.token'];

      await fillChange(tester, current: _password, password: 'a brand new password');

      expect(find.text('Your password was changed.'), findsOneWidget, reason: 'back on Profile, it says so');
      expect(h.server.password, 'a brand new password');
      final newToken = h.store.values['session.token'];
      expect(newToken, isNot(oldToken), reason: 'this device keeps a (new) session');
      expect(h.server.issuedTokens, [newToken], reason: 'other sessions revoked');
      expect(jsonDecode(h.server.requestsTo('/me/password').single.body), {
        'currentPassword': _password,
        'newPassword': 'a brand new password',
      });
    });

    testWidgets('a wrong current password is an inline error; nothing changes', (tester) async {
      await openPasswordScreen(tester);

      await fillChange(tester, current: 'not my password', password: 'a brand new password');

      expect(find.text('That isn’t your current password.'), findsOneWidget);
      expect(h.server.password, _password);
      expect(h.server.issuedTokens, contains(h.store.values['session.token']), reason: 'still signed in');
    });

    testWidgets('mismatch and too short are inline; network failure leaves the password unchanged', (tester) async {
      await openPasswordScreen(tester);

      await fillChange(tester, current: _password, password: 'short');
      expect(find.text('Use at least 8 characters.'), findsOneWidget);

      await fillChange(tester, current: _password, password: 'a brand new password', confirmation: 'a brand new passwort');
      expect(find.text('Passwords don’t match.'), findsOneWidget);
      expect(h.server.requestsTo('/me/password'), isEmpty);

      h.server.dropNext.add('/me/password');
      await fillChange(tester, current: _password, password: 'a brand new password');
      expect(find.text('Couldn’t change your password. Check your connection and try again.'), findsOneWidget);
      expect(h.server.password, _password);
    });

    testWidgets('Profile is a tab: each row shows its value (Figma 1875:4)', (tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));

      expect(find.text('Disan Ssebowa'), findsOneWidget);
      expect(find.text('SBW · Almeco'), findsOneWidget);
      expect(find.text('In the app'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      // The initials on a white disc above the name; the rows stand on the
      // page from margin to margin, not in a white card (Figma 1875:4).
      expect(find.text('DS'), findsOneWidget);
      expect(tester.getBottomLeft(find.text('DS')).dy, lessThan(tester.getTopLeft(find.text('Disan Ssebowa')).dy));
      final list = tester.widget<PhoneListCard>(find.byType(PhoneListCard));
      expect(list.plain, isTrue);
      expect(tester.getTopLeft(find.text('Registration method')).dx, 24);
      expect(tester.getTopLeft(find.text('Sign out')).dx, 24);

      await tap(tester, find.text('Home'));
      expect(find.text('Disan Ssebowa'), findsNothing);
    });

    testWidgets('Registration method and Location access: a line icon per row, as setup (Figma 1896:2)', (tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));

      await tapText(tester, 'Registration method');
      expect(find.byType(PhoneRowIcon), findsNWidgets(3));
      for (final icon in [Icons.location_on_outlined, Icons.qr_code, Icons.smartphone_outlined]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(tester.widget<PhoneListCard>(find.byType(PhoneListCard)).lineStart, PhoneRowIcon.wordsStart);
      await tester.pageBack();
      await settle(tester);

      await tapText(tester, 'Location access');
      // The two settings stay plain value rows; each promise has its icon.
      expect(find.byType(PhoneRowIcon), findsNWidgets(3));
      for (final icon in [Icons.location_on_outlined, Icons.visibility_off_outlined, Icons.schedule]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(find.ancestor(of: find.text('Location'), matching: find.byType(PhoneListRow)), findsOneWidget);
      expect(
        find.descendant(of: find.ancestor(of: find.text('Location'), matching: find.byType(PhoneListRow)), matching: find.byType(PhoneRowIcon)),
        findsNothing,
      );
    });

    testWidgets('Language: a tap saves it, and the check moves once the server confirmed (EMP-06)', (tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));
      await tapText(tester, 'Language');
      expect(find.text('The language Jitan uses for you.'), findsOneWidget);

      h.server.dropNext.add('/me/language');
      await tapText(tester, 'Français');
      expect(find.text('Couldn’t change the language. Check your connection and try again.'), findsOneWidget);
      expect(h.server.userLanguage, isNull);

      await tapText(tester, 'Nederlands');
      expect(h.server.userLanguage, 'nl');
      expect(jsonDecode(h.server.requestsTo('/me/language').last.body), {'languageCode': 'nl'});
      expect(find.text('Couldn’t change the language. Check your connection and try again.'), findsNothing);

      await tester.pageBack();
      await settle(tester);
      expect(find.text('Nederlands'), findsOneWidget, reason: 'the row shows the new language');
    });

    testWidgets('sign out: Cancel keeps the employee signed in', (tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));

      await tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      await tap(tester, find.text('Cancel'));

      expect(find.text('Sign out of Jitan?'), findsNothing);
      expect(find.text('Registration method'), findsOneWidget);
      expect(h.store.values.containsKey('session.token'), isTrue);
    });

    testWidgets('Profile and its pages fit a small phone (320 × 568) without overflowing', (tester) async {
      await startApp(tester);
      await signIn(tester);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      await settle(tester);
      await tap(tester, find.text('Profile'));
      for (final row in ['Registration method', 'Location access', 'Language', 'Password']) {
        await tapText(tester, row);
        expect(tester.takeException(), isNull, reason: row);
        await tester.pageBack();
        await settle(tester);
      }
      await tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      expect(find.text('Sign out of Jitan?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sign out asks first, then opens sign-in; the session is gone', (tester) async {
      await startApp(tester);
      await signIn(tester);
      await tap(tester, find.text('Profile'));

      await tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      expect(find.text('Sign out of Jitan?'), findsOneWidget);
      // The question starts at the margin and the button is the dark one,
      // not a red one (Figma 1878:4).
      expect(tester.getTopLeft(find.text('Sign out of Jitan?')).dx, 24);
      final button = tester.widget<JitanMobileButton>(find.widgetWithText(JitanMobileButton, 'Sign out'));
      expect(button.style, JitanMobileButtonStyle.dark);
      await tap(tester, find.widgetWithText(FilledButton, 'Sign out'));

      expect(find.text('Use your employee code and password.'), findsOneWidget);
      expect(h.store.values.containsKey('session.token'), isFalse);
    });
  });

  group('Auth / 06–07 Recover with a temporary recovery QR', () {
    Future<void> openRecovery(WidgetTester tester) async {
      await startApp(tester);
      await tapText(tester, 'Forgot password?');
      expect(find.text('Forgot your password?'), findsOneWidget);
      expect(find.text('The QR works once, for 10 minutes.'), findsOneWidget);
    }

    Future<void> setNewPassword(WidgetTester tester, String password) async {
      expect(find.text('Set a new password'), findsOneWidget);
      // Each password stands on a thin line, not in a white box (Figma 1880:2).
      for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
        expect(field.decoration!.filled, isFalse);
        expect(field.decoration!.enabledBorder, isA<UnderlineInputBorder>());
      }
      await tester.enterText(find.byType(TextField).at(0), password);
      await tester.enterText(find.byType(TextField).at(1), password);
      await tap(tester, find.widgetWithText(FilledButton, 'Save and sign in'));
    }

    testWidgets('before HR/Admin resets access (06B): refused, nothing changes, not resent', (tester) async {
      h.scannedValue = recoveryQr;
      await openRecovery(tester);

      await tap(tester, find.byKey(fakeCameraKey));
      await tap(tester, find.byKey(fakeCameraKey));

      expect(find.text('Forgot your password?'), findsOneWidget, reason: 'still scanning');
      expect(find.text('This account hasn’t been reset yet. Ask HR to reset your access first.'), findsOneWidget);
      expect(h.server.requestsTo('/recovery/start'), hasLength(1), reason: 'the refused QR is not resent');
      expect(h.server.password, _password);
      expect(h.store.values.containsKey('session.token'), isFalse);
    });

    testWidgets('the permanent Terminal QR cannot recover an account', (tester) async {
      h.server.password = null;
      h.scannedValue = terminalQr;
      await openRecovery(tester);

      await tap(tester, find.byKey(fakeCameraKey));

      expect(find.text('This account hasn’t been reset yet. Ask HR to reset your access first.'), findsOneWidget);
      expect(find.text('Set a new password'), findsNothing);
    });

    testWidgets('after the reset: scan the recovery QR, set a new password, land on Home', (tester) async {
      // Signed in, then HR/Admin resets access: the password is cleared and
      // every session ends (the server refuses the old token).
      await startApp(tester);
      await signIn(tester);
      final oldToken = h.store.values['session.token'];
      h.server
        ..password = null
        ..issuedTokens.clear();
      await tester.pumpWidget(const SizedBox());
      await startApp(tester);
      expect(find.text('Use your employee code and password.'), findsOneWidget, reason: 'the old session is revoked');

      h.scannedValue = recoveryQr;
      await tap(tester, find.text('Forgot password?'));
      await tap(tester, find.byKey(fakeCameraKey));
      expect(find.text('Your recovery QR is verified. Choose a new password to sign in.'), findsOneWidget);
      expect(find.text('Your Terminal QR stays the same.'), findsOneWidget);
      await setNewPassword(tester, 'my new password');

      expect(find.text('Good morning,\nDisan.'), findsOneWidget, reason: 'straight to Home');
      expect(h.server.password, 'my new password');
      final newToken = h.store.values['session.token'];
      expect(newToken, isNot(oldToken));
      expect(h.server.issuedTokens, [newToken], reason: 'a fresh session');
      final body = jsonDecode(h.server.requestsTo('/recovery/complete').single.body) as Map;
      expect(body['qrCode'], recoveryQr);
      expect(h.server.requestsTo('/onboarding/complete'), isEmpty);
    });

    testWidgets('the used recovery QR cannot be used again: Auth / 06C "QR expired or used"', (tester) async {
      h.server.password = null;
      h.scannedValue = recoveryQr;
      await openRecovery(tester);
      await tap(tester, find.byKey(fakeCameraKey));
      await setNewPassword(tester, 'my new password');
      expect(find.text('Good morning,\nDisan.'), findsOneWidget);

      // Sign out, then try the same QR again.
      await tap(tester, find.text('Profile'));
      await tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      await tap(tester, find.widgetWithText(FilledButton, 'Sign out'));
      await tap(tester, find.text('Forgot password?'));
      await tap(tester, find.byKey(fakeCameraKey));

      expect(find.text('QR expired or used'), findsOneWidget);
      expect(find.text('This recovery QR no longer works. Ask HR for a new one and scan it here.'), findsOneWidget);
      expect(find.text('Your Terminal QR still works.'), findsOneWidget);
      expect(find.text('Place the QR inside the frame'), findsOneWidget);
      expect(find.text('Set a new password'), findsNothing);
      expect(h.server.password, 'my new password');
    });

    testWidgets('an expired recovery QR: 06C', (tester) async {
      h.server
        ..password = null
        ..expiredQrs.add(recoveryQr);
      h.scannedValue = recoveryQr;
      await openRecovery(tester);

      await tap(tester, find.byKey(fakeCameraKey));

      expect(find.text('QR expired or used'), findsOneWidget);
    });

    testWidgets('new password rules are inline on "Set a new password"', (tester) async {
      h.server.password = null;
      h.scannedValue = recoveryQr;
      await openRecovery(tester);
      await tap(tester, find.byKey(fakeCameraKey));

      await tester.enterText(find.byType(TextField).at(0), 'my new password');
      await tester.enterText(find.byType(TextField).at(1), 'my new passwort');
      await tap(tester, find.widgetWithText(FilledButton, 'Save and sign in'));

      expect(find.text('Passwords don’t match.'), findsOneWidget);
      expect(h.server.requestsTo('/recovery/complete'), isEmpty);
    });

    testWidgets('network failure while setting the new password: "Can’t reach Jitan", retry finishes once', (
      tester,
    ) async {
      h.server.password = null;
      h.scannedValue = recoveryQr;
      await openRecovery(tester);
      await tap(tester, find.byKey(fakeCameraKey));
      h.server.dropNext.add('/recovery/complete');

      await setNewPassword(tester, 'my new password');
      expect(find.text('Can’t reach Jitan'), findsOneWidget);

      await tapText(tester, 'Try again');
      expect(find.text('Good morning,\nDisan.'), findsOneWidget);
      expect(h.server.password, 'my new password');
    });
  });
}
