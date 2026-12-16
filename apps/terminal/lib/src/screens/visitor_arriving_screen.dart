import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/terminal_text_keys.dart';
import '../widgets/terminal_button.dart';
import '../widgets/terminal_field.dart';
import '../widgets/terminal_styles.dart';

/// What a visitor typed, sent when they check in.
typedef VisitorDetails = ({String name, String phone, String host, String company, String plate});

/// Figma `1757:29` and `1757:47`: who the visitor is, then who they came for.
/// Two short steps of the same size, so the fields stay above the tablet's
/// keyboard. What was typed is kept only while this screen is up. The server
/// checks everything again; [problemField] is the field it refused.
class VisitorArrivingScreen extends StatefulWidget {
  const VisitorArrivingScreen({
    super.key,
    required this.busy,
    required this.failed,
    required this.problemField,
    required this.onTouched,
    required this.onCheckIn,
    required this.onBack,
  });

  final bool busy;
  final bool failed;
  final String? problemField;

  /// Someone is still typing: the screen stays.
  final VoidCallback onTouched;
  final ValueChanged<VisitorDetails> onCheckIn;
  final VoidCallback onBack;

  @override
  State<VisitorArrivingScreen> createState() => _VisitorArrivingScreenState();
}

class _VisitorArrivingScreenState extends State<VisitorArrivingScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _company = TextEditingController();
  final _host = TextEditingController();
  final _plate = TextEditingController();

  /// 0: who are you; 1: who are you visiting.
  int _step = 0;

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
      _step = _firstStep.contains(refused) ? 0 : 1;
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
    if (_step == 0) {
      return setState(() {
        _step = 1;
        _problems = const {};
      });
    }
    setState(() => _problems = const {});
    widget.onCheckIn((
      name: _name.text,
      phone: _phone.text,
      host: _host.text,
      company: _company.text,
      plate: _plate.text,
    ));
  }

  void _back() {
    widget.onTouched();
    if (_step == 0) return widget.onBack();
    setState(() {
      _step = 0;
      _problems = const {};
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

  @override
  Widget build(BuildContext context) {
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
                    context.t(TerminalTextKeys.visitorStep, args: {'step': _step + 1, 'steps': 2}),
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
                label: context.t(_step == 0 ? TerminalTextKeys.visitorContinue : TerminalTextKeys.visitorCheckIn),
                onPressed: widget.busy ? null : _next,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
