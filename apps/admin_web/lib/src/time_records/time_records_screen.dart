import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../customise/customise_panel.dart';
import '../groups/group_state_text.dart';
import '../l10n/admin_text_keys.dart';
import '../employees/import/platform/file_download.dart';
import '../reports/report_export.dart';
import '../reports/report_export_button.dart';
import '../reports/reports_layout.dart';
import 'time_record_column.dart';
import 'time_record_column_cells.dart';
import 'time_record_export.dart';
import 'time_correction_flow.dart';
import 'time_record_dialog.dart';
import 'time_record_text.dart';
import '../period/period_stepper.dart';
import 'time_record_status_filter.dart';
import 'time_records_controller.dart';
import 'time_records_days.dart';

/// HR/Admin "Time records" (Figma `HR / Time records V3 — page` `1709:2`):
/// every employee's days in a period, grouped by day, with the period at the
/// top right, what is shown as plain tabs, the search and the company, and a
/// day's panel (`1710:2`) and its corrections (`1711:2`, `1711:283`,
/// `1711:566`, `1711:842`). Customise chooses the columns, kept in this
/// browser (Figma `1807:2`).
class TimeRecordsScreen extends StatefulWidget {
  const TimeRecordsScreen({
    super.key,
    required this.api,
    required this.companiesApi,
    this.today,
    this.status,
    this.range,
    this.search,
    this.download = downloadFile,
    this.store,
  });

  final TimeRecordsApi api;
  final CompaniesApi companiesApi;

  /// "Today" for the period filter; the device's date when `null`.
  final DateTime Function()? today;

  /// Opened from the Dashboard: what to show at first.
  final TimeRecordStatusFilter? status;
  final ({DateTime from, DateTime to})? range;

  /// Opened from a person on the Dashboard: the search to start with.
  final String? search;

  /// Hands the exported file to the browser.
  final DownloadFile download;

  /// Where this browser keeps the chosen columns; only for this visit when
  /// `null`.
  final SessionStore? store;

  @override
  State<TimeRecordsScreen> createState() => _TimeRecordsScreenState();
}

class _TimeRecordsScreenState extends State<TimeRecordsScreen> {
  late final _controller = TimeRecordsController(
    widget.api,
    today: widget.today,
    status: widget.status,
    range: widget.range,
    search: widget.search ?? '',
  )..load();
  late final _search = TextEditingController(text: widget.search);
  List<CompanySummary>? _companies;
  late final _store = widget.store ?? MemorySessionStore();
  late var _columns = TimeRecordColumn.kept.read(_store);

  void _customise() => showJitanSidePanel<void>(
    context,
    builder: (_) => CustomisePanel<TimeRecordColumn>(
      title: context.t(AdminTextKeys.timeRecordsCustomiseTitle),
      note: context.t(AdminTextKeys.customiseColumnsNote),
      restoreLabel: context.t(AdminTextKeys.dashboardCustomiseRestore),
      doneLabel: context.t(AdminTextKeys.dashboardCustomiseDone),
      groups: TimeRecordColumnCells.groups(context),
      on: _columns,
      defaults: TimeRecordColumn.defaults,
      onChanged: (on) {
        TimeRecordColumn.kept.save(_store, on);
        setState(() => _columns = on);
      },
    ),
  );

  @override
  void initState() {
    super.initState();
    _loadCompanies();
  }

  Future<void> _loadCompanies() async {
    try {
      final companies = await widget.companiesApi.listCompanies();
      if (mounted) setState(() => _companies = companies);
    } on ApiClientException {
      // The company filter stays on "All companies"; the list still loads.
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => JitanListPage(
    top: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JitanPageHeader(
            title: context.t(AdminTextKeys.timeRecordsTitle),
            action: reportHeaderActions(
              _period(context),
              ReportExportButton(onExcel: () => _export(excel: true), onCsv: () => _export(excel: false), enabled: _controller.visibleDays.isNotEmpty),
              phone: MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint,
              customise: MediaQuery.sizeOf(context).width < customiseFrom
                  ? null
                  : customiseButton(context.t(AdminTextKeys.dashboardCustomise), _customise),
            ),
          ),
          const SizedBox(height: 24),
          _toolbar(context),
          const SizedBox(height: 16),
        ],
      ),
    ),
    list: [ListenableBuilder(listenable: _controller, builder: (context, _) => _content(context))],
  );

  /// The days on the page (period, company, search and tab) as a file, one
  /// row per employee per day, in the page's order and words (Figma
  /// `1709:2`, Export as on Reports).
  void _export({required bool excel}) {
    final titles = [
      for (final key in [
        AdminTextKeys.timeRecordsFileDate,
        AdminTextKeys.reportFileCode,
        AdminTextKeys.reportFileFirstName,
        AdminTextKeys.reportFileLastName,
        AdminTextKeys.timeRecordsFileCountedStart,
        AdminTextKeys.timeRecordsFileCountedFinish,
        AdminTextKeys.timeRecordsFileActualStart,
        AdminTextKeys.timeRecordsFileActualFinish,
        AdminTextKeys.timeRecordsColumnMethod,
        AdminTextKeys.timeRecordsColumnStatus,
        AdminTextKeys.timeRecordsFileReason,
      ])
        context.t(key),
    ];
    final rows = [
      for (final day in _controller.visibleDays)
        TimeRecordExport.row(
          day,
          status: TimeRecordText.statusLine(context, day),
          method: switch (day.start?.method ?? day.finish?.method) {
            final TimeRecordMethod method => TimeRecordText.method(context, method),
            null => '',
          },
        ),
    ];
    final (from, to) = _controller.dates;
    widget.download(
      TimeRecordExport.fileName(from, to, excel ? 'xlsx' : 'csv'),
      excel ? TimeRecordExport.excel(titles, rows) : TimeRecordExport.csv(titles, rows),
      excel ? ReportExport.excelType : ReportExport.csvType,
    );
  }

  /// The Dashboard's period picker (Figma "Time records V2 — period"),
  /// between ‹ and › (`1766:2`).
  Widget _period(BuildContext context) => PeriodStepper(
    period: _controller.period,
    today: _controller.today,
    onChanged: _controller.selectPeriod,
    expanded: MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint,
  );

  /// One line (Figma `1709:2`), as on Companies: at the left what is shown,
  /// plain tabs with the days to review counted and the rarer statuses
  /// behind More (`1711:1588`); at the right the search and the company.
  /// Narrower, the tabs go above the other two; on a phone all three stack.
  Widget _toolbar(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final phone = constraints.maxWidth < JitanDimensions.phoneBreakpoint;
      final search = JitanSearchField(
        clearTooltip: context.t(CommonTextKeys.searchClear),
        outlined: true,
        leadingIcon: true,
        height: JitanDimensions.controlHeight,
        controller: _search,
        hintText: context.t(AdminTextKeys.timeRecordsFilterEmployeeHint),
        onChanged: _controller.updateSearch,
      );
      final company = JitanFilterSelect<int?>(
        label: context.t(AdminTextKeys.timeRecordsFilterCompany),
        value: _controller.companyId,
        expanded: phone,
        alignEnd: !phone,
        options: [
          JitanSelectOption(value: null, label: context.t(AdminTextKeys.employeeFilterCompanyAll)),
          for (final c in _companies ?? const <CompanySummary>[]) JitanSelectOption(value: c.id, label: c.name),
        ],
        onChanged: _controller.selectCompany,
      );
      final tabs = JitanTextTabs<TimeRecordStatusFilter?>(
        options: [
          (null, context.t(AdminTextKeys.timeRecordsStatusAll)),
          (TimeRecordStatusFilter.toReview, context.t(AdminTextKeys.timeRecordsStatusToReview)),
          (TimeRecordStatusFilter.finished, context.t(AdminTextKeys.timeRecordsStatusFinished)),
        ],
        counts: {TimeRecordStatusFilter.toReview: _controller.toReviewCount},
        more: (
          label: context.t(AdminTextKeys.timeRecordsTabMore),
          options: [
            for (final (attendance, key) in [
              (DayAttendance.onTime, AdminTextKeys.timeRecordsAttendanceOnTime),
              (DayAttendance.late, AdminTextKeys.timeRecordsAttendanceLate),
              (DayAttendance.leftEarly, AdminTextKeys.timeRecordsAttendanceLeftEarly),
            ])
              (TimeRecordStatusFilter.attended(attendance), context.t(key)),
            for (final s in TimeRecordStatus.values) (TimeRecordStatusFilter.only(s), TimeRecordText.status(context, s)),
          ],
        ),
        height: JitanDimensions.controlHeight,
        value: _controller.status,
        onChanged: _controller.selectStatus,
      );
      if (phone) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [tabs, search, company]);
      }
      if (constraints.maxWidth < _oneLineFrom) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            tabs,
            Row(spacing: 12, children: [Expanded(child: search), company]),
          ],
        );
      }
      return Row(
        spacing: 12,
        children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: tabs)),
          SizedBox(width: 260, child: search),
          company,
        ],
      );
    },
  );

  /// From this width the tabs, the search and the company fit on one line.
  static const _oneLineFrom = 900.0;

  Widget _content(BuildContext context) => switch (_controller.state) {
    TimeRecordsLoading() => _line(GroupStateText(context.t(AdminTextKeys.timeRecordsLoading))),
    TimeRecordsFailed() => _line(GroupStateText(context.t(AdminTextKeys.timeRecordsLoadFailed), onRetry: _controller.load)),
    TimeRecordsLoaded() when _controller.loadedCount == 0 && !_controller.isFiltered => SliverToBoxAdapter(
      child: JitanNoResults(
        title: context.t(AdminTextKeys.timeRecordsEmptyTitle),
        message: context.t(AdminTextKeys.timeRecordsEmptyMessage),
      ),
    ),
    TimeRecordsLoaded() => switch (_controller.visibleDays) {
      [] => SliverToBoxAdapter(
        child: JitanNoResults(
          title: context.t(AdminTextKeys.timeRecordsNoMatchTitle),
          message: context.t(AdminTextKeys.timeRecordsNoMatchMessage),
        ),
      ),
      final days => TimeRecordsDays(
        days: days,
        today: _controller.today,
        foldNotStarted: _controller.status == null && _search.text.trim().isEmpty,
        columns: TimeRecordColumn.kept.ordered(_columns),
        companies: {for (final c in _companies ?? const <CompanySummary>[]) c.id: c.name},
        actionOf: (day) => _companyOf(day) == null ? null : TimeCorrectionStep.forRow(day),
        onOpen: _open,
      ),
    },
  };

  static Widget _line(Widget child) => SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 4), child: child));

  /// The company a correction of [day] is made in: the filter's, else the
  /// employee's first. The server checks the right there (§28a.5).
  int? _companyOf(TimeRecordDay day) {
    final filter = _controller.companyId;
    return filter != null && day.companyIds.contains(filter) ? filter : day.companyIds.firstOrNull;
  }

  /// A row: straight to Fix or Review when there is one, else the day.
  Future<void> _open(TimeRecordDay day) async {
    final mayCorrect = _companyOf(day) != null;
    final step = (mayCorrect ? TimeCorrectionStep.forRow(day) : null) ??
        await showTimeRecordDialog(context, day: day, mayCorrect: mayCorrect);
    if (step != null && mounted) await _correct(day, step);
  }

  Future<void> _correct(TimeRecordDay day, TimeCorrectionStep step) async {
    final companyId = _companyOf(day);
    if (companyId == null) return;
    final saved = await showTimeCorrection(context, api: widget.api, day: day, companyId: companyId, step: step);
    if (saved && mounted) await _controller.load();
  }
}
