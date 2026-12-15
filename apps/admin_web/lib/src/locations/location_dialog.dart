import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import 'location_area_control.dart';
import 'location_form_controller.dart';
import 'location_map.dart';
import 'location_map_panel.dart';
import 'location_mark.dart';

/// How the location dialog ended.
sealed class LocationDialogResult {
  const LocationDialogResult();
}

class LocationSaved extends LocationDialogResult {
  const LocationSaved(this.location);

  final Location location;
}

class LocationReactivated extends LocationDialogResult {
  const LocationReactivated(this.location);

  final Location location;
}

/// "Deactivate" was chosen: the page asks to confirm.
class LocationDeactivateChosen extends LocationDialogResult {
  const LocationDeactivateChosen();
}

/// Opens Add location, or Edit location for [location].
Future<LocationDialogResult?> showLocationDialog(
  BuildContext context, {
  required LocationsApi api,
  required LocationMaps? maps,
  Location? location,
}) => showJitanSidePanel<LocationDialogResult>(
  context,
  builder: (_) => LocationDialog(api: api, maps: maps, location: location),
);

/// Add or edit a location in the side panel (Figma `1694:139`, inactive
/// `1694:318`): the pin before the name, the map with its area slider under
/// it, then the fields. The map takes the height the window has left, so
/// nothing is empty under the fields. Deactivate has its own block with what
/// it does; an inactive location says so first, in a calm band with
/// Reactivate. A thin line above the buttons; Save waits for a change.
class LocationDialog extends StatefulWidget {
  const LocationDialog({super.key, required this.api, required this.maps, this.location});

  final LocationsApi api;
  final LocationMaps? maps;
  final Location? location;

  @override
  State<LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<LocationDialog> {
  /// The map is never lower or higher than this.
  static const _mapMinHeight = 200.0;
  static const _mapMaxHeight = 480.0;

  /// What the panel holds besides the map: the title, the area, the three
  /// rows of fields and the buttons; and the block about being active.
  static const _restHeight = 524.0;
  static const _stateBlockHeight = 88.0;

  double _mapHeight(BuildContext context) {
    final rest = _restHeight + (widget.location == null ? 0 : _stateBlockHeight);
    return (MediaQuery.sizeOf(context).height - rest).clamp(_mapMinHeight, _mapMaxHeight);
  }

  static const _mapRadius = 16.0;

  late final _form = LocationFormController(
    api: widget.api,
    location: widget.location,
    geocoder: widget.maps?.geocoder,
  );
  bool _reactivating = false;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final saved = await _form.save();
    if (saved != null && mounted) Navigator.of(context).pop(LocationSaved(saved));
  }

  Future<void> _reactivate() async {
    setState(() => _reactivating = true);
    try {
      final done = await widget.api.reactivate(widget.location!.id);
      if (mounted) Navigator.of(context).pop(LocationReactivated(done));
    } on ApiClientException catch (failure) {
      if (!mounted) return;
      _form.failure = failure;
      setState(() => _reactivating = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _form,
    builder: (context, _) {
      final location = widget.location;
      final idle = !_form.busy && !_reactivating;
      return JitanSidePanel(
        leading: location == null ? null : LocationMark(active: location.isActive),
        title: location != null ? location.name : context.t(AdminTextKeys.locationAddTitle),
        subtitle: context.t(switch (location) {
          null => AdminTextKeys.locationAddSubtitle,
          Location(isActive: true) => CommonTextKeys.statusActive,
          _ => CommonTextKeys.statusInactive,
        }),
        onClose: idle ? () => Navigator.of(context).pop() : null,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (location case Location(isActive: false)) ...[
              _stateBlock(context, location, idle),
              const SizedBox(height: 20),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(_mapRadius),
              child: SizedBox(height: _mapHeight(context), child: _map(context)),
            ),
            const SizedBox(height: 16),
            LocationAreaControl(meters: _form.radiusMeters, onChanged: _form.busy ? null : _form.setRadius, flat: true),
            const SizedBox(height: 24),
            _fields(context),
            if (location case Location(isActive: true)) ...[
              const SizedBox(height: 20),
              _stateBlock(context, location, idle),
            ],
          ],
        ),
        // A thin line above the bottom row.
        footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        leadingActions: [
          if (location != null)
            Text(
              context.t(AdminTextKeys.locationChangesNote),
              style: JitanTextStyles.tableCell.copyWith(fontSize: 13, color: JitanColors.inkMuted),
            ),
        ],
        actions: _buttons(context, idle),
      );
    },
  );

  Widget _fields(BuildContext context) {
    final editing = widget.location != null;
    final enabled = !_form.busy;
    // Tab follows the form's order: reading order mixes up the short fields.
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JitanTextField(
            label: context.t(AdminTextKeys.locationFieldName),
            controller: _form.name,
            enabled: enabled,
            autofocus: !editing,
            hintText: context.t(AdminTextKeys.locationFieldNameHint),
            maxLength: LocationRequest.maxNameLength,
            errorText: _form.nameError == null ? null : context.t(_form.nameError!),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: JitanTextField(
                  label: context.t(AdminTextKeys.locationFieldStreet),
                  controller: _form.street,
                  enabled: enabled,
                  maxLength: LocationRequest.maxStreetLength,
                  errorText: _form.streetError == null ? null : context.t(_form.streetError!),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 72,
                child: JitanTextField(
                  label: context.t(AdminTextKeys.locationFieldNumber),
                  controller: _form.number,
                  enabled: enabled,
                  maxLength: LocationRequest.maxNumberLength,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 64,
                child: JitanTextField(
                  label: context.t(AdminTextKeys.locationFieldBox),
                  controller: _form.box,
                  enabled: enabled,
                  maxLength: LocationRequest.maxBoxLength,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 104,
                child: JitanTextField(
                  label: context.t(AdminTextKeys.locationFieldPostcode),
                  controller: _form.zipcode,
                  enabled: enabled,
                  maxLength: LocationRequest.maxZipcodeLength,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: JitanTextField(
                  label: context.t(AdminTextKeys.locationFieldCity),
                  controller: _form.city,
                  enabled: enabled,
                  maxLength: LocationRequest.maxCityLength,
                  onSubmitted: (_) {
                    if (_form.canSave) _save();
                  },
                ),
              ),
            ],
          ),
          if (_form.failure case final failure?) ...[
            const SizedBox(height: 16),
            Builder(
              builder: (context) {
                final keys = failureTextKeysFor(failure);
                return JitanInlineError(title: context.t(keys.title), message: context.t(keys.message));
              },
            ),
          ],
        ],
      ),
    );
  }

  /// Active: Deactivate in its own block, with what it does. Inactive: that
  /// it is, in a calm band with Reactivate (as on an employee).
  Widget _stateBlock(BuildContext context, Location location, bool idle) {
    final active = location.isActive;
    final colour = active ? JitanColors.errorStrong : JitanColors.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: active ? null : JitanColors.tableHeader,
        border: active ? Border.all(color: JitanColors.inputBorder) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  context.t(active ? AdminTextKeys.locationDeactivateHeading : AdminTextKeys.locationInactiveTitle),
                  style: JitanTextStyles.tableCellStrong,
                ),
                Text(
                  context.t(active ? AdminTextKeys.locationDeactivateNote : AdminTextKeys.locationInactiveNote),
                  style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: !idle
                ? null
                : active
                ? () => Navigator.of(context).pop(const LocationDeactivateChosen())
                : _reactivate,
            style: OutlinedButton.styleFrom(
              foregroundColor: colour,
              backgroundColor: JitanColors.surface,
              side: const BorderSide(color: JitanColors.inputBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              context.t(active ? AdminTextKeys.locationDeactivate : AdminTextKeys.locationReactivate),
              style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: colour),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buttons(BuildContext context, bool idle) => [
    JitanSecondaryButton(
      label: context.t(CommonTextKeys.cancel),
      onPressed: idle ? () => Navigator.of(context).pop() : null,
    ),
    JitanPrimaryButton(
      label: context.t(widget.location == null ? AdminTextKeys.locationAdd : AdminTextKeys.locationSave),
      busy: _form.busy,
      onPressed: _form.canSave && _form.changed && idle ? _save : null,
    ),
  ];

  Widget _map(BuildContext context) =>
      LocationMapPanel(form: _form, maps: widget.maps, busy: _form.busy, showClose: false, showArea: false);
}
