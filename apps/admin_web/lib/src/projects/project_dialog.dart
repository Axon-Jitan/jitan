import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jitan_api_client/jitan_api_client.dart';
import 'package:jitan_core/jitan_core.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';

import '../common/api_failure_text.dart';
import '../l10n/admin_text_keys.dart';
import '../locations/address_search_field.dart';
import '../locations/location_area_control.dart';
import '../locations/location_form_controller.dart';
import '../locations/location_map.dart';
import '../locations/location_map_panel.dart';
import 'project_workshop_map.dart';

/// Opens Add project, or Edit project for [projectId]. Returns `true` when
/// something was saved.
Future<bool> showProjectDialog(
  BuildContext context, {
  required ProjectsApi api,
  required LocationsApi locationsApi,
  required LocationMaps? maps,
  int? projectId,
}) async =>
    await showJitanSidePanel<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => ProjectDialog(api: api, locationsApi: locationsApi, maps: maps, projectId: projectId),
    ) ??
    false;

/// Figma `HR / Projects V3`: a project at a client site (`1706:2`), Add
/// project (`1706:180`), inactive (`1706:365`). The kind is chosen when
/// adding and said under the name after that. A client site has the address
/// search, the map with its pin and area, and the address; our workshop has
/// the workshop on the map and its choice. Save waits for a change;
/// Deactivate asks first (`1562:605`); an inactive project says so in a band
/// with Reactivate, which does not ask.
class ProjectDialog extends StatefulWidget {
  const ProjectDialog({super.key, required this.api, required this.locationsApi, required this.maps, this.projectId});

  final ProjectsApi api;
  final LocationsApi locationsApi;
  final LocationMaps? maps;
  final int? projectId;

  @override
  State<ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<ProjectDialog> {
  static const _workshopMapHeight = 240.0;
  static const _mapMinHeight = 180.0;
  static const _mapMaxHeight = 480.0;
  static const _mapRadius = 16.0;

  /// What a client site's panel holds besides its map: the title, the area,
  /// the fields and the buttons; then what only some panels have.
  static const _restHeight = 579.0;
  static const _kindHeight = 58.0;
  static const _searchHeight = 60.0;
  static const _inactiveBandHeight = 84.0;

  final _sapFocus = FocusNode();

  bool get _inactive => _details?.summary.isActive == false;

  /// A client site's map takes the height the window has left.
  double _siteMapHeight(BuildContext context) {
    final rest =
        _restHeight +
        (_editing ? 0 : _kindHeight) +
        ((_site?.canSearch ?? false) ? _searchHeight : 0) +
        (_inactive ? _inactiveBandHeight : 0);
    return (MediaQuery.sizeOf(context).height - rest).clamp(_mapMinHeight, _mapMaxHeight);
  }

  final _sap = TextEditingController();
  final _name = TextEditingController();
  LocationFormController? _site;
  ProjectDetails? _details;
  List<Location> _workshops = const [];
  bool _clientSite = true;
  int? _workshopId;
  bool _loading = true;
  bool _busy = false;

  /// Something was saved (deactivated, reactivated): the list reloads.
  bool _saved = false;
  ApiClientException? _failure;
  final _errors = <String, String>{};

  bool get _editing => widget.projectId != null;

  @override
  void initState() {
    super.initState();
    _sap.addListener(_refresh);
    _name.addListener(_refresh);
    _load();
  }

  @override
  void dispose() {
    _sapFocus.dispose();
    _sap.dispose();
    _name.dispose();
    _site?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final workshops = [
        for (final l in await widget.locationsApi.list())
          if (l.isActive && l.point != null) l,
      ];
      final id = widget.projectId;
      final details = id == null ? null : await widget.api.find(id);
      if (!mounted) return;
      setState(() {
        _workshops = workshops;
        _details = details;
        _sap.text = details?.summary.sapNumber ?? '';
        _name.text = details?.summary.name ?? '';
        _clientSite = details?.summary.isClientSite ?? true;
        _workshopId = details?.workshopId ?? (workshops.length == 1 ? workshops.single.id : null);
        _site = LocationFormController(
          api: widget.locationsApi,
          location: details?.site,
          geocoder: widget.maps?.geocoder,
        )..addListener(_refresh);
        _loading = false;
      });
    } on ApiClientException catch (e) {
      if (mounted) {
        setState(() {
          _failure = e;
          _loading = false;
        });
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  bool get _canSave {
    if (_busy || _sap.text.trim().isEmpty || _name.text.trim().isEmpty) return false;
    return _clientSite ? _site?.hasPlace ?? false : _workshopId != null;
  }

  /// Something differs from the stored project (always true when adding).
  bool get _changed {
    final details = _details;
    if (details == null) return true;
    if (_sap.text.trim() != details.summary.sapNumber.trim() || _name.text.trim() != details.summary.name.trim()) return true;
    return _clientSite ? _site?.changed ?? false : _workshopId != details.workshopId;
  }

  Location? get _workshop => _workshops.where((w) => w.id == _workshopId).firstOrNull;

  Future<void> _save() async {
    final sap = _sap.text, name = _name.text;
    final site = _clientSite ? _site?.request(ProjectRequest.fullName(sap.trim(), name.trim())) : null;
    final request = ProjectRequest(
      sapNumber: sap,
      name: name,
      site: site,
      workshopId: _clientSite ? null : _workshopId,
    );
    setState(() {
      _busy = true;
      _failure = null;
      _errors.clear();
    });
    try {
      final id = widget.projectId;
      final saved = id == null ? await widget.api.create(request) : await widget.api.update(id, request);
      if (!mounted) return;
      showJitanToast(
        context,
        context.t(
          id == null ? AdminTextKeys.projectAdded : AdminTextKeys.projectSaved,
          args: {'project': saved.summary.fullName},
        ),
      );
      Navigator.of(context).pop(true);
    } on ApiClientException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        switch (e.error) {
          case ApiError(code: ApiErrorCode.duplicateLocationName):
            _errors[ProjectRequest.fieldName] = AdminTextKeys.projectErrorNameTaken;
          case ApiError(code: ApiErrorCode.validationFailed, field: ProjectRequest.fieldSapNumber):
            _errors[ProjectRequest.fieldSapNumber] = AdminTextKeys.projectErrorSapNumber;
          case ApiError(code: ApiErrorCode.validationFailed, field: ProjectRequest.fieldName):
            _errors[ProjectRequest.fieldName] = AdminTextKeys.projectErrorName;
          case ApiError(code: ApiErrorCode.validationFailed, field: ProjectRequest.fieldWorkshop):
            _errors[ProjectRequest.fieldWorkshop] = AdminTextKeys.projectErrorWorkshop;
          default:
            _failure = e;
        }
      });
    }
  }

  /// Deactivate (after asking) or Reactivate; said once the server
  /// confirmed, and the pop-up closes.
  Future<void> _toggleActive() async {
    final details = _details!;
    final active = details.summary.isActive;
    if (active && !await confirmProjectDeactivate(context, details.summary)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final id = details.summary.id;
      final saved = active ? await widget.api.deactivate(id) : await widget.api.reactivate(id);
      if (!mounted) return;
      _saved = true;
      showJitanToast(
        context,
        context.t(
          active ? AdminTextKeys.projectDeactivated : AdminTextKeys.projectReactivated,
          args: {'project': saved.summary.fullName},
        ),
      );
      Navigator.of(context).pop(true);
    } on ApiClientException catch (e) {
      if (mounted) {
        setState(() {
          _failure = e;
          _busy = false;
        });
      }
    }
  }

  String? _error(String field) {
    final key = _errors[field];
    return key == null ? null : context.t(key);
  }

  /// The side panel (Figma "HR / Projects V2 — … — side panel", 2026-12-11):
  /// the kind first, then the map (the client site's pin and area, or the
  /// workshop's), the fields, and the buttons at the bottom.
  @override
  Widget build(BuildContext context) {
    final site = _site;
    final idle = !_busy && !_loading;
    final enabled = idle;
    final (title, subtitle) = _heading(context);
    final clientSite = _clientSite && site != null;
    final searching = clientSite && site.canSearch;
    final Widget map = clientSite
        ? LocationMapPanel(
            form: site,
            maps: widget.maps,
            busy: _busy,
            showClose: false,
            showArea: false,
            searchOffered: searching,
          )
        : ProjectWorkshopMap(workshop: _workshop, maps: widget.maps);
    return JitanSidePanel(
      title: title,
      subtitle: subtitle,
      onClose: idle ? () => Navigator.of(context).pop(_saved) : null,
      body: _loading
          ? JitanLoadingState(label: context.t(AdminTextKeys.projectsLoading))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_inactive) ...[
                  JitanInactiveBand(
                    title: context.t(AdminTextKeys.projectInactiveTitle),
                    note: context.t(AdminTextKeys.projectInactiveNote),
                    actionLabel: context.t(AdminTextKeys.projectReactivate),
                    onAction: idle ? _toggleActive : null,
                  ),
                  const SizedBox(height: 20),
                ],
                // The kind is chosen once: after that the line under the name says it.
                if (!_editing) ...[
                  JitanSegmentedSwitch<bool>(
                    options: [
                      (true, context.t(AdminTextKeys.projectKindClient)),
                      (false, context.t(AdminTextKeys.projectKindWorkshop)),
                    ],
                    value: _clientSite,
                    onChanged: enabled ? (client) => setState(() => _clientSite = client) : null,
                  ),
                  const SizedBox(height: 16),
                ],
                if (searching) ...[
                  AddressSearchField(
                    form: site,
                    enabled: enabled,
                    // The number and the name are what is left to type.
                    onPicked: () {
                      if (_sap.text.trim().isEmpty) _sapFocus.requestFocus();
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                ClipRRect(
                  borderRadius: BorderRadius.circular(_mapRadius),
                  child: SizedBox(height: clientSite ? _siteMapHeight(context) : _workshopMapHeight, child: map),
                ),
                if (clientSite) ...[
                  const SizedBox(height: 16),
                  LocationAreaControl(meters: site.radiusMeters, onChanged: _busy ? null : site.setRadius, flat: true),
                ],
                const SizedBox(height: 24),
                _fields(context),
              ],
            ),
      footer: const Divider(height: 1, thickness: 1, color: JitanColors.inputBorder),
      leadingActions: [?_quiet(context, idle)],
      actions: _buttons(context, idle),
    );
  }

  /// "P-1063 Warehouse upgrade" and its status when editing; the kind's
  /// sentence when adding.
  (String, String) _heading(BuildContext context) {
    final details = _details;
    if (details == null) {
      return (
        context.t(AdminTextKeys.projectAddTitle),
        context.t(_clientSite ? AdminTextKeys.projectClientText : AdminTextKeys.projectWorkshopText),
      );
    }
    final active = details.summary.isActive;
    return (
      details.summary.fullName,
      context.t(
        active ? AdminTextKeys.projectStatusActiveLine : AdminTextKeys.projectStatusInactiveLine,
        args: {'kind': context.t(_clientSite ? AdminTextKeys.projectKindClient : AdminTextKeys.projectKindWorkshop)},
      ),
    );
  }

  Widget _fields(BuildContext context) {
    final enabled = !_busy && !_loading;
    final site = _site;
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: JitanTextField(
                    label: context.t(AdminTextKeys.projectSapNumber),
                    controller: _sap,
                    enabled: enabled,
                    focusNode: _sapFocus,
                    autofocus: !_editing,
                    maxLength: ProjectRequest.maxSapNumberLength,
                    errorText: _error(ProjectRequest.fieldSapNumber),
                    inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: JitanTextField(
                    label: context.t(AdminTextKeys.projectName),
                    controller: _name,
                    enabled: enabled,
                    maxLength: ProjectRequest.maxFullNameLength,
                    errorText: _error(ProjectRequest.fieldName),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_clientSite && site != null)
              ..._address(context, site, enabled)
            else ...[
              JitanSelectField<int>(
                label: context.t(AdminTextKeys.projectWorkshop),
                value: _workshopId,
                hintText: context.t(AdminTextKeys.projectChoose),
                errorText: _error(ProjectRequest.fieldWorkshop),
                options: [for (final w in _workshops) JitanSelectOption(value: w.id, label: w.name)],
                onChanged: enabled ? (id) => setState(() => _workshopId = id) : null,
              ),
              const SizedBox(height: 10),
              Text(
                context.t(AdminTextKeys.projectWorkshopHint),
                style: JitanTextStyles.stateMessage.copyWith(fontSize: 12),
              ),
            ],
          ],
          if (_failure case final failure?) ...[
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

  /// The client site's address: the Add location fields (Figma `1465:301`).
  List<Widget> _address(BuildContext context, LocationFormController site, bool enabled) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: JitanTextField(
            label: context.t(AdminTextKeys.locationFieldStreet),
            controller: site.street,
            enabled: enabled,
            maxLength: LocationRequest.maxStreetLength,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 72,
          child: JitanTextField(
            label: context.t(AdminTextKeys.locationFieldNumber),
            controller: site.number,
            enabled: enabled,
            maxLength: LocationRequest.maxNumberLength,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 64,
          child: JitanTextField(
            label: context.t(AdminTextKeys.locationFieldBox),
            controller: site.box,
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
            controller: site.zipcode,
            enabled: enabled,
            maxLength: LocationRequest.maxZipcodeLength,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: JitanTextField(
            label: context.t(AdminTextKeys.locationFieldCity),
            controller: site.city,
            enabled: enabled,
            maxLength: LocationRequest.maxCityLength,
          ),
        ),
      ],
    ),
  ];

  /// Deactivate, quiet and red at the left of the buttons; an inactive
  /// project has Reactivate in its band.
  Widget? _quiet(BuildContext context, bool idle) {
    if (_details?.summary.isActive != true) return null;
    return TextButton(
      style: TextButton.styleFrom(
        foregroundColor: JitanColors.errorStrong,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        minimumSize: Size.zero,
      ),
      onPressed: idle ? _toggleActive : null,
      child: Text(
        context.t(AdminTextKeys.projectDeactivate),
        style: JitanTextStyles.tableCellStrong.copyWith(color: JitanColors.errorStrong),
      ),
    );
  }

  List<Widget> _buttons(BuildContext context, bool idle) => [
    JitanSecondaryButton(
      label: context.t(CommonTextKeys.cancel),
      onPressed: idle ? () => Navigator.of(context).pop(_saved) : null,
    ),
    JitanPrimaryButton(
      label: context.t(_editing ? AdminTextKeys.projectSave : AdminTextKeys.projectCreate),
      busy: _busy,
      onPressed: _canSave && _changed && idle ? _save : null,
    ),
  ];
}

/// Figma "Deactivate?" (`1562:605`): one plain question; `true` to go ahead.
Future<bool> confirmProjectDeactivate(BuildContext context, ProjectSummary project) async =>
    await showJitanModal<bool>(
      context,
      builder: (dialog) => JitanModal(
        width: 440,
        title: dialog.t(AdminTextKeys.projectDeactivateTitle, args: {'project': project.fullName}),
        subtitle: dialog.t(AdminTextKeys.projectDeactivateText),
        actions: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 10,
            children: [
              JitanSecondaryButton(
                label: dialog.t(CommonTextKeys.cancel),
                onPressed: () => Navigator.of(dialog).pop(false),
              ),
              JitanPrimaryButton(
                label: dialog.t(AdminTextKeys.projectDeactivate),
                color: JitanColors.errorStrong,
                onPressed: () => Navigator.of(dialog).pop(true),
              ),
            ],
          ),
        ],
      ),
    ) ??
    false;
