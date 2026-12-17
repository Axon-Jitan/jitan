import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/face_camera.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_field.dart';
import '../widgets/terminal_styles.dart';

/// What a visitor typed, and their photo unless they skipped it, sent when
/// they check in.
typedef VisitorDetails = ({String name, String phone, String host, String company, String plate, Uint8List? photo});

/// Figma `1757:29`, `1757:47` and `1757:63`: who the visitor is, who they
/// came for, then a photo for reception, which they may skip. The two typing
/// steps have the same size, so the fields stay above the tablet's keyboard.
/// What was typed and the photo are kept only while this screen is up. The
/// server checks everything again; [problemField] is the field it refused.
class VisitorArrivingScreen extends StatefulWidget {
  const VisitorArrivingScreen({
    super.key,
    required this.busy,
    required this.failed,
    required this.problemField,
    required this.onTouched,
    required this.onCheckIn,
    required this.onBack,
    required this.faceCamera,
  });

  final bool busy;
  final bool failed;
  final String? problemField;

  /// Someone is still typing: the screen stays.
  final VoidCallback onTouched;
  final ValueChanged<VisitorDetails> onCheckIn;
  final VoidCallback onBack;
  final FaceCamera faceCamera;

  @override
  State<VisitorArrivingScreen> createState() => _VisitorArrivingScreenState();
}

class _VisitorArrivingScreenState extends State<VisitorArrivingScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _company = TextEditingController();
  final _host = TextEditingController();
  final _plate = TextEditingController();

  final _shutter = FaceShutter();

  /// 0: who are you; 1: who are you visiting; 2: a photo.
  int _step = 0;

  static const _steps = 3;

  /// The camera is taking the photo.
  bool _taking = false;

  /// The photo couldn't be taken, or the server refused it.
  bool _photoFailed = false;

  /// The fields to mark, once Continue or Check in was pressed on them.
  Set<String> _problems = const {};

  static const _firstStep = {
    VisitCheckInRequest.fieldName,
    VisitCheckInRequest.fieldPhone,
    VisitCheckInRequest.fieldCompany,
  };

  @override
  void didUpdateWidget(VisitorArrivingScreen old) {
    super.didUpdateWidget(old);
    final refused = widget.problemField;
    if (refused != null && refused != old.problemField) {
      _problems = {refused};
      _photoFailed = refused == VisitCheckInRequest.fieldPhoto;
      _step = _firstStep.contains(refused) ? 0 : (_photoFailed ? 2 : 1);
    }
  }

  @override
  void dispose() {
    for (final field in [_name, _phone, _company, _host, _plate]) {
      field.dispose();
    }
    super.dispose();
  }

  Set<String> _check(int step) => {
    if (step == 0 && _name.text.trim().isEmpty) VisitCheckInRequest.fieldName,
    if (step == 0 && !VisitRules.isPhone(_phone.text.trim())) VisitCheckInRequest.fieldPhone,
    if (step == 1 && _host.text.trim().isEmpty) VisitCheckInRequest.fieldHost,
  };

  void _next() {
    widget.onTouched();
    final problems = _check(_step);
    if (problems.isNotEmpty) return setState(() => _problems = problems);
    setState(() {
      _step += 1;
      _problems = const {};
      _photoFailed = false;
    });
  }

  void _checkIn(Uint8List? photo) {
    setState(() => _problems = const {});
    widget.onCheckIn((
      name: _name.text,
      phone: _phone.text,
      host: _host.text,
      company: _company.text,
      plate: _plate.text,
      photo: photo,
    ));
  }

  Future<void> _takePhoto() async {
    widget.onTouched();
    setState(() => _taking = true);
    final photo = await _shutter.take();
    if (!mounted) return;
    final usable = photo != null && VisitRules.isPhoto(photo);
    setState(() {
      _taking = false;
      _photoFailed = !usable;
    });
    if (usable) _checkIn(photo);
  }

  void _skipPhoto() {
    widget.onTouched();
    _checkIn(null);
  }

  void _back() {
    widget.onTouched();
    if (_step == 0) return widget.onBack();
    setState(() {
      _step -= 1;
      _problems = const {};
      _photoFailed = false;
    });
  }

  Widget _field(
    BuildContext context,
    String field,
    String label,
    TextEditingController controller,
    int maxLength, {
    String? problem,
    bool phone = false,
    bool autofocus = false,
    bool last = false,
  }) => TerminalField(
    key: ValueKey(field),
    label: context.t(label),
    controller: controller,
    maxLength: maxLength,
    phone: phone,
    autofocus: autofocus,
    last: last,
    error: problem != null && _problems.contains(field) ? context.t(problem) : null,
    onChanged: (_) => widget.onTouched(),
    onSubmitted: last ? _next : null,
  );

  List<Widget> _fields(BuildContext context) => _step == 0
      ? [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              Expanded(
                child: _field(
                  context,
                  VisitCheckInRequest.fieldName,
                  TerminalTextKeys.visitorName,
                  _name,
                  VisitRules.maxNameLength,
                  problem: TerminalTextKeys.visitorNameMissing,
                  autofocus: true,
                ),
              ),
              Expanded(
                child: _field(
                  context,
                  VisitCheckInRequest.fieldPhone,
                  TerminalTextKeys.visitorPhone,
                  _phone,
                  VisitRules.maxPhoneLength,
                  problem: TerminalTextKeys.visitorPhoneInvalid,
                  phone: true,
                ),
              ),
            ],
          ),
          FractionallySizedBox(
            widthFactor: 0.49,
            alignment: Alignment.centerLeft,
            child: _field(
              context,
              VisitCheckInRequest.fieldCompany,
              TerminalTextKeys.visitorCompany,
              _company,
              VisitRules.maxCompanyLength,
              last: true,
            ),
          ),
        ]
      : [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              Expanded(
                child: _field(
                  context,
                  VisitCheckInRequest.fieldHost,
                  TerminalTextKeys.visitorHost,
                  _host,
                  VisitRules.maxHostLength,
                  problem: TerminalTextKeys.visitorHostMissing,
                  autofocus: true,
                ),
              ),
              Expanded(
                child: _field(
                  context,
                  VisitCheckInRequest.fieldPlate,
                  TerminalTextKeys.visitorPlate,
                  _plate,
                  VisitRules.maxPlateLength,
                  last: true,
                ),
              ),
            ],
          ),
        ];

  /// Figma `1757:63`: what it is for on the left, the camera on the right,
  /// where the QR camera is. Take photo checks in with it; Skip without.
  Widget _photoStep(BuildContext context) {
    final waiting = widget.busy || _taking;
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 28, 56, 40),
      child: Row(
        spacing: 56,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t(TerminalTextKeys.visitorStep, args: {'step': _step + 1, 'steps': _steps}),
                          style: TerminalStyles.rowDetail,
                        ),
                        const SizedBox(height: 28),
                        Text(context.t(TerminalTextKeys.visitorPhotoTitle), style: TerminalStyles.heading),
                        const SizedBox(height: 20),
                        Text(context.t(TerminalTextKeys.visitorPhotoHint), style: TerminalStyles.hint),
                        if (_photoFailed || widget.failed) ...[
                          const SizedBox(height: 16),
                          Text(
                            context.t(_photoFailed ? TerminalTextKeys.visitorPhotoFailed : TerminalTextKeys.chooseFailed),
                            style: TerminalStyles.rowDetail.copyWith(color: JitanColors.warning),
                          ),
                        ],
                        const SizedBox(height: 40),
                        Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            TerminalButton(
                              kind: TerminalButtonKind.primary,
                              label: context.t(TerminalTextKeys.visitorTakePhoto),
                              onPressed: waiting ? null : _takePhoto,
                            ),
                            TerminalButton(
                              label: context.t(TerminalTextKeys.visitorSkipPhoto),
                              onPressed: waiting ? null : _skipPhoto,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                TerminalButton(label: context.t(TerminalTextKeys.back), onPressed: waiting ? null : _back),
              ],
            ),
          ),
          FacePanel(camera: widget.faceCamera, shutter: _shutter),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 2) return _photoStep(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(56, keyboard ? 12 : 28, 56, keyboard ? 16 : 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // With the keyboard up, the room goes to the fields.
          if (!keyboard) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    context.t(_step == 0 ? TerminalTextKeys.visitorWho : TerminalTextKeys.visitorVisiting),
                    style: TerminalStyles.heading,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    context.t(TerminalTextKeys.visitorStep, args: {'step': _step + 1, 'steps': _steps}),
                    style: TerminalStyles.rowDetail,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
          ],
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _fields(context)),
            ),
          ),
          if (widget.failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                context.t(TerminalTextKeys.chooseFailed),
                style: TerminalStyles.rowDetail.copyWith(color: JitanColors.warning),
              ),
            ),
          Row(
            children: [
              TerminalButton(label: context.t(TerminalTextKeys.back), onPressed: widget.busy ? null : _back),
              const Spacer(),
              TerminalButton(
                kind: TerminalButtonKind.primary,
                label: context.t(TerminalTextKeys.visitorContinue),
                onPressed: widget.busy ? null : _next,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
