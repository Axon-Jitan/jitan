import 'package:jitan_models/jitan_models.dart';

import 'home_clock.dart';

/// When Finish asks first (product owner, 2026-12-21; Figma `1903:79`): one
/// tap ended a day at 12:14 by mistake. On a normal day Finish stays one tap;
/// well before the planned finish, or on a day with nothing planned, the
/// phone asks "Finish work at 12:48?" before anything is sent.
abstract final class EarlyFinish {
  /// How much earlier than the planned finish counts as early.
  static const margin = Duration(minutes: 30);

  /// Whether finishing at [now] asks first.
  static bool asks(MyDay day, DateTime now) {
    final planned = HomeClock.minutesOf(day.scheduledFinish);
    if (planned == null) return true;
    final local = now.toLocal();
    return local.hour * 60 + local.minute < planned - margin.inMinutes;
  }
}
