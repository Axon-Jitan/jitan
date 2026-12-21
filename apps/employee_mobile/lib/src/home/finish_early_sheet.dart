import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';

/// "Finish work at 12:48?" (Figma `1903:79`, 2026-12-21): Finish tapped well
/// before the planned finish ([EarlyFinish]). A small sheet like Sign out:
/// the question, the planned finish and what is worked so far, the dark
/// Finish work button and "Keep working", which changes nothing. Resolves
/// to `true` when the employee confirmed.
Future<bool> askToFinishEarly(
  BuildContext context, {
  required String at,
  String? plannedFinish,
  String? worked,
}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: JitanColors.surface,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => _FinishEarlySheet(at: at, plannedFinish: plannedFinish, worked: worked),
    ) ??
    false;

class _FinishEarlySheet extends StatelessWidget {
  const _FinishEarlySheet({required this.at, this.plannedFinish, this.worked});

  final String at;
  final String? plannedFinish;
  final String? worked;

  @override
  Widget build(BuildContext context) {
    final lines = [
      switch (plannedFinish) {
        final time? => context.t(EmployeeTextKeys.homeFinishEarlyPlanned, args: {'time': time}),
        null => context.t(EmployeeTextKeys.homeFinishEarlyNothingPlanned),
      },
      if (worked case final time?) context.t(EmployeeTextKeys.homeFinishEarlyWorked, args: {'time': time}),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(color: JitanColors.sheetHandle, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              context.t(EmployeeTextKeys.homeFinishEarlyQuestion, args: {'time': at}),
              style: JitanMobileTextStyles.pageTitle.copyWith(fontSize: 22, height: 28 / 22, letterSpacing: -0.4),
            ),
            const SizedBox(height: 8),
            Text(lines.join('\n'), style: JitanMobileTextStyles.pageSubtitle),
            const SizedBox(height: 24),
            JitanMobileButton(
              label: context.t(EmployeeTextKeys.todayFinishWork),
              size: JitanMobileButtonSize.phone,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(foregroundColor: JitanColors.ink, minimumSize: const Size.fromHeight(46)),
              child: Text(
                context.t(EmployeeTextKeys.homeFinishEarlyKeepWorking),
                style: JitanMobileTextStyles.rowTitle.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
