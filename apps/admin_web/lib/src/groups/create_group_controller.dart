import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_form_controller.dart';
import 'group_name_error.dart';

/// State of Create group, one page (Figma `HR / Groups V3 — create group,
/// one page`, 2026-12-11): the name, the employees from every company, the
/// work hours and break, the attendance rules (tolerance, rounding), sent in
/// **one** request that the server saves in one transaction (`POST
/// /groups`). HR sets up a whole group in one pass (product owner,
/// 2026-10-22).
///
/// Employees and work hours are optional (product owner, 2026-10-21): hours
/// left empty are set later on the group page; hours begun must be complete.
/// The checks
/// here only give HR quick feedback; the server checks everything again and
/// is the authority (e.g. hours on IT's database as it is still need an
/// employee who is in no other group, ERD_GAPS GAP-15).
class CreateGroupController extends ChangeNotifier {
  CreateGroupController({required this._groupsApi, required this._schedulesApi});

  final GroupManagementApi _groupsApi;
  final SchedulesApi _schedulesApi;

  static final _time = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  String _name = '';
  String get name => _name;

  /// A text key under the name field.
  String? _nameError;
  String? get nameError => _nameError;

  Map<int, GroupMember> _selected = const {};
  Map<int, GroupMember> get selected => _selected;

  /// Chosen employees in other groups who "Use {group} hours" (Figma
  /// `1405:473`); the others keep theirs (the default).
  Set<int> _follow = const {};

  ScheduleOptionsState _options = const ScheduleOptionsLoading();
  ScheduleOptionsState get options => _options;

  final Set<int> _dayIds = {};
  Set<int> get dayIds => Set.unmodifiable(_dayIds);

  bool _sameHours = true;
  bool get sameHours => _sameHours;

  String? _start, _finish;
  String? get start => _start;
  String? get finish => _finish;
  final Map<int, ({String? start, String? finish})> _dayHours = {};

  int? _breakLength;
  int? get breakLength => _breakLength;

  /// Rules: minutes as typed, and the rounding of start and finish.
  String arrivalTolerance = '0';
  String leavingTolerance = '0';
  ScheduleRounding? _startRounding, _finishRounding;
  ScheduleRounding? get startRounding => _startRounding;
  ScheduleRounding? get finishRounding => _finishRounding;

  /// A text key under a tolerance field, by field ("arrival", "leaving").
  final Map<String, String> _toleranceErrors = {};
  Map<String, String> get toleranceErrors => Map.unmodifiable(_toleranceErrors);

  bool _submitting = false;
  bool get submitting => _submitting;

  /// A refusal not tied to a field.
  ApiClientException? _failure;
  ApiClientException? get failure => _failure;

  /// A text key for a refusal of the work hours, shown under them.
  String? _hoursFailureKey;
  String? get hoursFailureKey => _hoursFailureKey;

  bool _disposed = false;

  /// Whether [employee] will work the new group's hours: always when they
  /// are in no other group, otherwise when HR chose "Use … hours".
  bool follows(GroupMember employee) => employee.groups.isEmpty || _follow.contains(employee.id);

  /// "{n} of {total} employees will work the … hours."
  int get willWorkCount => _selected.values.where(follows).length;

  /// Every chosen employee keeps the hours of their other group.
  bool get everyoneKeepsHours => _selected.isNotEmpty && willWorkCount == 0;

  /// Whether Create group may be pressed: a name, and hours either left
  /// empty or complete.
  bool get canSubmit =>
      !_submitting &&
      _name.trim().isNotEmpty &&
      (_hoursEmpty ||
          (_options is ScheduleOptionsLoaded && _hoursComplete && hoursErrorKey == null && breakErrorKey == null));

  /// Whether the group is saved with work hours: some were entered.
  bool get withHours => !_hoursEmpty;

  /// No hours entered: the group is created without work hours.
  bool get _hoursEmpty =>
      _dayIds.isEmpty &&
      (_start ?? '').isEmpty &&
      (_finish ?? '').isEmpty &&
      _breakLength == null &&
      _dayHours.values.every((h) => (h.start ?? '').isEmpty && (h.finish ?? '').isEmpty);

  ({String? start, String? finish}) hoursOf(int dayId) =>
      _sameHours ? (start: _start, finish: _finish) : _dayHours[dayId] ?? (start: null, finish: null);

  /// "Finish must be after the start", once both times of a day are typed.
  String? get hoursErrorKey {
    for (final dayId in _dayIds) {
      final (:start, :finish) = hoursOf(dayId);
      final from = _minutes(start), to = _minutes(finish);
      if (from != null && to != null && to <= from) return AdminTextKeys.groupsErrorFinishBeforeStart;
    }
    return null;
  }

  /// The break must be shorter than every working day.
  String? get breakErrorKey {
    final minutes = _breakLength;
    if (minutes == null) return null;
    for (final dayId in _dayIds) {
      final (:start, :finish) = hoursOf(dayId);
      final from = _minutes(start), to = _minutes(finish);
      if (from != null && to != null && to > from && minutes >= to - from) return AdminTextKeys.scheduleErrorBreakOutside;
    }
    return null;
  }

  bool get _hoursComplete =>
      _dayIds.isNotEmpty &&
      _dayIds.every((id) => _minutes(hoursOf(id).start) != null && _minutes(hoursOf(id).finish) != null) &&
      _breakLength != null;

  void setName(String name) => _change(() {
    _name = name;
    _nameError = null;
  });

  void setSelected(Map<int, GroupMember> selected) => _change(() {
    _selected = Map.unmodifiable(selected);
    _follow = {for (final id in _follow) if (selected.containsKey(id)) id};
  });

  /// × on a chosen employee.
  void deselect(int employeeId) => setSelected({..._selected}..remove(employeeId));

  void setFollows(int employeeId, bool follows) =>
      _change(() => _follow = follows ? {..._follow, employeeId} : ({..._follow}..remove(employeeId)));

  void toggleDay(int dayId) => _change(() => _dayIds.contains(dayId) ? _dayIds.remove(dayId) : _dayIds.add(dayId));

  void selectDays(Iterable<int> dayIds) => _change(() => _dayIds
    ..clear()
    ..addAll(dayIds));

  void setSameHours(bool same) => _change(() {
    // Switching to hours per day starts every day from the shared hours.
    if (!same) {
      for (final id in _dayIds) {
        _dayHours.putIfAbsent(id, () => (start: _start, finish: _finish));
      }
    }
    _sameHours = same;
  });

  void setStart(String? time) => _change(() => _start = time);

  void setFinish(String? time) => _change(() => _finish = time);

  void setDayStart(int dayId, String? time) =>
      _change(() => _dayHours[dayId] = (start: time, finish: _dayHours[dayId]?.finish));

  void setDayFinish(int dayId, String? time) =>
      _change(() => _dayHours[dayId] = (start: _dayHours[dayId]?.start, finish: time));

  void setBreakLength(int? minutes) => _change(() => _breakLength = minutes);

  void setArrivalTolerance(String text) => _change(() {
    arrivalTolerance = text;
    _toleranceErrors.remove(_fieldArrival);
  });

  void setLeavingTolerance(String text) => _change(() {
    leavingTolerance = text;
    _toleranceErrors.remove(_fieldLeaving);
  });

  void setStartRounding(ScheduleRounding? rounding) => _change(() => _startRounding = rounding);

  void setFinishRounding(ScheduleRounding? rounding) => _change(() => _finishRounding = rounding);

  static const _fieldArrival = 'arrival';
  static const _fieldLeaving = 'leaving';

  /// The days, and the allowed break lengths, from the server.
  Future<void> loadOptions() async {
    _options = const ScheduleOptionsLoading();
    _notify();
    try {
      _options = ScheduleOptionsLoaded(await _schedulesApi.options());
    } on ApiClientException catch (failure) {
      _options = ScheduleOptionsFailed(failure);
    }
    _notify();
  }

  /// Tolerances are whole minutes from 0 to the allowed maximum.
  bool _validTolerances() {
    final max = switch (_options) {
      ScheduleOptionsLoaded(:final options) => options.maxToleranceMinutes,
      _ => 0,
    };
    _toleranceErrors.clear();
    for (final (field, text) in [(_fieldArrival, arrivalTolerance), (_fieldLeaving, leavingTolerance)]) {
      final minutes = int.tryParse(text.trim());
      if (minutes == null || minutes < 0 || minutes > max) _toleranceErrors[field] = AdminTextKeys.scheduleErrorTolerance;
    }
    final intervals = switch (_options) {
      ScheduleOptionsLoaded(:final options) => options.roundingIntervalMinutes,
      _ => const <int>[],
    };
    return _toleranceErrors.isEmpty && [_startRounding, _finishRounding].every((r) => r == null || intervals.contains(r.intervalMinutes));
  }

  int get maxToleranceMinutes => switch (_options) {
    ScheduleOptionsLoaded(:final options) => options.maxToleranceMinutes,
    _ => 0,
  };

  /// Checks the name and, with hours, the rules; then creates the group with
  /// its employees, work hours and attendance rules. The group as the server
  /// stored it, or `null` when refused (shown next to the field concerned).
  Future<GroupOverview?> submit() async {
    final loaded = _options;
    final withoutHours = !withHours;
    if (!canSubmit || (!withoutHours && loaded is! ScheduleOptionsLoaded)) return null;
    final problem = groupNameProblem(_name);
    final rulesWrong = !withoutHours && !_validTolerances();
    if (problem != null || rulesWrong) {
      _nameError = problem;
      _notify();
      return null;
    }
    _submitting = true;
    _failure = null;
    _hoursFailureKey = null;
    _notify();
    try {
      return await _groupsApi.create(
        CreateGroupRequest(
          name: _name.trim(),
          employeeIds: _selected.keys.toList(),
          followEmployeeIds: [
            for (final e in _selected.values)
              if (e.groups.isNotEmpty && _follow.contains(e.id)) e.id,
          ],
          schedule: withoutHours || loaded is! ScheduleOptionsLoaded ? null : SetGroupScheduleRequest(
            workHours: SetWorkHoursRequest(
              days: [
                for (final day in loaded.options.days)
                  if (_dayIds.contains(day.id))
                    WorkHoursDay(dayId: day.id, start: hoursOf(day.id).start!, finish: hoursOf(day.id).finish!),
              ],
              arrivalToleranceMinutes: int.parse(arrivalTolerance.trim()),
              leavingToleranceMinutes: int.parse(leavingTolerance.trim()),
              startRounding: _startRounding,
              finishRounding: _finishRounding,
            ),
            breakMinutes: _breakLength!,
          ),
        ),
      );
    } on ApiClientException catch (failure) {
      _refused(failure);
      return null;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  /// Shows a refusal next to what it is about.
  void _refused(ApiClientException failure) {
    final error = failure.error;
    if (groupNameErrorKey(failure) case final key?) {
      _nameError = key;
    } else if (withHours &&
        (error?.code == ApiErrorCode.groupWithoutEmployees || error?.field == CreateGroupRequest.fieldEmployeeIds)) {
      // The hours have nobody to be kept on (IT's database as it is).
      _hoursFailureKey = AdminTextKeys.groupsErrorHoursNeedEmployee;
    } else {
      _failure = failure;
    }
  }

  static int? _minutes(String? time) {
    final match = time == null ? null : _time.firstMatch(time);
    return match == null ? null : int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  }

  void _change(VoidCallback update) {
    update();
    _failure = null;
    _hoursFailureKey = null;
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
