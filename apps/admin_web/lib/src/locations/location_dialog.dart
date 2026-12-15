import 'package:flutter/material.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import 'address_search_field.dart';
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

/// Add or edit a location in the side panel (Figma `1697:2`, inactive
/// `1694:318`): the pin before the name, the map with its area slider under
/// it, then the fields. The map takes the height the window has left, so
/// nothing is empty under the fields. The bottom is quiet: a thin line, then
/// Deactivate at the left of Cancel and Save. An inactive location says so
/// first, in a calm band with Reactivate. Save waits for a change.
///
/// Above the map, "Search an address" (Figma `1700:2`): picking one fills the
/// address and moves the pin, and the cursor goes to Name.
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
  static const _mapRadius = 16.0;

  /// What the panel holds besides the map: the title, the area, the three
  /// rows of fields and the buttons; and the band of an inactive location.
  static const _restHeight = 571.0;
  static const _inactiveBandHeight = 88.0;
  static const _searchHeight = 60.0;

  final _nameFocus = FocusNode();

  double _mapHeight(BuildContext context) {
    final inactive = widget.location?.isActive == false;
    final rest = _restHeight + (inactive ? _inactiveBandHeight : 0) + (_form.canSearch ? _searchHeight : 0);
    return (MediaQuery.sizeOf(context).height - rest).clamp(_mapMinHeight, _mapMaxHeight);
  }

  late final _form = LocationFormController(
    api: widget.api,
    location: widget.location,
    geocoder: widget.maps?.geocoder,
  );
  bool _reactivating = false;

  @override
  void dispose() {
    _nameFocus.dispose();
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
        // Tab goes from the search to the fields, and only then to the map
        // and the area: what HR types comes first.
        body: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (location case Location(isActive: false)) ...[
                FocusTraversalOrder(order: const NumericFocusOrder(0), child: _inactiveBand(context, idle)),
                const SizedBox(height: 20),
              ],
              if (_form.canSearch) ...[
                FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: AddressSearchField(
                    form: _form,
                    enabled: !_form.busy,
                    autofocus: location == null,
                    // The name is what is left to type.
                    onPicked: () {
                      if (_form.name.text.trim().isEmpty) _nameFocus.requestFocus();
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
              FocusTraversalOrder(
                order: const NumericFocusOrder(3),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_mapRadius),
                  child: SizedBox(height: _mapHeight(context), child: _map(context)),
                ),
              ),
              const SizedBox(height: 16),
              FocusTraversalOrder(
                order: const NumericFocusOrder(4),
                child: LocationAreaControl(
                  meters: _form.radiusMeters,
                  onChanged: _form.busy ? null : _form.setRadius,
                  flat: true,
                ),
              ),
              const SizedBox(height: 24),
              FocusTraversalOrder(order: const NumericFocusOrder(2), child: _fields(context)),
            ],
          ),
        ),
        // A thin line above the bottom row.
        footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
        leadingActions: [if (location case Location(isActive: true)) _deactivate(context, idle)],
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
            focusNode: _nameFocus,
            autofocus: !editing && !_form.canSearch,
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

  /// Quiet, at the left of the buttons; the question that follows says what
  /// deactivating does.
  Widget _deactivate(BuildContext context, bool idle) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: JitanColors.errorStrong,
      padding: const EdgeInsets.symmetric(horizontal: 4),
    ),
    onPressed: idle ? () => Navigator.of(context).pop(const LocationDeactivateChosen()) : null,
    child: Text(
      context.t(AdminTextKeys.locationDeactivate),
      style: JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.errorStrong),
    ),
  );

  /// That the location is inactive, in a calm band with Reactivate (as on an
  /// employee).
  Widget _inactiveBand(BuildContext context, bool idle) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(color: JitanColors.tableHeader, borderRadius: BorderRadius.circular(12)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(context.t(AdminTextKeys.locationInactiveTitle), style: JitanTextStyles.tableCellStrong),
              Text(
                context.t(AdminTextKeys.locationInactiveNote),
                style: JitanTextStyles.tableCell.copyWith(fontSize: 12, color: JitanColors.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: idle ? _reactivate : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: JitanColors.ink,
            backgroundColor: JitanColors.surface,
            side: const BorderSide(color: JitanColors.inputBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            context.t(AdminTextKeys.locationReactivate),
            style: JitanTextStyles.tableCell.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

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

  Widget _map(BuildContext context) => LocationMapPanel(
    form: _form,
    maps: widget.maps,
    busy: _form.busy,
    showClose: false,
    showArea: false,
    searchOffered: _form.canSearch,
  );
}
