import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../widgets/phone_widgets.dart';
import '../widgets/tablet_frame.dart';

/// The page Switch and its search share (Figma `1848:2`): the title, "Your
/// workday goes on.", the rows, and a red note at the bottom when a switch
/// wasn't saved. No button: a tap on a row is the action.
class SwitchPage extends StatelessWidget {
  const SwitchPage({super.key, required this.title, required this.children, this.failed = false});

  final String title;
  final List<Widget> children;
  final bool failed;

  /// "Recent", "Something else": 4 above its rows.
  static Widget label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: JitanMobileTextStyles.detail.copyWith(height: 16 / 13)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: JitanColors.warmWhite,
    appBar: phoneAppBar(context),
    body: SafeArea(
      child: TabletFrame(
        bar: null,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: JitanMobileTextStyles.pageTitle),
                  ),
                  const SizedBox(height: 8),
                  Text(context.t(EmployeeTextKeys.activitySwitchText), style: JitanMobileTextStyles.pageSubtitle),
                  const SizedBox(height: 24),
                  ...children,
                ],
              ),
            ),
            if (failed)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
                child: PhoneErrorNote(
                  title: context.t(EmployeeTextKeys.activitySwitchFailed),
                  message: context.t(EmployeeTextKeys.todayCheckConnection),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
