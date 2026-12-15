import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../../common/api_failure_text.dart';
import '../../l10n/admin_text_keys.dart';
import '../../schedules/schedule_summary_text.dart';
import 'manage_assignments_controller.dart';
import 'remove_assignment_dialog.dart';

/// Opens "Companies, groups and access" for [employee]; returns `true` when
/// something was saved. With [schedulesApi], each group shows its hours.
Future<bool> showManageAssignmentsDialog(
  BuildContext context, {
  required EmployeeAssignmentsApi api,
  required EmployeeDetails employee,
  SchedulesApi? schedulesApi,
}) async =>
    await showJitanSidePanel<bool>(
      context,
      builder: (_) => ManageAssignmentsDialog(api: api, employee: employee, schedulesApi: schedulesApi),
    ) ??
    false;

/// Figma "Companies, groups and access" (`1690:2` what they have,
/// `1690:232` adding; language `1537:372`, access `1537:556`): the
/// employee's name and four tabs like the rest of the app. Every tab keeps
/// the same height. HR and Admin use the same panel.
///
/// Companies and Groups say first what the employee has, each taken out
/// from its own row after a question (where the server allows it,
/// [AssignmentOption.isRemovable]); "Add a company" then brings out the
/// rest with a search, ticked there and added on Save. Language and Access
/// are a choice from a short list: a language replaces the one chosen; an
/// access role is added on Save, and the current ones stay until IT
/// confirms removal (CLARIFY-09).
class ManageAssignmentsDialog extends StatefulWidget {
  const ManageAssignmentsDialog({super.key, required this.api, required this.employee, this.schedulesApi});

  final EmployeeAssignmentsApi api;
  final EmployeeDetails employee;
  final SchedulesApi? schedulesApi;

  @override
  State<ManageAssignmentsDialog> createState() => _ManageAssignmentsDialogState();
}

class _ManageAssignmentsDialogState extends State<ManageAssignmentsDialog> {
  late final _controller = ManageAssignmentsController(
    api: widget.api,
    companyId: widget.employee.companyId,
    userId: widget.employee.id,
  );
  var _tab = 0;

  /// The tabs where "Add a …" was opened, and what is searched in each.
  final _adding = <AssignmentKind>{};
  final _queries = <AssignmentKind, String>{};

  /// The company or group under the pointer.
  (AssignmentKind, int)? _hovered;

  static bool _isMembership(AssignmentKind kind) => kind == AssignmentKind.companies || kind == AssignmentKind.groups;

  String get _firstName {
    final e = widget.employee;
    return e.firstName ?? e.code;
  }

  /// Each group's hours, by group id, once known.
  Map<int, String> _hours = const {};

  static const _rowHeight = 50.0;

  /// The list's height: the same on every tab, so the panel keeps one size,
  /// and whole rows, so a long list ends on a line. It uses what the window
  /// leaves under the name, the tabs and the bottom row (5 to 12 rows).
  static double _listHeight(BuildContext context) =>
      ((MediaQuery.sizeOf(context).height - 340) ~/ _rowHeight).clamp(5, 12) * _rowHeight;

  @override
  void initState() {
    super.initState();
    _loadHours();
  }

  Future<void> _loadHours() async {
    final api = widget.schedulesApi;
    if (api == null) return;
    try {
      final schedules = await api.groupSchedules();
      if (!mounted) return;
      final t = TranslationScope.of(context);
      setState(
        () => _hours = {
          for (final s in schedules)
            if (s.status == GroupScheduleStatus.configured && s.variants.length == 1)
              s.group.id: workHoursDaysSummary(t, s.variants.single),
        },
      );
    } on ApiClientException {
      // Only the hours beside the groups depend on it.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);
    if (await _controller.save()) navigator.pop(true);
  }

  String _tabLabel(BuildContext context, AssignmentKind kind) => switch (kind) {
    AssignmentKind.companies => context.t(AdminTextKeys.assignmentsTabCompanies),
    AssignmentKind.groups => context.t(AdminTextKeys.assignmentsTabGroups),
    AssignmentKind.language => context.t(AdminTextKeys.assignmentsTabLanguage),
    AssignmentKind.credentialGroups => context.t(AdminTextKeys.assignmentsTabAccess),
  };

  String _note(BuildContext context, AssignmentKind kind, String name) => context.t(
    kind == AssignmentKind.language ? AdminTextKeys.assignmentsLanguageNote : AdminTextKeys.assignmentsAccessNote,
    args: {'name': name},
  );

  /// What Save will do, said exactly when it only adds companies or groups.
  String _saveLabel(BuildContext context) {
    final changed = [
      for (final t in _controller.tabs)
        if (t.pending.isNotEmpty) t,
    ];
    if (changed.length == 1 && _isMembership(changed.single.kind)) {
      return context.tPlural(
        changed.single.kind == AssignmentKind.companies
            ? AdminTextKeys.assignmentsAddCompanies
            : AdminTextKeys.assignmentsAddGroups,
        changed.single.pending.length,
      );
    }
    return context.t(AdminTextKeys.assignmentsSave);
  }

  @override
  Widget build(BuildContext context) {
    final employee = widget.employee;
    final fullName = [employee.firstName, employee.lastName].whereType<String>().join(' ');
    final name = employee.firstName ?? (fullName.isEmpty ? employee.code : fullName);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final tab = _controller.tabs[_tab];
        final failure = _controller.saveFailure;
        return JitanSidePanel(
          onClose: () => Navigator.of(context).pop(),
          leading: JitanInitials.person([employee.firstName, employee.lastName], fallback: employee.code, size: 44),
          title: fullName.isEmpty ? employee.code : fullName,
          subtitle: context.t(AdminTextKeys.assignmentsTitle),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Plain words, as on the lists (Figma `1689:2`).
              Align(
                alignment: Alignment.centerLeft,
                child: JitanTextTabs<int>(
                  options: [for (final (i, t) in _controller.tabs.indexed) (i, _tabLabel(context, t.kind))],
                  value: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
              const SizedBox(height: 16),
              // One height on every tab, with or without the line above the list.
              SizedBox(
                key: const ValueKey('assignments.list'),
                height: _listHeight(context) + 28,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_isMembership(tab.kind)) ...[
                      Text(
                        _note(context, tab.kind, name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JitanTextStyles.tableCell.copyWith(color: JitanColors.inkMuted),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Expanded(child: _list(context, tab)),
                  ],
                ),
              ),
              if (failure != null) ...[
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final keys = failureTextKeysFor(failure);
                    return JitanInlineError(title: context.t(keys.title), message: context.t(keys.message));
                  },
                ),
              ],
            ],
          ),
          // A thin line above the bottom row.
          footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
          actions: [
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 10,
              children: [
                JitanSecondaryButton(
                  label: context.t(CommonTextKeys.cancel),
                  onPressed: _controller.saving ? null : () => Navigator.of(context).pop(false),
                ),
                JitanPrimaryButton(
                  label: _saveLabel(context),
                  busy: _controller.saving,
                  onPressed: _controller.hasChanges ? _save : null,
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// One tab's list: loading, a failure with retry, or its options.
  Widget _list(BuildContext context, AssignmentTab tab) {
    final failure = tab.loadFailure;
    if (failure != null) {
      final keys = failureTextKeysFor(failure);
      return JitanErrorState(
        title: context.t(keys.title),
        message: context.t(keys.message),
        retryLabel: context.t(CommonTextKeys.retry),
        onRetry: () => _controller.retry(tab),
      );
    }
    final options = tab.options;
    if (options == null) return JitanLoadingState(label: context.t(AdminTextKeys.assignmentsLoading));
    if (_isMembership(tab.kind)) return _memberships(context, tab, options);
    final shown = options;
    // No box: the rows stand on thin lines in the panel, so a short list
    // leaves the panel's own white under it, not an empty container.
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: shown.length,
      itemBuilder: (context, i) => _row(context, tab, shown[i]),
    );
  }

  static const _line = BoxDecoration(
    border: Border(bottom: BorderSide(color: JitanColors.inputBorder)),
  );
  static final _quiet = JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted);

  /// Companies and Groups: what the employee has, then "Add a …", which
  /// brings out the rest with a search.
  Widget _memberships(BuildContext context, AssignmentTab tab, List<AssignmentOption> options) {
    final companies = tab.kind == AssignmentKind.companies;
    final assigned = [
      for (final o in options)
        if (o.isAssigned) o,
    ];
    final open = [
      for (final o in options)
        if (!o.isAssigned && tab.canToggle(o)) o,
    ];
    final adding = _adding.contains(tab.kind) || tab.pending.isNotEmpty;
    final query = (_queries[tab.kind] ?? '').toLowerCase();
    final found = [
      for (final o in open)
        if (query.isEmpty || o.name.toLowerCase().contains(query)) o,
    ];
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 28,
          child: Row(
            spacing: 6,
            children: [
              Text(
                context.t(
                  companies ? AdminTextKeys.assignmentsCompaniesHeading : AdminTextKeys.assignmentsGroupsHeading,
                ),
                style: _quiet.copyWith(fontWeight: FontWeight.w500),
              ),
              if (assigned.isNotEmpty)
                Text('${assigned.length}', style: _quiet.copyWith(color: JitanColors.disabledText)),
            ],
          ),
        ),
        // A company always remains, so only groups can be none.
        if (assigned.isEmpty && !companies)
          Container(
            height: _rowHeight,
            decoration: _line,
            alignment: Alignment.centerLeft,
            child: Text(
              context.t(AdminTextKeys.assignmentsGroupsNone),
              style: JitanTextStyles.tableCell.copyWith(color: JitanColors.disabledText),
            ),
          ),
        for (final option in assigned) _assigned(context, tab, option),
        if (!adding && open.isNotEmpty)
          Semantics(
            button: true,
            child: InkWell(
              onTap: () => setState(() => _adding.add(tab.kind)),
              child: SizedBox(
                height: _rowHeight,
                child: Row(
                  spacing: 8,
                  children: [
                    const Icon(Icons.add, size: 16, color: JitanColors.ink),
                    Text(
                      context.t(companies ? AdminTextKeys.employeeAddCompanyAdd : AdminTextKeys.assignmentsGroupsAdd),
                      style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (adding) ...[
          const SizedBox(height: 20),
          JitanSearchField(
            // One per tab: what was typed belongs to that tab.
            key: ValueKey(tab.kind),
            clearTooltip: context.t(CommonTextKeys.searchClear),
            outlined: true,
            leadingIcon: true,
            height: JitanDimensions.controlHeight,
            hintText: context.t(companies ? AdminTextKeys.companySearch : AdminTextKeys.groupsSearch),
            onChanged: (text) => setState(() => _queries[tab.kind] = text.trim()),
          ),
          const SizedBox(height: 6),
          for (final option in found) _option(context, tab, option),
          if (found.isEmpty)
            SizedBox(
              height: _rowHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.t(companies ? AdminTextKeys.companyNoMatchTitle : AdminTextKeys.groupsNoMatchTitle),
                  style: JitanTextStyles.tableCell.copyWith(color: JitanColors.disabledText),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// What a company or group says after its name: a group's hours, or that
  /// a company is inactive.
  String? _noteOf(BuildContext context, AssignmentTab tab, AssignmentOption option) => switch (tab.kind) {
    AssignmentKind.groups => _hours[option.id],
    AssignmentKind.companies when !option.isActive => context.t(CommonTextKeys.statusInactive),
    _ => null,
  };

  /// One the employee has. Under the pointer (always on a touch screen) it
  /// offers Take out, where the server allows it.
  Widget _assigned(BuildContext context, AssignmentTab tab, AssignmentOption option) {
    final id = (tab.kind, option.id);
    final touch = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final note = _noteOf(context, tab, option);
    final busy = _controller.saving || _controller.removing;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = id),
      onExit: (_) => setState(() => _hovered = _hovered == id ? null : _hovered),
      child: Container(
        height: _rowHeight,
        decoration: _line,
        child: Row(
          children: [
            JitanInitials(JitanInitials.lettersOf(option.name), faded: !option.isActive),
            const SizedBox(width: 12),
            // The name and its note take the row; Take out stays at the right.
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      option.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: JitanTextStyles.tableCell.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                  if (note != null) ...[
                    const SizedBox(width: 10),
                    Text(note, style: _quiet.copyWith(color: JitanColors.disabledText)),
                  ],
                ],
              ),
            ),
            if (option.isRemovable && (touch || _hovered == id))
              TextButton(
                onPressed: busy
                    ? null
                    : () => showRemoveAssignmentDialog(
                        context,
                        controller: _controller,
                        tab: tab,
                        option: option,
                        name: _firstName,
                      ),
                style: TextButton.styleFrom(
                  foregroundColor: JitanColors.errorStrong,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  context.t(AdminTextKeys.removeAssignmentConfirm),
                  style: _quiet.copyWith(fontWeight: FontWeight.w500, color: JitanColors.errorStrong),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// One that can be added: ticked here, added on Save.
  Widget _option(BuildContext context, AssignmentTab tab, AssignmentOption option) {
    final ticked = tab.pending.contains(option.id);
    final note = _noteOf(context, tab, option);
    return Semantics(
      button: true,
      checked: ticked,
      child: InkWell(
        onTap: _controller.saving ? null : () => _controller.toggle(tab, option),
        child: Container(
          height: 46,
          decoration: _line,
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: ticked ? JitanColors.ink : JitanColors.surface,
                  borderRadius: BorderRadius.circular(5),
                  border: ticked ? null : Border.all(color: JitanColors.inputBorder, width: 1.5),
                ),
                child: ticked ? const Icon(Icons.check, size: 13, color: JitanColors.surface) : null,
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  option.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCell.copyWith(fontWeight: ticked ? FontWeight.w500 : FontWeight.w400),
                ),
              ),
              if (note != null) ...[
                const SizedBox(width: 10),
                Text(note, style: _quiet.copyWith(color: JitanColors.disabledText)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// A language or an access role: a plain list with a check on the chosen one.
  Widget _row(BuildContext context, AssignmentTab tab, AssignmentOption option) {
    final selected = tab.isSelected(option);
    final onTap = switch (tab.kind) {
      AssignmentKind.language || AssignmentKind.credentialGroups =>
        tab.canToggle(option) && !_controller.saving
            ? () => tab.kind == AssignmentKind.language
                  ? _controller.toggle(tab, option)
                  : _controller.choose(tab, option.id)
            : null,
      _ => null,
    };
    final locked = onTap == null && !selected;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: _rowHeight,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: JitanColors.inputBorder)),
          ),
          child: Row(
            spacing: 10,
            children: [
              // The name on the left; the check at the far right.
              Expanded(
                child: Text(
                  option.name,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCell.copyWith(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                    color: locked ? JitanColors.disabledText : JitanColors.ink,
                  ),
                ),
              ),
              if (selected) const Icon(Icons.check, size: 18, color: JitanColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}
