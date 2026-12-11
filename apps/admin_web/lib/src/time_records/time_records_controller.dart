import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../period/chosen_period.dart';
import 'time_record_status_filter.dart';

sealed class TimeRecordsState {
  const TimeRecordsState();
}

class TimeRecordsLoading extends TimeRecordsState {
  const TimeRecordsLoading();
}

class TimeRecordsLoaded extends TimeRecordsState {
  const TimeRecordsLoaded(this.days);

  final List<TimeRecordDay> days;
}

class TimeRecordsFailed extends TimeRecordsState {
  const TimeRecordsFailed(this.failure);

  final ApiClientException failure;
}

/// Loads Time records for the chosen company (or every company), period and
/// employee search. The status filter only narrows what is loaded; the
/// server calculates every status.
class TimeRecordsController extends ChangeNotifier {
  TimeRecordsController(
    this._api, {
    DateTime Function()? today,
    this.searchDelay = const Duration(milliseconds: 300),
    this._status,
    ({DateTime from, DateTime to})? range,
    String search = '',
  }) : _today = today ?? DateTime.now,
       _search = search.trim() {
    _period = range == null ? ChosenPeriod.of(_defaultPreset, _today()) : ChosenPeriod(PeriodPreset.custom, range.from, range.to);
  }

  final TimeRecordsApi _api;
  final DateTime Function() _today;
  final Duration searchDelay;

  TimeRecordsState _state = const TimeRecordsLoading();
  TimeRecordsState get state => _state;

  int? _companyId;
  int? get companyId => _companyId;
  String _search;

  /// The period, chosen with the Dashboard's picker (Figma "Time records V2
  /// — period", 2026-12-11): "Last 7 days" at first, or the exact days a
  /// Dashboard link opened.
  late ChosenPeriod _period;
  ChosenPeriod get period => _period;

  static const _defaultPreset = PeriodPreset.last7Days;

  TimeRecordStatusFilter? _status;
  TimeRecordStatusFilter? get status => _status;

  Timer? _searchTimer;
  int _request = 0;
  bool _disposed = false;

  /// The days the status filter lets through.
  List<TimeRecordDay> get visibleDays => switch (_state) {
    TimeRecordsLoaded(:final days) => [for (final d in days) if (_status?.lets(d) ?? true) d],
    _ => const [],
  };

  /// Every day loaded for the period, whatever the status filter.
  int get loadedCount => switch (_state) {
    TimeRecordsLoaded(:final days) => days.length,
    _ => 0,
  };

  /// The days loaded with something for HR to fix or review, whatever the
  /// status filter shows (the header's "24 days to review").
  int get toReviewCount => switch (_state) {
    TimeRecordsLoaded(:final days) => days.where(TimeRecordStatusFilter.toReview.lets).length,
    _ => 0,
  };

  /// The first and last day shown.
  (DateTime, DateTime) get dates => (
    DateTime.utc(_period.from.year, _period.from.month, _period.from.day),
    DateTime.utc(_period.to.year, _period.to.month, _period.to.day),
  );

  DateTime get today => _today();

  bool get isFiltered =>
      _companyId != null || _search.isNotEmpty || _period.preset != _defaultPreset || _status != null;

  Future<void> load() async {
    final request = ++_request;
    _emit(const TimeRecordsLoading());
    final (from, to) = dates;
    try {
      final days = await _api.list(from: from, to: to, companyId: _companyId, search: _search);
      if (request == _request) _emit(TimeRecordsLoaded(days));
    } on ApiClientException catch (failure) {
      if (request == _request) _emit(TimeRecordsFailed(failure));
    }
  }

  void selectCompany(int? id) {
    if (id == _companyId) return;
    _companyId = id;
    load();
  }

  void selectPeriod(ChosenPeriod period) {
    if (period.preset == _period.preset && period.from == _period.from && period.to == _period.to) return;
    _period = period;
    load();
  }

  void selectStatus(TimeRecordStatusFilter? status) {
    _status = status;
    _emit(_state);
  }

  void updateSearch(String text) {
    final search = text.trim();
    if (search == _search) return;
    _search = search;
    _searchTimer?.cancel();
    _searchTimer = Timer(searchDelay, load);
  }

  /// "Clear": every company, the last 7 days, all days, no search.
  void resetAll() {
    _searchTimer?.cancel();
    _companyId = null;
    _search = '';
    _period = ChosenPeriod.of(_defaultPreset, _today());
    _status = null;
    load();
  }

  void _emit(TimeRecordsState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchTimer?.cancel();
    super.dispose();
  }
}
