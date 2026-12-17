import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

/// What the Visitors page is showing.
sealed class VisitorsState {
  const VisitorsState();
}

class VisitorsLoading extends VisitorsState {
  const VisitorsLoading();
}

class VisitorsLoaded extends VisitorsState {
  const VisitorsLoaded(this.visits);

  final List<Visit> visits;
}

class VisitorsFailed extends VisitorsState {
  const VisitorsFailed(this.failure);

  final ApiClientException failure;
}

/// The tabs above the table.
enum VisitorTab { hereNow, today, earlier }

/// Loads the visits and filters them for display. Holds no rules: the server
/// says who is still inside and which visits are today's.
class VisitorsController extends ChangeNotifier {
  VisitorsController(this._api);

  final VisitorsApi _api;

  VisitorsState _state = const VisitorsLoading();
  VisitorsState get state => _state;

  String _search = '';
  VisitorTab _tab = VisitorTab.today;
  bool _disposed = false;

  String get search => _search;
  VisitorTab get tab => _tab;

  List<Visit> get all => switch (_state) {
    VisitorsLoaded(:final visits) => visits,
    _ => const [],
  };

  /// How many visits a tab holds, whatever is searched for.
  int count(VisitorTab tab) => all.where((visit) => _isIn(visit, tab)).length;

  List<Visit> get visible => [
    for (final visit in all)
      if (_isIn(visit, _tab) && _matches(visit)) visit,
  ];

  static bool _isIn(Visit visit, VisitorTab tab) => switch (tab) {
    VisitorTab.hereNow => visit.isHere,
    VisitorTab.today => visit.isToday,
    VisitorTab.earlier => !visit.isToday,
  };

  bool _matches(Visit visit) {
    if (_search.isEmpty) return true;
    final text = '${visit.name} ${visit.company ?? ''} ${visit.host}';
    return text.toLowerCase().contains(_search.toLowerCase());
  }

  Future<void> load() async {
    if (_state is! VisitorsLoaded) _emit(const VisitorsLoading());
    try {
      _emit(VisitorsLoaded(await _api.list()));
    } on ApiClientException catch (failure) {
      _emit(VisitorsFailed(failure));
    }
  }

  /// Checks [visit] out; the list follows the server's answer.
  Future<Visit> checkOut(Visit visit) async {
    final left = await _api.checkOut(visit);
    _emit(VisitorsLoaded([for (final other in all) other.id == left.id ? left : other]));
    return left;
  }

  /// Removes [visit]'s photo at the visitor's request; the list follows the
  /// server's answer.
  Future<Visit> removePhoto(Visit visit) async {
    final now = await _api.removePhoto(visit);
    _emit(VisitorsLoaded([for (final other in all) other.id == now.id ? now : other]));
    return now;
  }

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
