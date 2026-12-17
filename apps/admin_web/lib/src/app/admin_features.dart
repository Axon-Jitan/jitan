import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../auth/admin_session.dart';

/// What this installation offers beyond IT's database, asked once after
/// sign-in, so the menu lists only pages that work. Until the server answers,
/// and when it can't be asked, nothing extra is offered.
class AdminFeatures extends ChangeNotifier {
  AdminFeatures(this._api, this._session) {
    _session.addListener(_load);
    _load();
  }

  final VisitorsApi _api;
  final AdminSession _session;
  bool _asked = false;
  bool _disposed = false;

  /// Visitors need the proposed visitor table (GAP-10).
  bool get visitors => _features.visitors;

  /// Birthdays need the proposed birthday columns (GAP-17).
  bool get birthdays => _features.birthdays;
  ServerFeatures _features = const ServerFeatures();

  void _set(ServerFeatures features) {
    if (features.visitors == visitors && features.birthdays == birthdays) return;
    _features = features;
    notifyListeners();
  }

  Future<void> _load() async {
    if (_session.status != AdminSessionStatus.signedIn) {
      _asked = false;
      _set(const ServerFeatures());
      return;
    }
    if (_asked) return;
    _asked = true;
    try {
      final features = await _api.features();
      if (_disposed) return;
      _set(features);
    } on ApiClientException {
      // Asked again at the next sign-in.
      _asked = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _session.removeListener(_load);
    super.dispose();
  }
}
