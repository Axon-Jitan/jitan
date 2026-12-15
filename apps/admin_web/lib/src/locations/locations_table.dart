import 'package:flutter/material.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'location_mark.dart';

/// The Locations table (Figma `1694:2`), as Companies: the pin before each
/// name, the address and the area on thin lines. Only the exception is
/// marked: an inactive location is greyed and tagged. A row opens the
/// location, with a › while hovered. A phone keeps the name and the area.
class LocationsTable extends StatelessWidget {
  const LocationsTable({super.key, required this.locations, required this.onOpen});

  final List<Location> locations;
  final ValueChanged<Location> onOpen;

  /// As Figma (460 / 400 / 240).
  static const _flex = [460, 400, 240];
  static const _flexPhone = [220, 90];

  /// "Rue du Progrès 12 box 3, 7700 Mouscron".
  static String address(Location l) => [
    [l.street, l.number, l.box].whereType<String>().where((t) => t.isNotEmpty).join(' '),
    [l.zipcode, l.city].whereType<String>().where((t) => t.isNotEmpty).join(' '),
  ].where((t) => t.isNotEmpty).join(', ');

  @override
  Widget build(BuildContext context) {
    final t = TranslationScope.of(context);
    final phone = MediaQuery.sizeOf(context).width < JitanDimensions.phoneBreakpoint;
    final keys = [
      AdminTextKeys.locationsColumnLocation,
      if (!phone) AdminTextKeys.locationsColumnAddress,
      AdminTextKeys.locationsColumnArea,
    ];
    return JitanSliverTable(
      minWidth: phone ? 0 : 760,
      onRowTap: (i) => onOpen(locations[i]),
      hoverChevron: true,
      divided: true,
      columns: [
        for (final (i, key) in keys.indexed) JitanTableColumn(label: t.t(key), flex: (phone ? _flexPhone : _flex)[i]),
      ],
      rowCount: locations.length,
      cells: (i) {
        final location = locations[i];
        final faded = !location.isActive;
        return [
          Row(
            children: [
              LocationMark(active: location.isActive, size: 32),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  location.name,
                  overflow: TextOverflow.ellipsis,
                  style: JitanTextStyles.tableCellStrong.copyWith(
                    color: faded ? JitanColors.disabledText : JitanColors.ink,
                  ),
                ),
              ),
              if (faded) ...[
                const SizedBox(width: 10),
                DecoratedBox(
                  decoration: BoxDecoration(color: JitanColors.inputFill, borderRadius: BorderRadius.circular(6)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    child: Text(
                      t.t(CommonTextKeys.statusInactive),
                      style: JitanTextStyles.tableCell.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: JitanColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (!phone)
            Text(
              address(location),
              overflow: TextOverflow.ellipsis,
              style: JitanTextStyles.tableCell.copyWith(color: faded ? JitanColors.disabledText : JitanColors.ink),
            ),
          Text(
            t.t(AdminTextKeys.locationAreaValue, args: {'meters': location.radiusMeters}),
            style: JitanTextStyles.tableCell.copyWith(color: faded ? JitanColors.disabledText : JitanColors.inkMuted),
          ),
        ];
      },
    );
  }
}
