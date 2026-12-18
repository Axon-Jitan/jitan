import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../flow/terminal_controller.dart';
import '../flow/terminal_view.dart';
import '../l10n/terminal_text_keys.dart';
import '../screens/check_out_or_project_screen.dart';
import '../screens/choose_project_screen.dart';
import '../screens/connect_screen.dart';
import '../screens/find_project_screen.dart';
import '../screens/message_screen.dart';
import '../screens/project_text.dart';
import '../screens/registered_screen.dart';
import '../screens/result_screen.dart';
import '../screens/scan_home_screen.dart';
import '../screens/visitor_arriving_screen.dart';
import '../screens/visitor_leaving_screen.dart';
import '../screens/visitor_welcome_screen.dart';
import '../widgets/camera_panel.dart';
import '../widgets/face_camera.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_page.dart';
import '../widgets/terminal_styles.dart';

/// Jitan Terminal: one screen at a time, chosen by [TerminalController].
class TerminalApp extends StatefulWidget {
  const TerminalApp({
    super.key,
    required this.controller,
    required this.languagesApi,
    required this.translations,
    required this.camera,
    required this.faceCamera,
    this.clock,
  });

  final TerminalController controller;
  final LanguagesApi languagesApi;
  final TranslationService translations;
  final QrCamera camera;

  /// A visitor's face photo (Figma `1757:63`).
  final FaceCamera faceCamera;
  final DateTime Function()? clock;

  @override
  State<TerminalApp> createState() => _TerminalAppState();
}

class _TerminalAppState extends State<TerminalApp> {
  Translations _text = Translations.english();
  Map<String, String> _languages = const {};

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    widget.controller.start();
    _loadLanguages();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  /// English needs nothing: a failure here only hides the menu.
  Future<void> _loadLanguages() async {
    try {
      final languages = await widget.languagesApi.listLanguages();
      if (mounted) setState(() => _languages = {for (final l in languages) l.code: l.name});
    } on ApiClientException {
      // Stays on English.
    }
  }

  Future<void> _language(String code) async {
    final text = await widget.translations.load(code);
    if (mounted) setState(() => _text = text);
  }

  @override
  Widget build(BuildContext context) => TranslationScope(
    translations: _text,
    child: MaterialApp(
      title: 'Jitan Terminal',
      debugShowCheckedModeBanner: false,
      theme: JitanTheme.light(),
      home: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => TerminalPage(
          place: _place(context),
          languages: _languages,
          languageCode: _text.languageCode,
          onLanguage: _language,
          dark: switch (widget.controller.view) {
            Registered() ||
            TabletReady() ||
            ProjectChanged() ||
            ProjectStopped() ||
            VisitorCheckedIn() ||
            VisitorCheckedOut() => true,
            _ => false,
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            // Every screen gets the whole room and places itself, as drawn:
            // a question or a list from the top, a message in the middle.
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, ?current],
            ),
            child: KeyedSubtree(key: ValueKey(widget.controller.view.runtimeType), child: _screen(context)),
          ),
        ),
      ),
    ),
  );

  String _place(BuildContext context) => widget.controller.terminal?.name ?? context.t(TerminalTextKeys.newTablet);

  /// Undo on a changed project (Figma `1824:137`): a mis-tap is put right
  /// without scanning again.
  Widget _undo(BuildContext context) => TerminalButton(
    kind: TerminalButtonKind.onDark,
    label: context.t(TerminalTextKeys.undo),
    onPressed: widget.controller.busy ? null : widget.controller.undoSwitch,
  );

  Widget _screen(BuildContext context) {
    final controller = widget.controller;
    return switch (controller.view) {
      Starting() => const SizedBox.shrink(),
      Connecting(:final problem) => ConnectScreen(camera: widget.camera, onRead: controller.scanned, problem: problem),
      TabletReady(:final terminal) => ResultScreen(
        returnsIn: TerminalController.readyFor,
        title: context.t(TerminalTextKeys.readyTitle),
        // Shared by every company (GAP-09): the tablet says only its name.
        detail: context.t(TerminalTextKeys.readyPlace, args: {'terminal': terminal.name}),
      ),
      ProjectChanged(:final result, :final undoFailed) => ResultScreen(
        returnsIn: controller.busy ? null : TerminalController.projectResultFor,
        label: context.t(TerminalTextKeys.nowWorkingOn),
        timeLabel: context.t(TerminalTextKeys.from),
        time: result.timeLocal,
        title: result.current?.project?.name ?? context.t(TerminalTextKeys.transport),
        detail: undoFailed
            ? context.t(TerminalTextKeys.chooseFailed)
            : switch (result.current?.project) {
                final project? => ProjectText.detail(context, project),
                null => null,
              },
        action: _undo(context),
      ),
      ProjectStopped(:final result, :final projectName, :final undoFailed) => ResultScreen(
        returnsIn: controller.busy ? null : TerminalController.projectResultFor,
        label: context.t(TerminalTextKeys.stoppedWorkingOn),
        timeLabel: context.t(TerminalTextKeys.stoppedAt),
        time: result.timeLocal,
        title: projectName,
        detail: context.t(undoFailed ? TerminalTextKeys.chooseFailed : TerminalTextKeys.stillCheckedIn),
        action: _undo(context),
      ),
      Scanning(:final unreadable) => ScanHomeScreen(
        camera: widget.camera,
        onRead: controller.scanned,
        unreadable: unreadable,
        canScan: controller.terminal?.canScan ?? true,
        clock: () => _now,
        onVisitor: controller.offersVisitors ? controller.visitor : null,
      ),
      // A touch stops the countdown, so there is time to tap Change.
      Registered(:final result, :final held) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => controller.hold(),
        child: RegisteredScreen(
          result: result,
          hour: _now.hour,
          onChange: controller.chooseProject,
          returnsIn: held
              ? null
              : result.outcome == TerminalScanOutcome.checkedIn
              ? TerminalController.checkedInFor
              : TerminalController.resultFor,
        ),
      ),
      CheckOutOrProject(:final result, :final scan) => CheckOutOrProjectScreen(
        result: result,
        scannedAt: scan.at,
        busy: controller.busy,
        onCheckOut: controller.checkOut,
        onProject: controller.chooseProject,
      ),
      ChoosingProject(:final result, :final failed) => ChooseProjectScreen(
        result: result,
        busy: controller.busy,
        failed: failed,
        onChoose: (kind, projectId) => controller.switchTo(kind, projectId: projectId),
        onKeep: controller.backToCamera,
        onOther: controller.anotherProject,
        onStop: controller.stopProject,
        returnsIn: TerminalController.choiceIdleFor,
      ),
      FindingProject(:final matches, :final failed) => FindProjectScreen(
        matches: matches,
        failed: failed,
        busy: controller.busy,
        onSearch: controller.searchProjects,
        onChoose: (kind, projectId) => controller.switchTo(kind, projectId: projectId),
        onBack: controller.backToChoices,
      ),
      SeeHr(:final outsideHours) => MessageScreen(
        title: context.t(TerminalTextKeys.seeHrTitle),
        text: context.t(outsideHours ? TerminalTextKeys.seeHrOutsideHours : TerminalTextKeys.seeHrText),
        below: [
          const SizedBox(height: 56),
          TerminalButton(kind: TerminalButtonKind.primary, label: context.t(TerminalTextKeys.back), onPressed: controller.backToCamera),
        ],
      ),
      VisitorWelcome() => VisitorWelcomeScreen(
        onArriving: controller.visitorArriving,
        onLeaving: controller.visitorLeaving,
        onBack: controller.backToCamera,
      ),
      VisitorArriving(:final problemField, :final failed) => VisitorArrivingScreen(
        busy: controller.busy,
        failed: failed,
        problemField: problemField,
        onTouched: controller.visitorTouched,
        onCheckIn: (details) => controller.visitorCheckIn(
          name: details.name,
          phone: details.phone,
          host: details.host,
          company: details.company,
          plate: details.plate,
          photo: details.photo,
        ),
        onBack: controller.visitorBack,
        faceCamera: widget.faceCamera,
      ),
      VisitorCheckedIn(:final visit) => ResultScreen(
        returnsIn: TerminalController.resultFor,
        label: context.t(TerminalTextKeys.checkedIn),
        time: visit.timeLocal,
        title: context.t(TerminalTextKeys.visitorWelcomeName, args: {'name': visit.firstName}),
        below: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              context.t(TerminalTextKeys.visitorYouVisit),
              style: TerminalStyles.hint.copyWith(color: JitanColors.surface.withValues(alpha: 0.65)),
            ),
            Text(
              visit.host,
              overflow: TextOverflow.ellipsis,
              style: TerminalStyles.resultProject.copyWith(color: JitanColors.surface),
            ),
          ],
        ),
      ),
      VisitorLeaving(:final matches, :final failed) => VisitorLeavingScreen(
        matches: matches,
        failed: failed,
        busy: controller.busy,
        onPhone: controller.visitorPhone,
        onCheckOut: controller.visitorCheckOut,
        onBack: controller.visitorBack,
      ),
      VisitorCheckedOut(:final visit) => ResultScreen(
        returnsIn: TerminalController.resultFor,
        label: context.t(TerminalTextKeys.checkedOut),
        time: visit.timeLocal,
        title: context.t(TerminalTextKeys.visitorGoodbyeName, args: {'name': visit.firstName}),
      ),
      NoConnection() => MessageScreen(
        title: context.t(TerminalTextKeys.noConnectionTitle),
        text: context.t(TerminalTextKeys.noConnectionScanText),
        below: [
          const SizedBox(height: 56),
          TerminalButton(kind: TerminalButtonKind.primary, label: context.t(TerminalTextKeys.tryAgain), onPressed: controller.backToCamera),
        ],
      ),
    };
  }
}
