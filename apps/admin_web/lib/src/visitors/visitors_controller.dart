import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../period/chosen_period.dart';

/// What the Visitors page is showing.
sealed class VisitorsState {
  const VisitorsState();
}

class VisitorsLoading extends VisitorsState {
  const VisitorsLoading();
}

class VisitorsLoaded extends VisitorsState {
  const VisitorsLoaded({required this.inside, required this.visits});

  /// Not checked out yet, whenever they came.
  final List<Visit> inside;

  /// The visits that began in the chosen period.
  final List<Visit> visits;
}

class VisitorsFailed extends VisitorsState {
  const VisitorsFailed(this.failure);

  final ApiClientException failure;
}

/// The tabs above the table (Figma `1762:506`, `1762:2`).
enum VisitorTab { insideNow, allVisits }

/// Loads who is inside and the visits of the chosen period, remembers the
/// period in this browser (Today at first), and filters for display. Holds no
/// rules: the server says who is inside and which visits are in the period.
class VisitorsController extends ChangeNotifier {
  VisitorsController(this._api, this._store, {required DateTime today})
    : _period = ChosenPeriod.decode(_store.read(_storeKey), today, byDefault: PeriodPreset.today);

  static const _storeKey = 'jitan.visitors.period';

  final VisitorsApi _api;
  final SessionStore _store;

  VisitorsState _state = const VisitorsLoading();
  VisitorsState get state => _state;

  ChosenPeriod _period;
  ChosenPeriod get period => _period;

  String _search = '';
  VisitorTab _tab = VisitorTab.allVisits;
  int _latestRequest = 0;
  bool _disposed = false;

  String get search => _search;
  VisitorTab get tab => _tab;

  List<Visit> get inside => switch (_state) {
    VisitorsLoaded(:final inside) => inside,
    _ => const [],
  };

  List<Visit> get visits => switch (_state) {
    VisitorsLoaded(:final visits) => visits,
    _ => const [],
  };

  /// The chosen tab's visits that match the search.
  List<Visit> get visible => [
    for (final visit in _tab == VisitorTab.insideNow ? inside : visits)
      if (_matches(visit)) visit,
  ];

  bool _matches(Visit visit) {
    if (_search.isEmpty) return true;
    final text = '${visit.name} ${visit.company ?? ''} ${visit.host}';
    return text.toLowerCase().contains(_search.toLowerCase());
  }

  /// A new period keeps the old list up until the new one arrives; only the
  /// latest answer counts.
  Future<void> load() async {
    final request = ++_latestRequest;
    if (_state is! VisitorsLoaded) _emit(const VisitorsLoading());
    try {
      final list = await _api.list(_period.from, _period.to);
      if (request == _latestRequest) _emit(VisitorsLoaded(inside: list.inside, visits: list.visits));
    } on ApiClientException catch (failure) {
      if (request == _latestRequest) _emit(VisitorsFailed(failure));
    }
  }

  void updatePeriod(ChosenPeriod period) {
    _period = period;
    _store.write(_storeKey, period.encode());
    _notify();
    load();
  }

  /// Checks [visit] out; the lists follow the server's answer.
  Future<Visit> checkOut(Visit visit) async {
    final left = await _api.checkOut(visit);
    _emit(VisitorsLoaded(
      inside: [for (final other in inside) if (other.id != left.id) other],
      visits: _replaced(visits, left),
    ));
    return left;
  }

  /// Removes [visit]'s photo at the visitor's request; the lists follow the
  /// server's answer.
  Future<Visit> removePhoto(Visit visit) async {
    final now = await _api.removePhoto(visit);
    _emit(VisitorsLoaded(inside: _replaced(inside, now), visits: _replaced(visits, now)));
    return now;
  }

  static List<Visit> _replaced(List<Visit> list, Visit visit) => [for (final other in list) other.id == visit.id ? visit : other];

  void updateSearch(String text) {
    _search = text.trim();
    _notify();
  }

  void updateTab(VisitorTab tab) {
    _tab = tab;
    _notify();
  }

  void _emit(VisitorsState state) {
    _state = state;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
