import 'package:jitan_models/jitan_models.dart';

/// What a project means for the time, so nobody is asked (product owner,
/// 2026-12-19): internal work on a project of our own; on a client project,
/// on site, or in-house while the phone is at one of our own workplaces.
abstract final class SwitchKind {
  /// [insideAddressId] is the location the phone is in now, when it knows
  /// (only on Automatic). A client's site is not one of our workplaces.
  static ActivityKind of(MyProject project, {required List<MyProject> projects, int? insideAddressId}) {
    if (!project.isClient) return ActivityKind.internal;
    final atOurs = insideAddressId != null && !projects.any((p) => p.isClient && p.id == insideAddressId);
    return atOurs ? ActivityKind.clientInHouse : ActivityKind.clientOnSite;
  }
}
