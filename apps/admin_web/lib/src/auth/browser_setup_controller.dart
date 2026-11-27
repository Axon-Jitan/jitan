import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import '../l10n/admin_text_keys.dart';

/// Uses the same expiring, single-use credentials and password rules as mobile.
/// Does not adopt the returned session: opening a link must not replace HR's login.
class BrowserSetupController extends ChangeNotifier {
  BrowserSetupController({
    required this.token,
    required this.recovery,
    required this.onboarding,
    required this.recoveryApi,
    required this.deviceId,
  });
  final String token;
  final bool recovery;
  final OnboardingApi onboarding;
  final RecoveryApi recoveryApi;
  final String deviceId;
  EmployeeAccount? account;
  bool busy = false, done = false, _disposed = false;
  String? error;

  Future<void> load() async {
    if (busy) return;
    busy = true;
    error = null;
    _notify();
    try {
      account = recovery ? await recoveryApi.start(token) : await onboarding.start(token);
    } on ApiClientException catch (e) {
      error = _message(e);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> save(String password, String confirmation) async {
    if (busy || done || account == null) return;
    if (password.length < 8 || password.length > 256 || password.trim().isEmpty) {
      error = AdminTextKeys.setupPasswordRule;
      _notify();
      return;
    }
    if (password != confirmation) {
      error = AdminTextKeys.setupMismatch;
      _notify();
      return;
    }
    busy = true;
    error = null;
    _notify();
    try {
      if (recovery) {
        await recoveryApi.complete(RecoveryCompleteRequest(qrCode: token, password: password, deviceId: deviceId));
      } else {
        await onboarding.complete(OnboardingCompleteRequest(qrCode: token, password: password, deviceId: deviceId));
      }
      done = true;
    } on ApiClientException catch (e) {
      error = _message(e);
    } finally {
      busy = false;
      _notify();
    }
  }

  String _message(ApiClientException e) => e.kind == ApiFailureKind.network || (e.statusCode ?? 0) >= 500
      ? AdminTextKeys.setupNetwork
      : e.error?.field == 'password'
      ? AdminTextKeys.setupPasswordRule
      : AdminTextKeys.setupFailed;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
