import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import 'visit_panel.dart';
import 'visitors_controller.dart';
import 'visitors_table.dart';

/// HR/Admin "Visitors" (Figma `1758:2`, a visit `1758:252`): who is inside,
/// who came today and who came earlier. Visitors check in at an office
/// terminal themselves, so nothing is added here; HR only checks out someone
/// who left without doing so. A visitor belongs to no company.
class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({super.key, required this.api});

  final VisitorsApi api;

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends State<VisitorsScreen> {
  late final _controller = VisitorsController(widget.api)..load();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(Visit visit) async {
    final checkOut = await showVisitPanel(context, visit: visit, api: widget.api, removePhoto: _controller.removePhoto);
    if (!checkOut || !mounted) return;
    // The toast follows the server's answer, never before it.
    try {
      final left = await _controller.checkOut(visit);
      if (mounted) showJitanToast(context, context.t(AdminTextKeys.visitorsCheckedOut, args: {'visitor': left.name}));
    } on ApiClientException {
      if (mounted) showJitanToast(context, context.t(AdminTextKeys.visitorsCheckOutFailed), failed: true);
      await _controller.load();
    }
  }

  bool get _hasRecords => _controller.all.isNotEmpty;

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JitanPageHeader(
            title: context.t(AdminTextKeys.visitorsTitle),
            subtitle: _hasRecords ? null : context.t(AdminTextKeys.visitorsSubtitle),
          ),
          if (_hasRecords) ...[const SizedBox(height: 24), _toolbar(context), const SizedBox(height: 16)],
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// One line (Figma `1758:2`): the tabs with their counts at the left, the
  /// search at the right. Narrower, the search goes under the tabs.
  Widget _toolbar(BuildContext context) {
    final search = JitanSearchField(
      clearTooltip: context.t(CommonTextKeys.searchClear),
      outlined: true,
      leadingIcon: true,
      height: JitanDimensions.controlHeight,
      hintText: context.t(AdminTextKeys.visitorsSearch),
      onChanged: _controller.updateSearch,
    );
    final tabs = JitanTextTabs<VisitorTab>(
      options: [
        (VisitorTab.hereNow, context.t(AdminTextKeys.visitorsHereNow)),
        (VisitorTab.today, context.t(AdminTextKeys.visitorsTabToday)),
        (VisitorTab.earlier, context.t(AdminTextKeys.visitorsTabEarlier)),
      ],
      counts: {for (final tab in VisitorTab.values) tab: _controller.count(tab)},
      height: JitanDimensions.controlHeight,
      value: _controller.tab,
      onChanged: _controller.updateTab,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _oneLineFrom) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [tabs, search]);
        }
        return Row(
          spacing: 12,
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: tabs),
            ),
            SizedBox(width: 260, child: search),
          ],
        );
      },
    );
  }

  /// From this width the tabs and the search fit on one line.
  static const _oneLineFrom = 720.0;

  Widget _content(BuildContext context) => switch (_controller.state) {
    VisitorsLoading() => JitanTableStateSliver(child: JitanLoadingState(label: context.t(AdminTextKeys.visitorsLoading))),
    VisitorsFailed() => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: GroupStateText(context.t(AdminTextKeys.visitorsLoadFailed), onRetry: _controller.load),
      ),
    ),
    VisitorsLoaded(visits: []) => SliverToBoxAdapter(
      child: JitanEmptyPage(
        title: context.t(AdminTextKeys.visitorsEmptyTitle),
        message: context.t(AdminTextKeys.visitorsEmptyText),
      ),
    ),
    VisitorsLoaded() => switch (_controller.visible) {
      [] => SliverToBoxAdapter(child: _nothingShown(context)),
      final visits => VisitorsTable(visits: visits, onOpen: _open),
    },
  };

  /// Nothing to show, said for what HR chose: a search or a tab.
  Widget _nothingShown(BuildContext context) {
    final (title, message) = switch ((_controller.search, _controller.tab)) {
      ('', VisitorTab.hereNow) => (AdminTextKeys.visitorsNoneHereTitle, AdminTextKeys.visitorsNoneHereText),
      ('', VisitorTab.today) => (AdminTextKeys.visitorsNoneTodayTitle, AdminTextKeys.visitorsNoneTodayText),
      ('', VisitorTab.earlier) => (AdminTextKeys.visitorsNoneEarlierTitle, AdminTextKeys.visitorsNoneEarlierText),
      _ => (AdminTextKeys.visitorsNoMatchTitle, AdminTextKeys.visitorsNoMatchText),
    };
    return JitanNoResults(title: context.t(title), message: context.t(message));
  }
}
