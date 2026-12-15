import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';

/// Which report the Reports page shows.
enum ReportView { employees, projects }

/// "Employees · Projects" as plain tabs, the first thing in the toolbar
/// (Figma `HR / Reports V3` `1710:298`, `1711:1123`).
class ReportViewSwitch extends StatelessWidget {
  const ReportViewSwitch({super.key, required this.value, required this.onChanged});

  final ReportView value;
  final ValueChanged<ReportView> onChanged;

  @override
  Widget build(BuildContext context) => JitanTextTabs<ReportView>(
    options: [
      (ReportView.employees, context.t(AdminTextKeys.reportViewEmployees)),
      (ReportView.projects, context.t(AdminTextKeys.reportViewProjects)),
    ],
    height: JitanDimensions.controlHeight,
    value: value,
    onChanged: onChanged,
  );
}
