import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:jitan_models/jitan_models.dart';
import 'package:jitan_ui/jitan_ui.dart';
import 'package:latlong2/latlong.dart';

import 'address_geocoder.dart';
import 'location_map_fit.dart';

/// Builds the map of the location dialog.
typedef LocationMapBuilder = Widget Function(GeoPoint? point, int radiusMeters, ValueChanged<GeoPoint> onPointChanged);

/// The map and address search; `null` in [AdminServices] when the build has
/// no Mapbox token.
class LocationMaps {
  const LocationMaps({required this.map, required this.geocoder});

  factory LocationMaps.mapbox(String token) => LocationMaps(
    map: (point, radius, onChanged) =>
        LocationMap(token: token, point: point, radiusMeters: radius, onPointChanged: onChanged),
    geocoder: AddressGeocoder(token),
  );

  final LocationMapBuilder map;
  final AddressGeocoder geocoder;
}

/// A Mapbox map with the area and its pin. Dragging the pin or clicking the
/// map moves it; a new [point] from outside (the address) moves the map.
///
/// The whole area always shows: the map opens with room for the widest area,
/// holds still while the area changes, and follows when the map's size
/// changes or the pin or the area leaves the view.
class LocationMap extends StatefulWidget {
  const LocationMap({
    super.key,
    required this.token,
    required this.point,
    required this.radiusMeters,
    required this.onPointChanged,
  });

  final String token;
  final GeoPoint? point;
  final int radiusMeters;
  final ValueChanged<GeoPoint> onPointChanged;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  /// Before any pin: the whole of Belgium, where the first companies are.
  static const _startCentre = LatLng(50.6, 4.6);
  static const _startZoom = 7.0;

  final _map = MapController();
  bool _ready = false;
  Size _size = Size.zero;

  /// The pin's last position set here, so only an outside change moves the map.
  LatLng? _own;

  static LatLng? _toLatLng(GeoPoint? point) => point == null ? null : LatLng(point.latitude, point.longitude);

  void _place(LatLng at) {
    _own = at;
    widget.onPointChanged(GeoPoint(latitude: at.latitude, longitude: at.longitude));
  }

  /// Room for the widest area HR can choose, so the map holds still while
  /// the slider moves and the circle is seen to grow and shrink. A wider
  /// area from before the limit gets the room it needs.
  double _fit(LatLng at) => LocationMapFit.zoomFor(
    latitude: at.latitude,
    radiusMeters: math.max(widget.radiusMeters, LocationRequest.maxRadiusMeters),
    size: _size,
  );

  /// The pin in the middle, as close as the whole area allows.
  void _show(LatLng at) => _map.move(at, _fit(at));

  bool _areaInView(LatLng at) {
    final camera = _map.camera;
    final centre = camera.latLngToScreenOffset(at);
    final radius = widget.radiusMeters / LocationMapFit.metersPerPixel(at.latitude, camera.zoom);
    final size = camera.nonRotatedSize;
    return centre.dx - radius >= 0 &&
        centre.dy - radius >= 0 &&
        centre.dx + radius <= size.width &&
        centre.dy + radius <= size.height;
  }

  /// Where the pointer took hold of the pin, measured from its middle, so
  /// the pin doesn't jump under the pointer.
  Offset _hold = Offset.zero;
  bool _dragging = false;

  Offset _onMap(Offset global) {
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(global);
    // The pin stays on the map when the pointer leaves it.
    return Offset(local.dx.clamp(0, box.size.width), local.dy.clamp(0, box.size.height));
  }

  void _grab(Offset global) {
    final at = _toLatLng(widget.point);
    if (at == null) return;
    _hold = _onMap(global) - _map.camera.latLngToScreenOffset(at);
    setState(() => _dragging = true);
  }

  /// The pin follows the pointer itself, not its steps: nothing is lost
  /// when several movements arrive before the next frame.
  void _drag(Offset global) {
    if (_dragging) _place(_map.camera.screenOffsetToLatLng(_onMap(global) - _hold));
  }

  void _drop() {
    if (!_dragging) return;
    setState(() => _dragging = false);
    _settle();
  }

  /// After HR moved the pin: the map follows only when the area left the view.
  void _settle() {
    final at = _own;
    if (at != null && _ready && !_areaInView(at)) _show(at);
  }

  @override
  void didUpdateWidget(LocationMap old) {
    super.didUpdateWidget(old);
    final point = _toLatLng(widget.point);
    if (point == null || !_ready) return;
    if (point != _own) {
      _own = point;
      _show(point);
    } else if (old.radiusMeters != widget.radiusMeters && !_areaInView(point)) {
      // Only when HR had zoomed in and the area no longer fits.
      _show(point);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _toLatLng(widget.point);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size != _size) {
          final resized = _size != Size.zero;
          _size = size;
          if (resized && point != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _ready) _show(point);
            });
          }
        }
        return _mapOf(context, point);
      },
    );
  }

  Widget _mapOf(BuildContext context, LatLng? point) {
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: point ?? _startCentre,
        initialZoom: point == null ? _startZoom : _fit(point),
        backgroundColor: JitanColors.warmWhite,
        // The keyboard stays with the form: the map would take the focus on opening.
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          keyboardOptions: KeyboardOptions.disabled(),
        ),
        onMapReady: () => _ready = true,
        onTap: (_, at) {
          _place(at);
          _settle();
        },
      ),
      children: [
        TileLayer(
          urlTemplate:
              'https://api.mapbox.com/styles/v1/mapbox/light-v11/tiles/512/{z}/{x}/{y}{r}?access_token={token}',
          additionalOptions: {'token': widget.token},
          tileDimension: 512,
          zoomOffset: -1,
          retinaMode: RetinaMode.isHighDensity(context),
          userAgentPackageName: 'com.axongroup.jitan.admin_web',
        ),
        if (point != null) ...[
          CircleLayer(
            circles: [
              CircleMarker(
                point: point,
                radius: widget.radiusMeters.toDouble(),
                useRadiusInMeter: true,
                color: JitanColors.vermilion.withValues(alpha: 0.1),
                borderColor: JitanColors.vermilion,
                borderStrokeWidth: 1.5,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: _Pin.reach,
                height: _Pin.reach,
                child: _Pin(dragging: _dragging, onGrabbed: _grab, onDragged: _drag, onDropped: _drop),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The draggable pin: a vermilion dot with a white ring, a little larger
/// under the pointer and while it is held.
///
/// The pin takes the pointer the moment it is pressed. The map moves on the
/// first pixel of a drag, sooner than an ordinary drag on the pin is
/// recognised, so without this the map slid away under the pin.
class _Pin extends StatefulWidget {
  const _Pin({required this.dragging, required this.onGrabbed, required this.onDragged, required this.onDropped});

  /// How far around the dot the pin can be taken hold of.
  static const reach = 56.0;
  static const _dot = 22.0;
  static const _dotHeld = 26.0;

  final bool dragging;

  /// Where on the screen the pointer is.
  final ValueChanged<Offset> onGrabbed;
  final ValueChanged<Offset> onDragged;
  final VoidCallback onDropped;

  @override
  State<_Pin> createState() => _PinState();
}

class _PinState extends State<_Pin> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.dragging || _hovered ? _Pin._dotHeld : _Pin._dot;
    return MouseRegion(
      cursor: widget.dragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          _PinDragRecognizer: GestureRecognizerFactoryWithHandlers<_PinDragRecognizer>(
            _PinDragRecognizer.new,
            (recognizer) => recognizer
              ..dragStartBehavior = DragStartBehavior.down
              ..onDown = ((details) => widget.onGrabbed(details.globalPosition))
              ..onUpdate = ((details) => widget.onDragged(details.globalPosition))
              ..onEnd = ((_) => widget.onDropped())
              ..onCancel = widget.onDropped,
          ),
        },
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: JitanColors.vermilion,
              shape: BoxShape.circle,
              border: Border.all(color: JitanColors.surface, width: 4),
              boxShadow: [
                BoxShadow(
                  color: Color(widget.dragging ? 0x4D000000 : 0x33000000),
                  blurRadius: widget.dragging ? 12 : 6,
                  offset: Offset(0, widget.dragging ? 4 : 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A drag that wins as soon as the pin is pressed, before the map's own.
class _PinDragRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
