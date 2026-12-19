import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/employee_text_keys.dart';
import '../period/period_text.dart';
import '../widgets/phone_widgets.dart';

/// "This week" on Home (Figma `1836:2`): the week's registered time against
/// its plan and a ring per day, the same numbers as Period's week. A full
/// ring is a day done, a part of one a shorter day, a light ring a day still
/// planned, a dot a day with nothing planned. A tap opens Period on the week.
class HomeWeek extends StatelessWidget {
  const HomeWeek({super.key, required this.week, required this.today, required this.onOpen});

  final MyPeriod week;
  final DateTime today;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final planned = week.plannedMinutes;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(context.t(EmployeeTextKeys.todayThisWeek), style: JitanMobileTextStyles.label.copyWith(fontWeight: FontWeight.w400))),
              Text(
                PeriodText.duration(context, week.registeredMinutes),
                style: JitanMobileTextStyles.rowTitle.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              if (planned > 0) ...[
                const SizedBox(width: 6),
                Text(context.t(EmployeeTextKeys.todayWeekOf, args: {'hours': PeriodText.hours(context, planned)}), style: JitanMobileTextStyles.detail),
              ],
              const SizedBox(width: 12),
              const PhoneChevron(),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in week.days)
                Column(
                  spacing: 6,
                  children: [
                    SizedBox.square(
                      dimension: 30,
                      child: CustomPaint(
                        painter: _DayRingPainter(
                          registered: d.registeredMinutes ?? 0,
                          planned: d.plannedMinutes ?? 0,
                          today: d.date == today,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        context.t(CommonTextKeys.weekdayShort[d.date.weekday - 1]).characters.first,
                        textAlign: TextAlign.center,
                        style: JitanMobileTextStyles.detail.copyWith(
                          fontSize: 11,
                          height: 16 / 11,
                          color: d.date == today ? JitanColors.ink : JitanColors.inkMuted,
                          fontWeight: d.date == today ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayRingPainter extends CustomPainter {
  const _DayRingPainter({required this.registered, required this.planned, required this.today});

  final int registered;
  final int planned;
  final bool today;

  static const _stroke = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    if (registered <= 0 && planned <= 0) {
      canvas.drawCircle(centre, 1.5, Paint()..color = JitanColors.radioIdle);
      return;
    }
    final radius = (size.shortestSide - _stroke) / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(centre, radius, ring..color = JitanColors.clockTrack);
    if (registered > 0) {
      final part = planned <= 0 ? 1.0 : (registered / planned).clamp(0.0, 1.0);
      ring.color = JitanColors.ink;
      if (part >= 1) {
        canvas.drawCircle(centre, radius, ring);
      } else {
        canvas.drawArc(Rect.fromCircle(center: centre, radius: radius), -math.pi / 2, part * 2 * math.pi, false, ring);
      }
    } else if (today) {
      // Today, before anything is registered.
      canvas.drawCircle(centre, 2.5, Paint()..color = JitanColors.vermilion);
    }
  }

  @override
  bool shouldRepaint(_DayRingPainter old) => old.registered != registered || old.planned != planned || old.today != today;
}
