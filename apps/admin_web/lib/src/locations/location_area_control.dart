import 'package:flutter/material.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../l10n/admin_text_keys.dart';
import 'location_form_controller.dart';

/// The area and its slider (Figma `1697:2`): "Area" and the value on one
/// line, the slider over the whole width with a dot at each stop, and under
/// it the two ends with what works best between them. A floating card on the
/// map, or [flat] under it in the side panel. [onChanged] `null` disables it.
///
/// A location from before the limit can have a wider area, or one between
/// two stops: its value is said as it is, and the slider shows the nearest
/// stop until HR moves it.
class LocationAreaControl extends StatelessWidget {
  const LocationAreaControl({super.key, required this.meters, required this.onChanged, this.flat = false});

  final int meters;
  final ValueChanged<int>? onChanged;
  final bool flat;

  static const _min = LocationRequest.minRadiusMeters;
  static const _max = LocationRequest.maxRadiusMeters;

  @override
  Widget build(BuildContext context) {
    String metres(int value) => context.t(AdminTextKeys.locationAreaValue, args: {'meters': value});
    final quiet = JitanTextStyles.stateMessage.copyWith(fontSize: 12);
    return Container(
      padding: flat ? EdgeInsets.zero : const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: flat
          ? null
          : BoxDecoration(
              color: JitanColors.surface.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Color(0x14182021), blurRadius: 24, offset: Offset(0, 8))],
            ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t(AdminTextKeys.locationArea),
                  style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
                ),
              ),
              Text(metres(meters), style: JitanTextStyles.tableCellStrong.copyWith(fontSize: 15)),
            ],
          ),
          const SizedBox(height: 6),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              activeTrackColor: JitanColors.ink,
              inactiveTrackColor: JitanColors.inputBorder,
              thumbColor: JitanColors.surface,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 2, pressedElevation: 4),
              overlayShape: SliderComponentShape.noOverlay,
              tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
              activeTickMarkColor: JitanColors.surface,
              inactiveTickMarkColor: JitanColors.disabledText,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              value: meters.clamp(_min, _max).toDouble(),
              min: _min.toDouble(),
              max: _max.toDouble(),
              divisions: (_max - _min) ~/ LocationFormController.radiusStepMeters,
              semanticFormatterCallback: (v) => metres(v.round()),
              onChanged: onChanged == null ? null : (v) => onChanged!(v.round()),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(metres(_min), style: quiet),
              Expanded(
                child: Text(
                  context.t(AdminTextKeys.locationAreaHint),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: quiet,
                ),
              ),
              Text(metres(_max), style: quiet),
            ],
          ),
        ],
      ),
    );
  }
}
