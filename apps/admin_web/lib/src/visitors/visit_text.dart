import 'package:flutter/widgets.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// How a visit's moments are said. The server worked out the day and the
/// times at the workplace; nothing is calculated here.
abstract final class VisitText {
  /// "09:48" for a visit of today, "15 Dec, 09:48" for an earlier one.
  static String arrived(BuildContext context, Visit visit) {
    if (visit.isToday) return visit.arrivalLocal;
    final parts = visit.day.split('-');
    final month = parts.length == 3 ? int.tryParse(parts[1]) : null;
    final day = parts.length == 3 ? int.tryParse(parts[2]) : null;
    if (month == null || day == null || month < 1 || month > 12) return visit.arrivalLocal;
    return context.t(
      AdminTextKeys.visitorsDayTime,
      args: {'day': day, 'month': context.t(CommonTextKeys.monthShort[month - 1]), 'time': visit.arrivalLocal},
    );
  }

  /// "Here now · arrived 09:48", or "Left at 10:05".
  static String status(BuildContext context, Visit visit) => switch (visit.departureLocal) {
    null => context.t(AdminTextKeys.visitorsPanelHere, args: {'time': arrived(context, visit)}),
    final left => context.t(AdminTextKeys.visitorsPanelLeft, args: {'time': left}),
  };
}
