import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../l10n/admin_text_keys.dart';
import 'schedule_kind.dart';

/// The schedule form's choices from `GET /schedules/options`.
sealed class ScheduleOptionsState {
  const ScheduleOptionsState();
}

class ScheduleOptionsLoading extends ScheduleOptionsState {
  const ScheduleOptionsLoading();
}

class ScheduleOptionsLoaded extends ScheduleOptionsState {
  const ScheduleOptionsLoaded(this.options);

  final ScheduleOptions options;
}

class ScheduleOptionsFailed extends ScheduleOptionsState {
  const ScheduleOptionsFailed(this.failure);

  final ApiClientException failure;
}

/// A text key and its arguments, shown under the form.
typedef ScheduleFormMessage = ({String key, Map<String, Object> args});

/// The parts of the schedule form, each with its own checks (Figma
/// `HR / Schedules V4 — create schedule, one page`): Hours (the group, days,
/// hours and break) and Rules.
enum ScheduleSection { hours, rules }

/// State of the Create / Edit schedule form: a group's whole schedule on one
/// page (Hours and Rules, 2026-12-11; a wizard before), and
/// one save (`PUT /schedules/groups/{groupId}`, hours and break together in
/// one transaction). Every schedule has a break; HR only chooses its length
/// and the server places it in the middle of each working day (product
/// owner, 2026-10-20; decision D28). Agreed with the product owner on 2026-10-20 instead of
/// separate Work hours and Break wizards (Figma 1365:…), so a break never
/// comes before its working hours.
///
/// The checks here only give HR quick feedback; the server validates every
/// value again and is the authority (ENGINEERING_RULES §19).
class ScheduleFormController extends ChangeNotifier {
  /// With [group], the wizard edits that group's schedule, filled in. With
  /// [groupId] only, it creates a schedule for that group, already chosen
  /// (e.g. from the group's page). With [options] already loaded, it is
  /// ready at once. With [fromGroupPage], the group can't be changed: HR
  /// opened the wizard on that group.
  ScheduleFormController(
    this._api, {
    required this.groups,
    GroupSchedule? group,
    ScheduleOptions? options,
    int? groupId,
    bool fromGroupPage = false,
  }) : _groupId = group?.group.id ?? groupId,
       _options = options == null ? const ScheduleOptionsLoading() : ScheduleOptionsLoaded(options),
       _groupFixed = group != null || (fromGroupPage && groupId != null) {
    if (group != null) editExisting();
  }

  final bool _groupFixed;

  /// The group is set and shown under the title, not picked: when opened on
  /// a schedule (Edit) or on the group's page. Opened with "Add schedule",
  /// the group stays a choice, also once it turned into an edit.
  bool get groupLocked => _groupFixed;

  final SchedulesApi _api;

  /// Every active group, from the Schedules list.
  final List<GroupSchedule> groups;

  ScheduleOptionsState _options;
  ScheduleOptionsState get options => _options;

  int? _groupId;
  int? get groupId => _groupId;

  /// Editing a schedule the group already has, filled in with it.
  bool _editing = false;
  bool get editing => _editing;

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

  String arrivalTolerance = '0';
  String leavingTolerance = '0';

  ScheduleRounding? _startRounding, _finishRounding;
  ScheduleRounding? get startRounding => _startRounding;
  ScheduleRounding? get finishRounding => _finishRounding;

  bool _submitting = false;
  bool get submitting => _submitting;

  final Map<String, ScheduleFormMessage> _fieldErrors = {};
  Map<String, ScheduleFormMessage> get fieldErrors => Map.unmodifiable(_fieldErrors);

  /// A failure not tied to a field (network, server, …).
  ApiClientException? _failure;
  ApiClientException? get failure => _failure;

  bool _disposed = false;

  /// Field names for [fieldErrors].
  static const fieldDays = 'days';
  static const fieldHours = 'hours';
  static const fieldBreak = 'break';
  static const fieldArrival = 'arrival';
  static const fieldLeaving = 'leaving';
  static const fieldForm = 'form';

  GroupSchedule? get group => groups.where((g) => g.group.id == _groupId).firstOrNull;

  /// No employee has this as their only group, so nothing can hold the
  /// schedule (Figma "blocked" 1317:742).
  bool get blocked => group?.status == GroupScheduleStatus.noSingleGroupEmployees;

  /// The group's employees have different schedules (Figma "warning" 1317:933).
  bool get employeesDiffer => group?.status == GroupScheduleStatus.employeesDiffer;

  /// Creating a schedule for a group that has one (Figma "conflict" 1317:1124).
  bool get conflict => !_editing && group != null && scheduleExists(group!);

  /// The schedule as it was opened to edit, to tell whether HR changed it.
  String? _opened;

  /// Whether there is something to save: always for a new schedule, and for
  /// employees with different hours (saving gives them all the same); when
  /// editing, only once a value differs from the schedule as opened.
  bool get changed => !_editing || employeesDiffer || _values() != _opened;

  /// Every value of the form as one text, to compare.
  String _values() => [
    for (final id in _dayIds.toList()..sort()) '$id ${effectiveHoursOf(id).start}-${effectiveHoursOf(id).finish}',
    'break $_breakLength',
    'tolerance ${arrivalTolerance.trim()} ${leavingTolerance.trim()}',
    for (final r in [_startRounding, _finishRounding]) 'rounding ${r?.intervalMinutes} ${r?.roundUp}',
  ].join('|');

  /// What HR typed for the tolerance; the text boxes are the dialog's.
  void setTolerance({required String arrival, required String leaving}) {
    if (arrival == arrivalTolerance && leaving == leavingTolerance) return;
    _change(() {
      arrivalTolerance = arrival;
      leavingTolerance = leaving;
    });
  }

  /// Whether Save may be pressed: a group that can hold a schedule, at least
  /// one day, and something changed. Everything else is checked when saving.
  bool get canSave =>
      !_submitting &&
      changed &&
      group != null &&
      !blocked &&
      !conflict &&
      _options is ScheduleOptionsLoaded &&
      _dayIds.isNotEmpty;

  ({String? start, String? finish}) hoursOf(int dayId) => _dayHours[dayId] ?? (start: null, finish: null);

  /// The hours of [dayId] as entered: the shared ones, or that day's.
  ({String? start, String? finish}) effectiveHoursOf(int dayId) =>
      _sameHours ? (start: _start, finish: _finish) : hoursOf(dayId);

  Future<void> loadOptions() async {
    _options = const ScheduleOptionsLoading();
    _notify();
    try {
      _options = ScheduleOptionsLoaded(await _api.options());
    } on ApiClientException catch (failure) {
      _options = ScheduleOptionsFailed(failure);
    }
    _notify();
  }

  /// Chooses the group (Figma `1707:2`, `1707:191`). One that already has a
  /// schedule opens it to edit, filled in; one without starts empty again,
  /// so a schedule is never copied from one group to another by accident.
  void selectGroup(int? id) {
    if (id == _groupId) return;
    _groupId = id;
    final chosen = group;
    if (chosen != null && scheduleExists(chosen)) return editExisting();
    final wasEditing = _editing;
    _editing = false;
    if (wasEditing) _clear();
    _change(() {});
  }

  /// Whether [group] already has hours or a break.
  static bool scheduleExists(GroupSchedule group) =>
      hasSchedule(group, ScheduleKind.workHours) || hasSchedule(group, ScheduleKind.breaks);

  /// Back to an empty form.
  void _clear() {
    _dayIds.clear();
    _dayHours.clear();
    _sameHours = true;
    _start = _finish = null;
    _breakLength = null;
    arrivalTolerance = '0';
    leavingTolerance = '0';
    _startRounding = _finishRounding = null;
  }

  void toggleDay(int dayId) => _change(() {
    if (!_dayIds.remove(dayId)) {
      _dayIds.add(dayId);
      // A day added while setting hours per day starts with the shared hours.
      if (!_sameHours && _dayHours[dayId] == null) _dayHours[dayId] = (start: _start, finish: _finish);
    }
  });

  /// Selects exactly [dayIds] (the "Mon–Fri" shortcut).
  void selectDays(Iterable<int> dayIds) => _change(() => _dayIds
    ..clear()
    ..addAll(dayIds));

  /// Per day, every chosen day starts with the shared hours, so HR only
  /// changes the days that differ.
  void setSameHours(bool same) => _change(() {
    _sameHours = same;
    if (same) return;
    for (final id in _dayIds) {
      final day = hoursOf(id);
      if (day.start == null && day.finish == null) _dayHours[id] = (start: _start, finish: _finish);
    }
  });

  void setStart(String? time) => _change(() => _start = time);

  void setFinish(String? time) => _change(() => _finish = time);

  void setDayStart(int dayId, String? time) => _change(() => _dayHours[dayId] = (start: time, finish: hoursOf(dayId).finish));

  void setDayFinish(int dayId, String? time) => _change(() => _dayHours[dayId] = (start: hoursOf(dayId).start, finish: time));

  void setBreakLength(int? minutes) => _change(() => _breakLength = minutes);

  void setStartRounding(ScheduleRounding? rounding) => _change(() => _startRounding = rounding);

  void setFinishRounding(ScheduleRounding? rounding) => _change(() => _finishRounding = rounding);

  /// Switches to editing the selected group's schedule, filled in with it.
  /// When the employees differ, the set most of them have.
  void editExisting() {
    final current = group;
    if (current == null) return;
    _editing = true;
    _dayIds.clear();
    _dayHours.clear();
    final variant = current.variants.firstOrNull;
    final days = [for (final d in variant?.workDays ?? const <WorkDaySchedule>[]) if (d.start != null && d.finish != null) d];
    for (final d in days) {
      _dayIds.add(d.day.id);
      _dayHours[d.day.id] = (start: d.start!.time, finish: d.finish!.time);
    }
    final first = days.firstOrNull;
    _start = first?.start!.time;
    _finish = first?.finish!.time;
    _sameHours = days.every((d) => d.start!.time == _start && d.finish!.time == _finish);
    arrivalTolerance = '${first?.start!.toleranceMinutes ?? 0}';
    leavingTolerance = '${first?.finish!.toleranceMinutes ?? 0}';
    _startRounding = first?.start!.rounding;
    _finishRounding = first?.finish!.rounding;
    final breaks = variant?.breaks ?? const <BreakSchedule>[];
    _breakLength = breaks.firstOrNull?.lengthMinutes;
    _opened = _values();
    _change(() {});
  }

  /// Checks both parts and saves the whole schedule. The group's schedule as
  /// the server stored it, or `null` when it was refused ([fieldErrors] /
  /// [failure] say why, next to the field concerned).
  Future<GroupSchedule?> submit() async {
    final current = group;
    final loaded = _options;
    if (current == null || loaded is! ScheduleOptionsLoaded || _submitting) return null;
    _fieldErrors.clear();
    _failure = null;
    for (final section in ScheduleSection.values) {
      _validate(section, loaded.options);
    }
    if (_fieldErrors.isNotEmpty) {
      _notify();
      return null;
    }

    final days = _selectedDays(loaded.options);
    _submitting = true;
    _notify();
    try {
      return await _api.setSchedule(
        current.group.id,
        SetGroupScheduleRequest(
          workHours: SetWorkHoursRequest(
            days: [
              for (final day in days)
                WorkHoursDay(dayId: day.id, start: effectiveHoursOf(day.id).start!, finish: effectiveHoursOf(day.id).finish!),
            ],
            arrivalToleranceMinutes: int.parse(arrivalTolerance.trim()),
            leavingToleranceMinutes: int.parse(leavingTolerance.trim()),
            startRounding: _startRounding,
            finishRounding: _finishRounding,
          ),
          breakMinutes: _breakLength!,
        ),
      );
    } on ApiClientException catch (failure) {
      _serverFailure(current, failure);
      return null;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  List<ScheduleDay> _selectedDays(ScheduleOptions options) => [
    for (final day in options.days) if (_dayIds.contains(day.id)) day,
  ];

  /// The checks of one part of the form.
  void _validate(ScheduleSection section, ScheduleOptions options) {
    final days = _selectedDays(options);
    switch (section) {
      case ScheduleSection.hours:
        if (days.isEmpty) _error(fieldDays, AdminTextKeys.scheduleErrorNoDays);
        for (final day in days) {
          final start = _minutes(effectiveHoursOf(day.id).start), finish = _minutes(effectiveHoursOf(day.id).finish);
          if (start == null || finish == null) {
            _error(fieldHours, AdminTextKeys.scheduleErrorDays);
          } else if (finish <= start) {
            _error(fieldHours, AdminTextKeys.scheduleErrorFinishBeforeStart);
          }
        }
        // The break is in the same part as the hours.
        final length = _breakLength;
        if (length == null) {
          _error(fieldBreak, AdminTextKeys.scheduleErrorBreakIncomplete);
          return;
        }
        for (final day in days) {
          final workStart = _minutes(effectiveHoursOf(day.id).start), workFinish = _minutes(effectiveHoursOf(day.id).finish);
          // Missing or wrong hours are already reported above.
          if (workStart != null && workFinish != null && workFinish > workStart && length >= workFinish - workStart) {
            _error(fieldBreak, AdminTextKeys.scheduleErrorBreakOutside);
          }
        }
      case ScheduleSection.rules:
        for (final (field, rounding) in [(SetWorkHoursRequest.fieldStartRounding, _startRounding), (SetWorkHoursRequest.fieldFinishRounding, _finishRounding)]) {
          if (rounding != null && !options.roundingIntervalMinutes.contains(rounding.intervalMinutes)) {
            _error(field, AdminTextKeys.scheduleRoundingCustomError, {'max': options.roundingIntervalMinutes.last});
          }
        }
        for (final (field, text) in [(fieldArrival, arrivalTolerance), (fieldLeaving, leavingTolerance)]) {
          final minutes = int.tryParse(text.trim());
          if (minutes == null || minutes < 0 || minutes > options.maxToleranceMinutes) {
            _error(field, AdminTextKeys.scheduleErrorTolerance, {'max': options.maxToleranceMinutes});
          }
        }
    }
  }

  /// Shows a refusal from the server next to the field it concerns.
  void _serverFailure(GroupSchedule current, ApiClientException failure) {
    final error = failure.error;
    switch (error?.code) {
      case ApiErrorCode.validationFailed:
        final field = switch (error!.field) {
          SetWorkHoursRequest.fieldStartRounding => SetWorkHoursRequest.fieldStartRounding,
          SetWorkHoursRequest.fieldFinishRounding => SetWorkHoursRequest.fieldFinishRounding,
          SetWorkHoursRequest.fieldArrivalTolerance => fieldArrival,
          SetWorkHoursRequest.fieldLeavingTolerance => fieldLeaving,
          SetGroupScheduleRequest.fieldBreakMinutes => fieldBreak,
          _ => fieldHours,
        };
        _error(field, AdminTextKeys.scheduleErrorDays);
      case ApiErrorCode.groupWithoutEmployees:
        _error(fieldForm, AdminTextKeys.scheduleFormBlocked, {'group': current.group.name});
      default:
        _failure = failure;
    }
  }

  void _error(String field, String key, [Map<String, Object> args = const {}]) =>
      _fieldErrors.putIfAbsent(field, () => (key: key, args: args));

  static int? _minutes(String? time) {
    if (time == null) return null;
    final parts = time.split(':');
    return parts.length == 2 ? (int.tryParse(parts[0]) ?? -1) * 60 + (int.tryParse(parts[1]) ?? 0) : null;
  }

  void _change(VoidCallback update) {
    update();
    _fieldErrors.clear();
    _failure = null;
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
