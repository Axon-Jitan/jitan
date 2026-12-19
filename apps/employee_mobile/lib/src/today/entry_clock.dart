import 'package:flutter/material.dart';

import '../home/home_clock.dart';

/// The clock of a time entered by hand (Figma `1858:2`): Home's face, its
/// hands at the time being typed, its rim the planned day. Without a whole
/// time it has no hands.
class EntryClock extends StatelessWidget {
  const EntryClock({super.key, required this.time, this.planned = const []});

  /// The hour and minute typed so far.
  final (int, int)? time;

  /// The planned day, as [HomeClock.plannedArcs] gives it.
  final List<(double, double)> planned;

  /// As drawn; smaller on a short phone, so the time stays in view.
  static const size = 180.0;
  static const _smallSize = 140.0;
  static const _shortPhone = 700.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: SizedBox.square(
        dimension: MediaQuery.sizeOf(context).height < _shortPhone ? _smallSize : size,
        child: CustomPaint(painter: ClockFacePainter(hour: time?.$1, minute: time?.$2, planned: planned)),
      ),
    ),
  );
}
