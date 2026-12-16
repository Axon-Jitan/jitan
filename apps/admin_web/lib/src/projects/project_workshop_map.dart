import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import '../locations/location_map.dart';
import '../locations/location_map_panel.dart';

/// Where a project is, to look at (Figma `HR / Projects V5` `1733:195`): the
/// pin and area of its client site, or of its workshop with the workshop's
/// name on it. Nothing moves: a project comes from SAP, and a workshop is
/// changed on the Locations page.
class ProjectWorkshopMap extends StatelessWidget {
  const ProjectWorkshopMap({super.key, required this.workshop, required this.maps, this.showName = true});

  /// The place; `null` when the workshop can no longer be told.
  final Location? workshop;

  /// Says the workshop's name on the map; a client site is named by the title.
  final bool showName;
  final LocationMaps? maps;

  static const _attribution = '© Mapbox © OpenStreetMap';

  @override
  Widget build(BuildContext context) {
    final maps = this.maps;
    final workshop = this.workshop;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (maps == null)
          ColoredBox(
            color: JitanColors.warmWhite,
            child: Center(child: Text(context.t(AdminTextKeys.locationMapNotSetUp), style: JitanTextStyles.stateMessage)),
          )
        else
          // Looking only: a tap does not move the workshop's pin.
          IgnorePointer(child: maps.map(workshop?.point, workshop?.radiusMeters ?? 100, (_) {})),
        if (showName && workshop != null)
          Positioned(
            top: 20,
            left: 20,
            child: LocationMapHint(context.t(AdminTextKeys.projectWorkshopMapArea, args: {'workshop': workshop.name})),
          ),
        if (maps != null)
          const Positioned(left: 22, bottom: 8, child: Text(_attribution, style: TextStyle(fontSize: 9, color: JitanColors.inkMuted))),
      ],
    );
  }
}
