import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'group_member_hours.dart';

/// "Employees" in a group's panel (Figma `HR / Groups V5 — a group in the
/// panel, Employees` `1740:2`): a search and Add employees on one line, then
/// one calm line per member with their company and, only for the exceptions,
/// what to know about their hours; Remove shows while a line is hovered. On
/// a phone each member is a small block, with Remove always there.
class GroupMembersList extends StatefulWidget {
  const GroupMembersList({
    super.key,
    required this.groupId,
    required this.members,
    required this.groupHasHours,
    required this.onAdd,
    required this.onRemove,
    required this.onChoose,
  });

  final int groupId;
  final List<GroupMember> members;
  final bool groupHasHours;

  /// `null` while the group is inactive: no Add employees and no Remove.
  final VoidCallback? onAdd;
  final ValueChanged<GroupMember> onRemove;

  /// "Choose their hours": where this member's hours come from.
  final ValueChanged<GroupMember> onChoose;

  @override
  State<GroupMembersList> createState() => _GroupMembersListState();
}

class _GroupMembersListState extends State<GroupMembersList> {
  final _search = TextEditingController();
  String _term = '';

  /// Proportional to Figma (160 / 96 / 140 / 64).
  static const _flex = [172, 108, 152, 64];

  bool get _active => widget.onAdd != null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<GroupMember> get _visible {
    final term = _term.trim().toLowerCase();
    if (term.isEmpty) return widget.members;
    return [
      for (final m in widget.members)
        if (m.displayName.toLowerCase().contains(term) || m.code.toLowerCase().contains(term)) m,
    ];
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 440;
      final visible = _visible;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _top(context, wide),
          const SizedBox(height: 8),
          if (widget.members.isEmpty)
            _note(context.t(_active ? AdminTextKeys.groupDetailEmployeesNoneText : AdminTextKeys.groupDetailEmployeesNone))
          else if (visible.isEmpty)
            _note(context.t(AdminTextKeys.groupDetailNoMatch)),
          for (final (i, member) in visible.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: JitanColors.cardBorder),
            _MemberRow(
              wide: wide,
              onRemove: _active ? () => widget.onRemove(member) : null,
              removeLabel: context.t(AdminTextKeys.groupDetailRemove),
              cells: _cells(context, member, wide),
            ),
          ],
        ],
      );
    },
  );

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(text, style: JitanTextStyles.stateMessage.copyWith(fontSize: 14)),
  );

  /// The search and Add employees, on one line; on a phone one above the other.
  Widget _top(BuildContext context, bool wide) {
    final searchable = widget.members.length > 1;
    final search = JitanSearchField(
      controller: _search,
      outlined: true,
      hintText: context.t(AdminTextKeys.groupDetailSearch),
      clearTooltip: context.t(CommonTextKeys.searchClear),
      onChanged: (text) => setState(() => _term = text),
    );
    final add = _active
        ? JitanSecondaryButton(label: context.t(AdminTextKeys.groupDetailAddEmployees), onPressed: widget.onAdd)
        : null;
    if (wide) {
      return Row(
        spacing: 10,
        children: [
          Expanded(child: searchable ? search : const SizedBox()),
          ?add,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (searchable) search,
        if (add != null) Align(alignment: Alignment.centerLeft, child: add),
      ],
    );
  }

  Widget _hours(GroupMember member) {
    final hours = GroupMemberHours.of(member, widget.groupId, groupHasHours: widget.groupHasHours);
    final text = GroupMemberHoursText(member: member, hours: hours);
    if (hours != GroupMemberHours.needsChoice || !_active) return text;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: () => widget.onChoose(member), child: text),
    );
  }

  Widget _name(GroupMember member) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(member.displayName.isEmpty ? member.code : member.displayName, style: JitanTextStyles.tableCellStrong, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 2),
      Text(member.code, style: JitanTextStyles.stateMessage.copyWith(fontSize: 12)),
    ],
  );

  /// The line's cells (wide), or its block (narrow), without Remove.
  List<Widget> _cells(BuildContext context, GroupMember member, bool wide) {
    final hours = GroupMemberHours.of(member, widget.groupId, groupHasHours: widget.groupHasHours);
    final said = hours == GroupMemberHours.needsChoice || hours == GroupMemberHours.otherGroup;
    if (!wide) {
      final detail = member.companies.join(', ');
      return [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _name(member),
            if (detail.isNotEmpty) ...[const SizedBox(height: 4), Text(detail, style: JitanTextStyles.stateMessage.copyWith(fontSize: 12))],
            if (said) ...[const SizedBox(height: 6), _hours(member)],
          ],
        ),
      ];
    }
    return [
      Expanded(flex: _flex[0], child: Padding(padding: const EdgeInsets.only(right: 12), child: _name(member))),
      Expanded(
        flex: _flex[1],
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Text(member.companies.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: JitanTextStyles.tableCell),
        ),
      ),
      Expanded(flex: _flex[2], child: Align(alignment: Alignment.centerLeft, child: _hours(member))),
    ];
  }
}

/// One member: Remove while hovered (wide), or a block with Remove always
/// there (narrow, where there is no hover).
class _MemberRow extends StatefulWidget {
  const _MemberRow({required this.wide, required this.onRemove, required this.removeLabel, required this.cells});

  final bool wide;
  final VoidCallback? onRemove;
  final String removeLabel;
  final List<Widget> cells;

  @override
  State<_MemberRow> createState() => _MemberRowState();
}

class _MemberRowState extends State<_MemberRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final remove = widget.onRemove;
    final showRemove = remove != null && (!widget.wide || _hovered);
    final link = TextButton(
      onPressed: remove,
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 32)),
      child: Text(widget.removeLabel, style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 13, color: JitanColors.errorStrong)),
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 55),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              if (widget.wide) ...widget.cells else Expanded(child: widget.cells.single),
              if (widget.wide)
                Expanded(
                  flex: _GroupMembersListState._flex[3],
                  // Kept in place while hidden, so lines don't shift on hover.
                  child: Align(alignment: Alignment.centerRight, child: Visibility.maintain(visible: showRemove, child: link)),
                )
              else if (showRemove)
                link,
            ],
          ),
        ),
      ),
    );
  }
}
