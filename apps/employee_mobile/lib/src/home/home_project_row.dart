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
class HomeProjectRow extends StatelessWidget {
  const HomeProjectRow({super.key, required this.activity, required this.onSwitch});

  final CurrentActivity? activity;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final current = activity;
    final project = current?.project;
    final since = current?.since.toLocal();
    return Semantics(
      button: true,
      hint: context.t(EmployeeTextKeys.activitySwitchShort),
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
                  if (current != null && project != null && since != null)
                    Text(
                      context.t(EmployeeTextKeys.homeProjectSince, args: {
                        'kind': ActivityText.kind(context, current.kind),
                        'time': '${since.hour.toString().padLeft(2, '0')}:${since.minute.toString().padLeft(2, '0')}',
                      }),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JitanMobileTextStyles.detail,
                    ),
                ],
              ),
            ),
            const PhoneRowIcon(Icons.swap_horiz),
          ],
        ),
      ),
    );
  }
}
