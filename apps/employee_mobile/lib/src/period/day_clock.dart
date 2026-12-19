import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../home/home_clock.dart';

/// The small clock on top of a day that has little to show (product owner,
/// 2026-12-19; Figma `1854:302`, `1854:367`): Home's clock face without
/// hands, drawn by the app.
///
/// - A time is missing: the dark line grows from where the day began
///   towards where it should have ended and fades, and an amber dot pulses
///   slowly at the time that is missing.
/// - Nothing registered: an empty face, and one quiet dot going round the
///   rim.
///
/// - A time waits for HR ([DayClock.waiting], Figma `1860:2`): the day as
///   sent in light ink with a grey dot at the time that waits. It doesn't
///   move: nothing is missing, it only isn't counted yet.
///
/// It stands still when the phone asks for less motion. It says nothing a
/// screen reader needs: the page's own lines do.
class DayClock extends StatefulWidget {
  /// [from] and [to] are the day's start and finish in minutes of the day,
  /// one registered and one planned; the dot is at [missing].
  const DayClock.missing({super.key, required double this.from, required double this.to, required double this.missing}) : waits = false;

  /// The day from [from] to [to] as the employee sent it; the dot is at
  /// [missing], the time that waits for HR.
  const DayClock.waiting({super.key, required double this.from, required double this.to, required double this.missing}) : waits = true;

  const DayClock.nothing({super.key}) : from = null, to = null, missing = null, waits = false;

  final double? from;
  final double? to;
  final double? missing;

  /// The dot's time is there and waits for HR.
  final bool waits;

  /// As drawn.
  static const size = 200.0;

  /// One growing of the line, and its fading.
  static const _missingLoop = Duration(seconds: 4);

  /// One turn of the quiet dot.
  static const _turn = Duration(seconds: 12);

  @override
  State<DayClock> createState() => _DayClockState();
}

class _DayClockState extends State<DayClock> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.missing == null ? DayClock._turn : DayClock._missingLoop,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Less motion: the picture as drawn, standing still.
    if (widget.waits || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The part of the loop in which the line grows; it fades in the rest.
  static const _growing = 0.7;

  /// Where the still picture stands: the line a little past halfway, the
  /// quiet dot at two o'clock.
  static const _stillMissing = 0.37;
  static const _stillNothing = 2 / 12;

  ClockFacePainter _painter(double t) {
    final from = widget.from, to = widget.to, missing = widget.missing;
    if (from == null || to == null || missing == null) {
      return ClockFacePainter(
        dot: (
          minute: t * 12 * 60,
          color: JitanColors.ink.withValues(alpha: 0.35),
          radius: 8,
          halo: 0,
          haloOpacity: 0,
        ),
      );
    }
    if (widget.waits) {
      return ClockFacePainter(
        faded: [(from, to)],
        dot: (minute: missing, color: JitanColors.waitingText, radius: 10, halo: 0, haloOpacity: 0),
      );
    }
    final grown = Curves.easeInOut.transform(math.min(t / _growing, 1));
    final head = from + (to - from) * grown;
    final fading = t <= _growing ? 0.0 : (t - _growing) / (1 - _growing);
    // Two slow pulses in a loop.
    final pulse = (1 - math.cos(t * 4 * math.pi)) / 2;
    return ClockFacePainter(
      planned: [(from, head)],
      plannedOpacity: 1 - (1 - ClockFacePainter.fadedOpacity) * fading,
      faded: [(head, to)],
      dot: (minute: missing, color: JitanColors.warning, radius: 10, halo: 16 + 8 * pulse, haloOpacity: 0.26 - 0.14 * pulse),
    );
  }

  @override
  Widget build(BuildContext context) {
    final still = widget.waits || MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: DayClock.size,
        child: RepaintBoundary(
          child: still
              ? CustomPaint(painter: _painter(widget.missing == null ? _stillNothing : _stillMissing))
              : AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(painter: _painter(_controller.value)),
                ),
        ),
      ),
    );
  }
}
