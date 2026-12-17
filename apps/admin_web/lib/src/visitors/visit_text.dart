import 'package:flutter/widgets.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// How a visit's moments are said. The server worked out the day and the
/// times at the workplace; nothing is calculated here.
abstract final class VisitText {
  /// "09:48" for a visit of today, "Tue 15 Dec · 09:48" for an earlier one,
  /// and always with the day when [withDay] (a period of several days,
  /// Figma `1762:282`).
  static String arrived(BuildContext context, Visit visit, {bool withDay = false}) {
    if (visit.isToday && !withDay) return visit.arrivalLocal;
    final day = DateTime.tryParse(visit.day);
    if (day == null) return visit.arrivalLocal;
    return context.t(
      AdminTextKeys.visitorsDayTime,
      args: {
        'weekday': context.t(CommonTextKeys.weekdayShort[day.weekday - 1]),
        'day': day.day,
        'month': context.t(CommonTextKeys.monthShort[day.month - 1]),
        'time': visit.arrivalLocal,
      },
    );
  }

  /// "Here now · arrived 09:48", or "Left at 10:05".
  static String status(BuildContext context, Visit visit) => switch (visit.departureLocal) {
    null => context.t(AdminTextKeys.visitorsPanelHere, args: {'time': arrived(context, visit)}),
    final left => context.t(AdminTextKeys.visitorsPanelLeft, args: {'time': left}),
  };
}
