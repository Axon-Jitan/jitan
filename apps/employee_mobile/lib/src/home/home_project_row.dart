import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../activity/activity_text.dart';
import '../l10n/employee_text_keys.dart';
import '../widgets/phone_widgets.dart';

/// Home's project (Figma `1901:254`, 2026-12-21): one row that is tapped as a
/// whole to switch: the project, what they do on it and since when, and the
/// switch sign in ink on a soft round space. No box.
/// Only what Jitan knows: without a project it says so, and work goes on.
/// Once the day is done ([until], Figma `1904:4`) it is the last project,
/// "Last project · until 12:41" with a chevron: the way back to work.
class HomeProjectRow extends StatelessWidget {
  const HomeProjectRow({super.key, required this.activity, required this.onSwitch, this.until});

  final CurrentActivity? activity;
  final VoidCallback onSwitch;

  /// When the finished day ended, `HH:mm`; `null` while the day runs.
  final String? until;

  @override
  Widget build(BuildContext context) {
    final current = activity;
    final project = current?.project;
    final since = current?.since.toLocal();
    final ended = until;
    final detail = switch ((current, since, ended)) {
      (_, _, final time?) => context.t(EmployeeTextKeys.homeProjectUntil, args: {
        'what': project != null ? context.t(EmployeeTextKeys.homeProjectLast) : ActivityText.kind(context, current?.kind ?? ActivityKind.work),
        'time': time,
      }),
      (final now?, final from?, null) => context.t(EmployeeTextKeys.homeProjectSince, args: {
        'kind': ActivityText.kind(context, now.kind),
        'time': '${from.hour.toString().padLeft(2, '0')}:${from.minute.toString().padLeft(2, '0')}',
      }),
      _ => null,
    };
    return Semantics(
      button: true,
      hint: context.t(ended == null ? EmployeeTextKeys.activitySwitchShort : EmployeeTextKeys.homeStartAgain),
      child: InkWell(
        onTap: onSwitch,
        borderRadius: BorderRadius.circular(12),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    project?.name ?? context.t(EmployeeTextKeys.activityNoProject),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: project == null
                        ? JitanMobileTextStyles.rowText.copyWith(color: JitanColors.inkMuted)
                        : JitanMobileTextStyles.rowTitle,
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JitanMobileTextStyles.detail,
                    ),
                ],
              ),
            ),
            if (ended == null) const PhoneRowIcon(Icons.swap_horiz) else const PhoneChevron(),
          ],
        ),
      ),
    );
  }
}
