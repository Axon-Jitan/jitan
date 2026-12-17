import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../dashboard/dashboard_text.dart';
import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import '../period/period_button.dart';
import 'visit_panel.dart';
import 'visitors_controller.dart';
import 'visitors_table.dart';

/// HR/Admin "Visitors" (Figma `1762:2`; inside now `1762:506`; a visit
/// `1758:252`): who is inside now, and every visit of a chosen period, the
/// Dashboard's period picker (`1762:82`). Visitors check in at a terminal
/// themselves, so nothing is added here; HR only checks out someone who left
/// without doing so. A visitor belongs to no company.
class VisitorsScreen extends StatefulWidget {
  const VisitorsScreen({super.key, required this.api, required this.store, this.today});

  final VisitorsApi api;

  /// Remembers the chosen period in this browser.
  final SessionStore store;

  /// `DateTime.now` when `null`.
  final DateTime Function()? today;

  @override
  State<VisitorsScreen> createState() => _VisitorsScreenState();
}

class _VisitorsScreenState extends State<VisitorsScreen> {
  late final _now = (widget.today ?? DateTime.now)();
  late final _controller = VisitorsController(widget.api, widget.store, today: _now)..load();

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

  bool get _oneDay => _controller.period.from == _controller.period.to;

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JitanPageHeader(
            title: context.t(AdminTextKeys.visitorsTitle),
            subtitle: _controller.state is VisitorsLoaded
                ? context.tPlural(AdminTextKeys.visitorsInsideCount, _controller.inside.length)
                : null,
          ),
          const SizedBox(height: 24),
          _toolbar(context),
          const SizedBox(height: 16),
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// One line (Figma `1762:2`): the tabs at the left, the search and the
  /// period at the right; "Inside now" has no period (`1762:506`). Narrower,
  /// the search and the period go under the tabs.
  Widget _toolbar(BuildContext context) {
    final all = _controller.tab == VisitorTab.allVisits;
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
        (VisitorTab.insideNow, context.t(AdminTextKeys.visitorsTabInside)),
        (VisitorTab.allVisits, context.t(AdminTextKeys.visitorsTabAll)),
      ],
      counts: _controller.state is VisitorsLoaded ? {VisitorTab.insideNow: _controller.inside.length} : null,
      countBadges: true,
      height: JitanDimensions.controlHeight,
      value: _controller.tab,
      onChanged: _controller.updateTab,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < _oneLineFrom) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Align(alignment: Alignment.centerLeft, child: tabs),
              search,
              if (all) _period(expanded: true),
            ],
          );
        }
        return Row(
          spacing: 12,
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: tabs),
            ),
            SizedBox(width: 260, child: search),
            if (all) _period(),
          ],
        );
      },
    );
  }

  Widget _period({bool expanded = false}) =>
      PeriodButton(period: _controller.period, today: _now, expanded: expanded, onChanged: _controller.updatePeriod);

  /// From this width the tabs, the search and the period fit on one line.
  static const _oneLineFrom = 900.0;

  Widget _content(BuildContext context) => switch (_controller.state) {
    VisitorsLoading() => JitanTableStateSliver(child: JitanLoadingState(label: context.t(AdminTextKeys.visitorsLoading))),
    VisitorsFailed() => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: GroupStateText(context.t(AdminTextKeys.visitorsLoadFailed), onRetry: _controller.load),
      ),
    ),
    VisitorsLoaded() => switch (_controller.visible) {
      [] => SliverToBoxAdapter(child: _nothingShown(context)),
      final visits => VisitorsTable(
        visits: visits,
        onOpen: _open,
        inside: _controller.tab == VisitorTab.insideNow,
        withDay: !_oneDay,
      ),
    },
  };

  /// Nothing to show, said for what HR chose: a search, nobody inside, or a
  /// period without visits (Figma `1762:362`).
  Widget _nothingShown(BuildContext context) {
    if (_controller.search.isNotEmpty) {
      return JitanNoResults(
        title: context.t(AdminTextKeys.visitorsNoMatchTitle),
        message: context.t(AdminTextKeys.visitorsNoMatchText),
      );
    }
    if (_controller.tab == VisitorTab.insideNow) {
      return JitanNoResults(
        title: context.t(AdminTextKeys.visitorsNoneHereTitle),
        message: context.t(AdminTextKeys.visitorsNoneHereText),
      );
    }
    final period = _controller.period;
    final title = _oneDay
        ? context.t(AdminTextKeys.visitorsNoneOnDay, args: {'day': DashboardText.longDate(context, period.from)})
        : context.t(AdminTextKeys.visitorsNoneInPeriod);
    return JitanNoResults(title: title, message: context.t(AdminTextKeys.visitorsNoneChooseAnother));
  }
}
