import 'package:flutter/widgets.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';

import 'activity_controller.dart';
import 'switch_kind.dart';

/// One tap switches (Figma `1848:2`): which row is being saved, and whether
/// the last one failed. Shared by Switch and its search page.
class SwitchSaver extends ChangeNotifier {
  SwitchSaver(this._controller, {this.placeNow, this.startFirst});

  final ActivityController _controller;

  /// The location the phone is in now, when it knows.
  final Future<int?> Function()? placeNow;

  /// On a finished day (Figma `1904:4`): starts the day again before the
  /// switch; `false` when the start wasn't saved.
  final Future<bool> Function()? startFirst;

  /// The row being saved: a project's id, [transport] or [noProject].
  Object? saving;
  bool failed = false;

  static const transport = 'transport';
  static const noProject = 'none';

  bool get busy => saving != null;

  /// True once the server has the switch.
  Future<bool> toProject(MyProject project) => _save(project.id, () async {
    final kind = SwitchKind.of(
      project,
      projects: _controller.activity.projects,
      insideAddressId: await placeNow?.call(),
    );
    await _controller.switchTo(kind: kind, projectId: project.id);
  });

  /// Done with the project, not the day (Figma `1906:4`): work on no
  /// project, as the tablet's "Stop working on it".
  Future<bool> toNoProject() => _save(noProject, () => _controller.switchTo(kind: ActivityKind.work));

  /// Travelling, on the project they are on.
  Future<bool> toTransport() => _save(
    transport,
    () => _controller.switchTo(kind: ActivityKind.transport, projectId: _controller.activity.current?.project?.id),
  );

  Future<bool> _save(Object row, Future<void> Function() send) async {
    if (busy) return false;
    saving = row;
    failed = false;
    notifyListeners();
    try {
      if (startFirst case final start? when !await start()) {
        saving = null;
        failed = true;
        notifyListeners();
        return false;
      }
      await send();
      // The row keeps saying so until its page has closed.
      return true;
    } on ApiClientException {
      saving = null;
      failed = true;
      notifyListeners();
      return false;
    }
  }
}
