import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../schedules/schedule_kind.dart';

/// "Remove the break of Blue collar?" (Figma `1547:393`): one plain question
/// before a group's work hours or break are removed; `true` to go ahead.
Future<bool> confirmScheduleRemove(BuildContext context, {required String groupName, required ScheduleKind kind}) async =>
    await showJitanModal<bool>(
      context,
      builder: (dialog) {
        final hours = kind == ScheduleKind.workHours;
        return JitanModal(
          width: 440,
          title: dialog.t(
            hours ? AdminTextKeys.scheduleRemoveHoursTitle : AdminTextKeys.scheduleRemoveBreakTitle,
            args: {'group': groupName},
          ),
          subtitle: dialog.t(hours ? AdminTextKeys.scheduleRemoveHoursText : AdminTextKeys.scheduleRemoveBreakText),
          actions: [
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 10,
              children: [
                JitanSecondaryButton(label: dialog.t(CommonTextKeys.cancel), onPressed: () => Navigator.of(dialog).pop(false)),
                JitanPrimaryButton(
                  label: dialog.t(hours ? AdminTextKeys.scheduleRemoveHours : AdminTextKeys.scheduleRemoveBreak),
                  color: JitanColors.errorStrong,
                  onPressed: () => Navigator.of(dialog).pop(true),
                ),
              ],
            ),
          ],
        );
      },
    ) ??
    false;
