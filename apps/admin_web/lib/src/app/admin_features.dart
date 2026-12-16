import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';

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
  bool get visitors => _visitors;
  bool _visitors = false;

  Future<void> _load() async {
    if (_session.status != AdminSessionStatus.signedIn) {
      _asked = false;
      if (_visitors) {
        _visitors = false;
        notifyListeners();
      }
      return;
    }
    if (_asked) return;
    _asked = true;
    try {
      final features = await _api.features();
      if (_disposed || features.visitors == _visitors) return;
      _visitors = features.visitors;
      notifyListeners();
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
