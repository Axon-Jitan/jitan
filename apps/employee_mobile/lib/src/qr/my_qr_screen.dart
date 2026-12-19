import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../home/home_page.dart';
import '../l10n/employee_text_keys.dart';
import '../today/today_controller.dart';

/// "My QR" (Figma `1872:2`, 2026-12-19): the employee's permanent Terminal
/// QR (`tblUser.userQRcode`) on a white face, as Home's clock, with whose
/// it is under it, to show at a Jitan Terminal. Its line says what a scan
/// does now: start the day or finish it. A credential: it is fetched each time, shown only as a QR, and
/// never logged or stored on the phone. It never onboards or recovers an
/// account.
class MyQrScreen extends StatefulWidget {
  const MyQrScreen({super.key, required this.meApi, required this.account, required this.onSessionEnded, this.phase, this.bottomBar});

  final MeApi meApi;

  /// The name and code on the pass; `null` while unknown.
  final EmployeeAccount? account;
  final VoidCallback onSessionEnded;

  /// Where today stands, for the line under the title; `null` while unknown.
  final TodayPhase? phase;
  final Widget? bottomBar;

  @override
  State<MyQrScreen> createState() => _MyQrScreenState();
}

class _MyQrScreenState extends State<MyQrScreen> {
  String? _qr;
  ApiClientException? _failure;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    try {
      final qr = await widget.meApi.terminalQr();
      if (mounted) {
        setState(() {
          _qr = qr.qrCode;
          _loading = false;
        });
      }
    } on ApiClientException catch (e) {
      if (e.statusCode == 401) return widget.onSessionEnded();
      if (mounted) {
        setState(() {
          _failure = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final navBar = widget.bottomBar ?? const SizedBox.shrink();
    final failure = _failure;
    if (failure != null && failure.statusCode == 404) {
      return HomePage(
        navBar: navBar,
        onRefresh: _load,
        title: context.t(EmployeeTextKeys.qrNoneTitle),
        subtitle: context.t(EmployeeTextKeys.qrNoneText),
        fill: _face(context, (_) => const CustomPaint(painter: _QrOutlinePainter())),
      );
    }
    if (failure != null) {
      return HomePage(
        navBar: navBar,
        onRefresh: _load,
        title: context.t(EmployeeTextKeys.qrFailedTitle),
        subtitle: context.t(EmployeeTextKeys.todayCheckConnection),
        fill: _face(context, (_) => const CustomPaint(painter: _QrOutlinePainter())),
        action: JitanMobileButton(label: context.t(EmployeeTextKeys.todayTryAgain), size: JitanMobileButtonSize.phone, onPressed: _load),
      );
    }
    final qr = _loading ? null : _qr;
    return HomePage(
      navBar: navBar,
      onRefresh: _load,
      title: context.t(EmployeeTextKeys.qrTitle),
      // What a scan does now, when Jitan knows it.
      subtitle: context.t(switch (widget.phase) {
        TodayPhase.notStarted => EmployeeTextKeys.qrTextStart,
        TodayPhase.working => EmployeeTextKeys.qrTextFinish,
        _ => EmployeeTextKeys.qrText,
      }),
      fill: _face(
        context,
        (size) => qr == null
            ? DecoratedBox(
                decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(12)),
              )
            : JitanQrCode(data: qr, semanticLabel: context.t(EmployeeTextKeys.qrSemantics), size: size, framed: false, filled: false, quietZone: false),
        holder: switch (widget.account) {
          final account? => _holder(context, account),
          null => null,
        },
      ),
    );
  }

  /// Whose QR it is: the name and the employee code, centred under it.
  Widget _holder(BuildContext context, EmployeeAccount account) {
    final name = [account.firstName, account.lastName].whereType<String>().where((n) => n.isNotEmpty).join(' ');
    return Column(
      spacing: 3,
      children: [
        Text(name.isEmpty ? account.code : name, textAlign: TextAlign.center, style: JitanMobileTextStyles.rowTitle.copyWith(fontSize: 17)),
        Text(context.t(EmployeeTextKeys.qrCode, args: {'code': account.code}), textAlign: TextAlign.center, style: JitanMobileTextStyles.detail),
      ],
    );
  }

  /// As drawn: the white face from margin to margin, the QR inside its
  /// quiet zone.
  static const _faceSide = 342.0;
  static const _quietZone = 28.0;
  static const _underFace = 20.0;

  /// The room the name and code take under the face.
  static const _holderRoom = 48.0;

  /// The white face (Home's clock has one too) with the QR, the grey square
  /// while it loads, or the empty outline when there is none; [holder]
  /// under it. Together they stand in the middle of the room between the
  /// title and the tab bar, so no empty block is left under the employee
  /// code (user, 2026-12-19). On a short phone the face is smaller, so the
  /// whole code shows without scrolling.
  Widget _face(BuildContext context, Widget Function(double size) inside, {Widget? holder}) => LayoutBuilder(
    builder: (context, room) {
      final under = holder == null ? 0.0 : _underFace + _holderRoom * MediaQuery.textScalerOf(context).scale(1);
      final side = [_faceSide, room.maxWidth, room.maxHeight - under - 16].reduce((a, b) => a < b ? a : b).clamp(0.0, _faceSide);
      final zone = _quietZone * side / _faceSide;
      final size = side - 2 * zone;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: side,
              height: side,
              padding: EdgeInsets.all(zone),
              decoration: BoxDecoration(color: JitanColors.surface, borderRadius: BorderRadius.circular(32 * side / _faceSide)),
              child: SizedBox.square(dimension: size, child: inside(size)),
            ),
            if (holder != null) ...[const SizedBox(height: _underFace), holder],
          ],
        ),
      );
    },
  );
}

/// The three corner squares of a QR in light grey: where the QR would be,
/// when there is none to show.
class _QrOutlinePainter extends CustomPainter {
  const _QrOutlinePainter();

  /// A small code is 25 squares across; a corner is 7 of them.
  static const _modules = 25;

  @override
  void paint(Canvas canvas, Size size) {
    final m = size.shortestSide / _modules;
    final ring = Paint()
      ..color = JitanColors.clockTrack
      ..style = PaintingStyle.stroke
      ..strokeWidth = m;
    final eye = Paint()..color = JitanColors.clockTrack;
    for (final corner in [Offset.zero, Offset(size.width - 7 * m, 0), Offset(0, size.height - 7 * m)]) {
      canvas.drawRect((corner + Offset(m / 2, m / 2)) & Size(6 * m, 6 * m), ring);
      canvas.drawRect((corner + Offset(2 * m, 2 * m)) & Size(3 * m, 3 * m), eye);
    }
  }

  @override
  bool shouldRepaint(_QrOutlinePainter old) => false;
}
