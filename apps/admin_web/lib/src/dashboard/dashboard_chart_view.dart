import 'package:jitan_models/jitan_models.dart';

/// How Worked vs planned draws the period (Figma V11): as running totals,
/// or as a bar per day, week or month.
enum DashboardChartView { cumulative, byDay, byWeek, byMonth }

/// The server's bars regrouped for a view. Pure: only adds up what the
/// server sent, so every number still comes from it.
abstract final class DashboardChartViews {
  /// The views [bucketSize]'s bars can give: never finer than the server's.
  /// A view with a single bar, or the same bars as a finer one, is left out.
  static List<DashboardChartView> of(DashboardBucketSize bucketSize, List<DashboardHoursBucket> buckets) {
    if (buckets.length < 2) return const [];
    final finest = switch (bucketSize) {
      DashboardBucketSize.day => DashboardChartView.byDay,
      DashboardBucketSize.week => DashboardChartView.byWeek,
      DashboardBucketSize.month => DashboardChartView.byMonth,
    };
    final views = [DashboardChartView.cumulative, finest];
    for (final coarser in [DashboardChartView.byWeek, DashboardChartView.byMonth]) {
      if (coarser.index <= finest.index) continue;
      final bars = regroup(buckets, coarser);
      if (bars.length > 1 && bars.length < regroup(buckets, views.last).length) views.add(coarser);
    }
    return views;
  }

  /// [buckets] added up per week (Monday to Sunday) or calendar month, each
  /// bar clipped to the days it holds; [DashboardChartView.byDay] and
  /// [DashboardChartView.cumulative] keep them as they are.
  static List<DashboardHoursBucket> regroup(List<DashboardHoursBucket> buckets, DashboardChartView view) {
    DateTime keyOf(DateTime d) => switch (view) {
      DashboardChartView.byWeek => DateTime.utc(d.year, d.month, d.day - (d.weekday - 1)),
      DashboardChartView.byMonth => DateTime.utc(d.year, d.month),
      _ => d,
    };
    if (view == DashboardChartView.cumulative || view == DashboardChartView.byDay) return buckets;
    final bars = <DashboardHoursBucket>[];
    for (final b in buckets) {
      final last = bars.lastOrNull;
      if (last != null && keyOf(last.from) == keyOf(b.from)) {
        bars[bars.length - 1] = DashboardHoursBucket(
          from: last.from,
          to: b.to,
          registeredMinutes: last.registeredMinutes + b.registeredMinutes,
          plannedMinutes: last.plannedMinutes + b.plannedMinutes,
        );
      } else {
        bars.add(b);
      }
    }
    return bars;
  }
}
