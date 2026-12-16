import 'package:flutter/foundation.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import '../schedules/schedule_kind.dart';

/// What a group's panel is showing.
sealed class GroupPanelState {
  const GroupPanelState();
}

class GroupPanelLoading extends GroupPanelState {
  const GroupPanelLoading();
}

class GroupPanelLoaded extends GroupPanelState {
  const GroupPanelLoaded({required this.group, required this.members, required this.schedules});

  final GroupOverview group;
  final List<GroupMember> members;

  /// Every active group's schedule (the schedule wizard's choices); this
  /// group's is [schedule].
  final List<GroupSchedule> schedules;

  GroupSchedule? get schedule => schedules.where((s) => s.group.id == group.id).firstOrNull;
}

class GroupPanelFailed extends GroupPanelState {
  const GroupPanelFailed(this.failure);

  final ApiClientException failure;
}

/// Loads one group's panel: the group, its members from every company and
/// its schedule. The server decides everything; this only sequences calls.
class GroupPanelController extends ChangeNotifier {
  GroupPanelController({
    required this.groupId,
    required this.groupsApi,
    required this.membersApi,
    required this.schedulesApi,
  });

  final int groupId;
  final GroupManagementApi groupsApi;
  final GroupMembersApi membersApi;
  final SchedulesApi schedulesApi;

  GroupPanelState _state = const GroupPanelLoading();
  GroupPanelState get state => _state;
  bool _disposed = false;

  /// Loads the group. A reload after a change keeps what is shown until the
  /// new answer is there, so the panel never blinks.
  Future<void> load() async {
    if (_state is! GroupPanelLoaded) _emit(const GroupPanelLoading());
    try {
      final group = (await groupsApi.overview()).where((g) => g.id == groupId).firstOrNull;
      if (group == null) {
        _emit(const GroupPanelFailed(ApiClientException.server(404, ApiError(code: ApiErrorCode.notFound, message: 'No such group.'))));
        return;
      }
      final members = await membersApi.members(groupId);
      final schedules = await schedulesApi.groupSchedules();
      _emit(GroupPanelLoaded(group: group, members: members, schedules: schedules));
    } on ApiClientException catch (failure) {
      _emit(GroupPanelFailed(failure));
    }
  }

  /// Removes [member]; the failure, or `null` once the server confirmed
  /// (the page then reloads, as the group's schedule may have changed).
  Future<ApiClientException?> remove(GroupMember member) async {
    try {
      await membersApi.remove(groupId, member.id);
    } on ApiClientException catch (failure) {
      return failure;
    }
    await load();
    return null;
  }

  /// Removes the group's work hours or break ([kind]); the failure, or
  /// `null` once the server confirmed (the page then reloads).
  Future<ApiClientException?> removeSchedule(ScheduleKind kind) async {
    try {
      switch (kind) {
        case ScheduleKind.workHours:
          await schedulesApi.removeWorkHours(groupId);
        case ScheduleKind.breaks:
          await schedulesApi.removeBreaks(groupId);
      }
    } on ApiClientException catch (failure) {
      return failure;
    }
    await load();
    return null;
  }

  void _emit(GroupPanelState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
