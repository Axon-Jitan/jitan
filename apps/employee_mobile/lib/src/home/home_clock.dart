import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

/// Home's clock (Figma `1836:2`): the hands show the time now, the rim the
/// planned day on a 12-hour face, open where the break is. The same clock in
/// every state of Home; what the day came to is the line under it. A thin
/// vermilion seconds hand goes round with the centre dot (product owner,
/// 2026-12-21); it alone moves each second, and it is left out when the phone
/// asks for less motion.
class HomeClock extends StatefulWidget {
  const HomeClock({super.key, required this.now, this.plannedStart, this.plannedFinish, this.breakStart, this.breakFinish});

  /// The phone's time, for the hands.
  final DateTime now;

  /// Today's schedule, workplace-local `HH:mm`; without both the rim stays
  /// empty.
  final String? plannedStart;
  final String? plannedFinish;

  /// When the break is deducted; without both the planned day is one arc.
  final String? breakStart;
  final String? breakFinish;

  /// As drawn; smaller only on a phone too narrow for it.
  static const size = 280.0;

  /// `HH:mm` as minutes of the day.
  static double? minutesOf(String? hhmm) {
    if (hhmm == null || hhmm.length < 5) return null;
    final hours = int.tryParse(hhmm.substring(0, 2)), minutes = int.tryParse(hhmm.substring(3, 5));
    return hours == null || minutes == null ? null : hours * 60.0 + minutes;
  }

  /// The planned day as arcs in minutes of the day, the break ([pause] to
  /// [resume]) left out.
  static List<(double, double)> plannedArcs({double? start, double? finish, double? pause, double? resume}) {
    if (start == null || finish == null || finish <= start) return const [];
    if (pause == null || resume == null || pause <= start || resume >= finish || resume <= pause) return [(start, finish)];
    return [(start, pause), (resume, finish)];
  }

  @override
  State<HomeClock> createState() => _HomeClockState();
}

/// Keeps the time going between Home's own refreshes: [HomeClock.now] plus
/// the time since it was given, one tick a second.
class _HomeClockState extends State<HomeClock> {
  final _since = Stopwatch()..start();
  Timer? _tick;

  @override
  void didUpdateWidget(HomeClock old) {
    super.didUpdateWidget(old);
    if (old.now != widget.now) _since.reset();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _ticking(bool on) {
    if (!on) {
      _tick?.cancel();
      _tick = null;
    } else {
      _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    _ticking(!still);
    final now = widget.now.add(_since.elapsed);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, room) {
          final side = math.min(HomeClock.size, room.maxWidth);
          return SizedBox.square(
            dimension: side,
            child: CustomPaint(painter: ClockFacePainter(
                hour: now.hour,
                minute: now.minute,
                second: still ? null : now.second,
                planned: HomeClock.plannedArcs(
                  start: HomeClock.minutesOf(widget.plannedStart),
                  finish: HomeClock.minutesOf(widget.plannedFinish),
                  pause: HomeClock.minutesOf(widget.breakStart),
                  resume: HomeClock.minutesOf(widget.breakFinish),
                ),
              )),
          );
        },
      ),
    );
  }
}

/// A dot on the rim of a clock face, with a soft halo around it.
typedef ClockDot = ({double minute, Color color, double radius, double halo, double haloOpacity});

/// The face of Jitan's clock: a white disc, the rim with stretches of the
/// day on a 12-hour face, the hours, and the hands when it shows a time.
/// Home's clock and the small clocks of a day in Period are this face.
class ClockFacePainter extends CustomPainter {
  const ClockFacePainter({
    this.hour,
    this.minute,
    this.second,
    this.planned = const [],
    this.plannedOpacity = 1,
    this.faded = const [],
    this.dot,
  });

  /// The time for the hands; without both there are no hands.
  final int? hour;
  final int? minute;

  /// The thin vermilion seconds hand; only Home's clock has one.
  final int? second;

  /// Stretches of the day in ink, in minutes of the day.
  final List<(double, double)> planned;
  final double plannedOpacity;

  /// Stretches in light ink: where the day was heading.
  final List<(double, double)> faded;
  final ClockDot? dot;

  /// How light [faded] is.
  static const fadedOpacity = 0.25;

  /// The rim is the outer 12% of the radius.
  static const _rim = 0.12;
  static const _halfDay = 12 * 60;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final scale = size.shortestSide / HomeClock.size;
    final band = radius * _rim;
    final rimRect = Rect.fromCircle(center: centre, radius: radius - band / 2);

    canvas.drawCircle(centre, radius, Paint()..color = JitanColors.surface);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band;
    canvas.drawCircle(centre, radius - band / 2, rim..color = JitanColors.clockTrack);
    void arcs(List<(double, double)> spans, double opacity) {
      rim.color = JitanColors.ink.withValues(alpha: opacity);
      for (final (start, finish) in spans) {
        if (finish <= start) continue;
        // Twelve hours or more is the whole rim.
        final sweep = math.min(finish - start, _halfDay) / _halfDay * 2 * math.pi;
        canvas.drawArc(rimRect, _angle(start % _halfDay / _halfDay), sweep, false, rim);
      }
    }

    arcs(faded, fadedOpacity);
    arcs(planned, plannedOpacity);

    final dot = Paint()..color = JitanColors.radioIdle;
    for (var h = 0; h < 12; h++) {
      final at = centre + _direction(h / 12) * radius * 0.72;
      if (h % 3 != 0) {
        canvas.drawCircle(at, 2 * scale, dot);
        continue;
      }
      final number = TextPainter(
        text: TextSpan(
          text: '${h == 0 ? 12 : h}',
          style: JitanMobileTextStyles.detail.copyWith(fontSize: 15 * scale, height: 1.4, color: JitanColors.disabledText),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, centre + _direction(h / 12) * radius * 0.69 - number.size.center(Offset.zero));
    }

    if (this.dot case final mark?) {
      final at = centre + _direction(mark.minute % _halfDay / _halfDay) * (radius - band / 2);
      canvas.drawCircle(at, mark.halo * scale, Paint()..color = mark.color.withValues(alpha: mark.haloOpacity));
      canvas.drawCircle(at, mark.radius * scale, Paint()..color = mark.color);
    }

    final hour = this.hour, minute = this.minute;
    if (hour == null || minute == null) return;
    final hand = Paint()
      ..color = JitanColors.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(centre, centre + _direction((hour % 12 + minute / 60) / 12) * radius * 0.38, hand..strokeWidth = 6.6 * scale);
    canvas.drawLine(centre, centre + _direction(minute / 60) * radius * 0.58, hand..strokeWidth = 4 * scale);
    if (second case final second?) {
      final direction = _direction(second / 60);
      canvas.drawLine(
        centre - direction * radius * 0.12,
        centre + direction * radius * 0.66,
        Paint()
          ..color = JitanColors.vermilion
          ..strokeWidth = 1.8 * scale
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(centre, 6.6 * scale, Paint()..color = JitanColors.vermilion);
  }

  /// A turn (0 = twelve o'clock, clockwise) as a canvas angle.
  static double _angle(double turn) => turn * 2 * math.pi - math.pi / 2;

  static Offset _direction(double turn) => Offset(math.cos(_angle(turn)), math.sin(_angle(turn)));

  @override
  bool shouldRepaint(ClockFacePainter old) =>
      old.hour != hour ||
      old.minute != minute ||
      old.second != second ||
      old.plannedOpacity != plannedOpacity ||
      old.dot != dot ||
      !_same(old.planned, planned) ||
      !_same(old.faded, faded);

  static bool _same(List<(double, double)> a, List<(double, double)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The line under the clock: "**4h 18m** of 8h 00m · + 42m travel". The
/// [strong] part is what the day came to; a morning's line has none.
class HomeClockLine extends StatelessWidget {
  const HomeClockLine({super.key, this.before, this.strong, this.rest});

  /// "Away for ".
  final String? before;
  final String? strong;
  final String? rest;

  @override
  Widget build(BuildContext context) {
    final quiet = JitanMobileTextStyles.detail.copyWith(fontSize: strong == null ? 13 : 15, height: strong == null ? 16 / 13 : 20 / 15);
    return Text.rich(
      TextSpan(
        children: [
          if (before != null) TextSpan(text: before),
          if (strong != null)
            TextSpan(
              text: strong,
              style: const TextStyle(color: JitanColors.ink, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          if (rest != null) TextSpan(text: rest),
        ],
      ),
      textAlign: TextAlign.center,
      style: quiet,
    );
  }
}
