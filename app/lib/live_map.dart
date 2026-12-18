import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'feed.dart';
import 'geo.dart';
import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

Direction dirOf(Pickup? p) => p?.direction == 'back' ? Direction.back : Direction.go;
Direction dirNamed(String d) => d == 'back' ? Direction.back : Direction.go;

/// Speed shown for a bus, or used for estimates.
double speedOf(Bus b) => (b.speedKmh != null && b.speedKmh! >= 8) ? b.speedKmh! : fallbackSpeedKmh;

/// Map layers shared by the Live map and the mini map on Home.
List<Widget> routeLayers({
  required RouteModel model,
  required Direction direction,
  required List<Bus> buses,
  required bool dark,
  LatLng? pickup,
  bool labels = true,
  void Function(PlacedBus)? onBusTap,
}) {
  final routeColor = dark ? const Color(0xFFE9EBE5) : GB.ink;
  final line = model.line(direction);
  final placed = [for (final b in buses) model.place(b)].whereType<PlacedBus>().toList();

  // Lime stretch: from the next bus coming to the pickup, to the pickup.
  List<LatLng> ahead = [];
  if (pickup != null) {
    final target = line.project(pickup);
    final etas = model.etasTo(pickup, direction, buses);
    if (target != null) {
      final from = etas.isNotEmpty ? etas.first.bus.projection.along : math.max(0.0, target.along - 1500);
      ahead = line.slice(from, target.along);
    }
  }

  return [
    PolylineLayer(
      polylines: [
        Polyline(
          points: model.line(direction == Direction.go ? Direction.back : Direction.go).points,
          color: routeColor.withValues(alpha: 0.18),
          strokeWidth: 4,
        ),
        Polyline(points: line.points, color: routeColor, strokeWidth: 5),
        if (ahead.length > 1)
          Polyline(points: ahead, color: GB.accent, strokeWidth: 7, borderColor: dark ? Colors.transparent : GB.ink, borderStrokeWidth: dark ? 0 : 1),
      ],
    ),
    MarkerLayer(
      markers: [
        for (final (s, _) in model.landmarks(direction))
          Marker(
            point: s.point,
            width: labels ? 130 : 12,
            height: 14,
            alignment: labels ? const Alignment(0.82, 0) : Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: GB.ink, width: 2.5),
                  ),
                ),
                if (labels) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      stationLabel(s),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: dark ? Colors.white : GB.ink,
                        shadows: [
                          for (final o in const [Offset(1, 1), Offset(-1, -1), Offset(1, -1), Offset(-1, 1)])
                            Shadow(color: dark ? GB.ink : GB.mapLight, offset: o),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        if (pickup != null)
          Marker(
            point: line.project(pickup)?.point ?? pickup,
            width: 30,
            height: 30,
            child: Semantics(
              label: 'Your stop',
              child: Container(
                decoration: BoxDecoration(
                  color: GB.ink,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: const Center(child: CircleAvatar(radius: 5, backgroundColor: GB.accent)),
              ),
            ),
          ),
        for (final p in placed)
          Marker(
            point: p.bus.point,
            width: 42,
            height: 42,
            child: BusDot(placed: p, destination: model.destination(p.direction), onTap: onBusTap == null ? null : () => onBusTap(p)),
          ),
      ],
    ),
  ];
}

/// A bus: lime = towards the route's end (Nasr City on G1), black = towards October.
/// The arrow points the way it is driving.
class BusDot extends StatelessWidget {
  const BusDot({super.key, required this.placed, required this.destination, this.onTap, this.size = 40});
  final PlacedBus placed;
  final String destination;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final toEnd = placed.direction == Direction.go;
    final heading = placed.bus.heading ?? placed.projection.bearing;
    return Semantics(
      button: onTap != null,
      label: 'Bus to $destination, heading ${heading.round()} degrees',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: toEnd ? GB.accent : GB.ink,
            shape: BoxShape.circle,
            border: Border.all(color: toEnd ? GB.ink : Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Color(0x40111311), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Transform.rotate(
            angle: heading * math.pi / 180,
            child: Icon(Icons.navigation, size: size * 0.5, color: toEnd ? GB.ink : GB.accent),
          ),
        ),
      ),
    );
  }
}

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key, this.showTiles = true});
  final bool showTiles;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final _map = MapController();
  Direction? _direction;

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final model = feed.routeFor(prefs.line);
        final pickup = prefs.pickup;
        final direction = _direction ?? dirNamed(prefs.tripDirection());
        final dark = Theme.of(context).brightness == Brightness.dark;
        final top = MediaQuery.of(context).padding.top;

        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: dark ? const Color(0xFF1A1C19) : GB.mapLight,
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: pickup?.point ?? const LatLng(30.03, 31.2),
                    initialZoom: pickup != null ? 13.5 : 11,
                    onLongPress: model == null ? null : (_, point) => _confirmPickup(context, prefs, model, point, direction),
                  ),
                  children: [
                    if (widget.showTiles)
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.salmaal.greenbus',
                        tileBuilder: dark ? darkModeTileBuilder : _softTiles,
                      ),
                    if (model != null)
                      ...routeLayers(
                        model: model,
                        direction: direction,
                        buses: feed.buses,
                        dark: dark,
                        pickup: pickup?.point,
                        onBusTap: (p) => showBusDetail(context, model, p),
                      ),
                    if (widget.showTiles) SimpleAttributionLayer.singleLink(text: '© OpenStreetMap'),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: top + 10,
              child: Row(
                children: [
                  SquareButton(
                    icon: Icons.swap_horiz,
                    label: 'Switch line, now ${prefs.line}',
                    onTap: () => prefs.setLine(prefs.line == 'G1' ? 'G2' : 'G1'),
                    background: Colors.white,
                    color: GB.ink,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Center(child: FreshnessPill())),
                  const SizedBox(width: 8),
                  SquareButton(
                    icon: Icons.my_location,
                    label: pickup == null ? 'Show the whole route' : 'Centre on my stop',
                    background: Colors.white,
                    color: GB.ink,
                    onTap: () {
                      if (pickup != null) {
                        _map.move(pickup.point, 14);
                      } else if (model != null) {
                        _map.fitCamera(CameraFit.coordinates(coordinates: model.go.points, padding: const EdgeInsets.all(40)));
                      }
                    },
                  ),
                ],
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 104 + MediaQuery.of(context).padding.bottom,
              child: _DirectionSheet(model: model, feed: feed, prefs: prefs, direction: direction, onDirection: (d) => setState(() => _direction = d)),
            ),
          ],
        );
      },
    );
  }

  static Widget _softTiles(BuildContext context, Widget tile, TileImage image) => ColorFiltered(
    colorFilter: const ColorFilter.matrix([
      0.55, 0.3, 0.1, 0, 30, //
      0.2, 0.65, 0.1, 0, 30,
      0.2, 0.3, 0.45, 0, 30,
      0, 0, 0, 1, 0,
    ]),
    child: tile,
  );

  Future<void> _confirmPickup(BuildContext context, Prefs prefs, RouteModel model, LatLng point, Direction direction) async {
    final p = model.line(direction).project(point);
    if (p == null) return;
    if (p.offset > 600) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That spot is too far from the bus line. Press and hold on the route.')));
      return;
    }
    final near = model.nearestStation(p.point);
    final label = near == null ? 'on the route' : 'near ${stationLabel(near)}';
    await showGbSheet(
      context,
      title: 'Wait here?',
      builder: (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your stop $label, for buses to ${model.destination(direction)}.', style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 6),
            Text('The pin snapped to the bus line. Times will be counted to this spot.', style: TextStyle(fontSize: 14, color: sheetContext.gb.muted)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Save as my stop',
              onTap: () {
                prefs.addPickup(Pickup(label: label, point: p.point, direction: direction.name));
                Navigator.of(sheetContext).pop();
              },
            ),
          ],
        );
      },
    );
  }
}

class _DirectionSheet extends StatelessWidget {
  const _DirectionSheet({required this.model, required this.feed, required this.prefs, required this.direction, required this.onDirection});
  final RouteModel? model;
  final Feed feed;
  final Prefs prefs;
  final Direction direction;
  final ValueChanged<Direction> onDirection;

  @override
  Widget build(BuildContext context) {
    final m = model;
    final p = _SheetPalette.of(context);
    final muted = TextStyle(fontSize: 14, color: p.muted);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(GB.radius),
        boxShadow: p.light ? const [BoxShadow(color: Color(0x2E111311), blurRadius: 24, offset: Offset(0, 8))] : null,
      ),
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: GB.font, color: p.fg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (m == null)
              Padding(padding: const EdgeInsets.all(8), child: Text(feed.routesFailed ? 'Can\'t load the route. Retrying…' : 'Loading the route…'))
            else ...[
              _Tabs(model: m, direction: direction, onDirection: onDirection),
              const SizedBox(height: 12),
              ..._body(context, m, muted),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, RouteModel m, TextStyle muted) {
    final pickup = prefs.pickup;
    if (pickup == null) {
      return [
        const Text('Set your stop', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(child: Text('Press and hold on the route where you wait.', style: muted)),
            InfoButton(label: 'How stops work', color: _SheetPalette.of(context).muted, onTap: () => PickupGuide.show(context)),
          ],
        ),
      ];
    }
    final etas = m.etasTo(pickup.point, direction, feed.buses);
    if (etas.isEmpty) {
      return [
        Text('Next at your stop', style: muted),
        Text('No buses to ${m.destination(direction)} yet', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, height: 1.2)),
        const SizedBox(height: 4),
        Text('They appear here as soon as one is heading your way.', style: muted),
      ];
    }
    final next = etas.first;
    final bus = next.bus;
    final landmarks = m.landmarks(direction);
    final target = m.line(direction).project(pickup.point)!.along;
    final busAt = bus.projection.along;
    (Station, double)? passed;
    final ahead = <(Station, double)>[];
    for (final l in landmarks) {
      if (l.$2 <= busAt) passed = l;
      if (l.$2 > busAt && l.$2 < target - 150) ahead.add(l);
    }
    final near = m.nearestStation(bus.bus.point);
    final mPerMin = speedOf(bus.bus) * 1000 / 60;
    final speed = bus.bus.speedKmh?.round();
    final shown = ahead.length > 3 ? ahead.sublist(ahead.length - 3) : ahead; // the last few stops before the pickup
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Next at your stop', style: muted),
                ApproxText('≈${next.minutes} min', style: num(40, color: _SheetPalette.of(context).fg, height: 1)),
              ],
            ),
          ),
          if (speed != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('$speed km/h', style: num(20, color: _SheetPalette.of(context).fg)),
                Text('bus speed now', style: muted.copyWith(fontSize: 13)),
              ],
            ),
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        label: 'Stops ahead',
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (passed != null) _Stop(name: stationLabel(passed.$1), trailing: 'passed', state: _StopState.passed, above: _Line.none, below: _Line.solid),
            _Stop(
              name: near != null && near != passed?.$1 && !ahead.any((l) => l.$1 == near) ? 'Near ${stationLabel(near)}' : 'On the way',
              trailing: 'now',
              state: _StopState.bus,
              above: passed != null ? _Line.solid : _Line.none,
              below: _Line.dashed,
            ),
            if (ahead.length > shown.length)
              _Stop(name: '${ahead.length - shown.length} more', trailing: '', state: _StopState.more, above: _Line.dashed, below: _Line.dashed),
            for (final l in shown)
              _Stop(
                name: stationLabel(l.$1),
                trailing: '≈${((l.$2 - busAt) / mPerMin).round()} min',
                state: _StopState.next,
                above: _Line.dashed,
                below: _Line.dashed,
              ),
            _Stop(name: 'Your stop, ${pickup.label}', trailing: '≈${next.minutes} min', state: _StopState.pickup, above: _Line.dashed, below: _Line.none),
          ],
        ),
      ),
    ];
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.model, required this.direction, required this.onDirection});
  final RouteModel model;
  final Direction direction;
  final ValueChanged<Direction> onDirection;

  @override
  Widget build(BuildContext context) {
    final p = _SheetPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.tabBg, borderRadius: BorderRadius.circular(GB.pill)),
      child: Row(
        children: [
          for (final d in Direction.values)
            Expanded(
              child: Semantics(
                selected: d == direction,
                button: true,
                child: Material(
                  color: d == direction ? p.tabSel : Colors.transparent,
                  borderRadius: BorderRadius.circular(GB.pill),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(GB.pill),
                    onTap: () => onDirection(d),
                    child: SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(
                          '${model.route.line} to ${model.destination(d)}',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: d == direction ? FontWeight.w600 : FontWeight.w500,
                            color: d == direction ? p.tabSelFg : p.muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _StopState { passed, bus, more, next, pickup }

enum _Line { none, solid, dashed }

/// One row of the stops timeline: a thin solid accent line behind the bus, dotted ahead of it.
class _Stop extends StatelessWidget {
  const _Stop({required this.name, required this.trailing, required this.state, required this.above, required this.below});
  final String name;
  final String trailing;
  final _StopState state;
  final _Line above;
  final _Line below;

  @override
  Widget build(BuildContext context) {
    final p = _SheetPalette.of(context);
    final block = p.bg;
    final dot = switch (state) {
      _StopState.passed => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: p.solid, shape: BoxShape.circle),
      ),
      _StopState.bus => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: GB.accent,
          shape: BoxShape.circle,
          border: p.light ? Border.all(color: GB.ink, width: 2) : null,
          boxShadow: [BoxShadow(color: GB.accent.withValues(alpha: p.light ? 0.35 : 0.2), spreadRadius: 4)],
        ),
      ),
      _StopState.more => const SizedBox(width: 8, height: 8),
      _StopState.next => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: block,
          shape: BoxShape.circle,
          border: Border.all(color: p.muted, width: 1.5),
        ),
      ),
      _StopState.pickup => Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: block,
          shape: BoxShape.circle,
          border: Border.all(color: p.ring, width: 2.5),
        ),
      ),
    };
    final strong = state == _StopState.bus || state == _StopState.pickup;
    final dim = state == _StopState.passed || state == _StopState.more;
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 30,
            child: CustomPaint(
              painter: _TimelinePainter(above, below, p.solid, p.dash),
              child: Center(child: dot),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: strong ? FontWeight.w600 : FontWeight.w400, color: dim ? p.muted : p.fg),
                  ),
                ),
                if (state == _StopState.bus) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(6)),
                    child: const Text(
                      'BUS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: GB.ink),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ApproxText(
            trailing,
            style: num(13, weight: strong ? FontWeight.w600 : FontWeight.w400, color: state == _StopState.pickup ? p.fg : p.muted),
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.above, this.below, this.solid, this.dash);
  final _Line above;
  final _Line below;
  final Color solid;
  final Color dash;

  void _segment(Canvas canvas, double x, double y0, double y1, _Line kind) {
    if (kind == _Line.none) return;
    if (kind == _Line.solid) {
      canvas.drawRect(Rect.fromLTRB(x - 1, y0, x + 1, y1), Paint()..color = solid);
      return;
    }
    final paint = Paint()..color = dash;
    for (var y = y0; y < y1; y += 6) {
      canvas.drawRect(Rect.fromLTRB(x - 1, y, x + 1, (y + 3).clamp(y0, y1)), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    _segment(canvas, x, 0, size.height / 2, above);
    _segment(canvas, x, size.height / 2, size.height, below);
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => old.above != above || old.below != below || old.solid != solid || old.dash != dash;
}

/// Bus details: where it is, how fresh, when it reaches your pickup.
Future<void> showBusDetail(BuildContext context, RouteModel model, PlacedBus p) {
  final scope = AppScope.of(context);
  return showGbSheet(
    context,
    title: 'Bus to ${model.destination(p.direction)}',
    builder: (sheetContext) {
      return ListenableBuilder(
        listenable: Listenable.merge([scope.feed, scope.prefs]),
        builder: (context, _) {
          final near = model.nearestStation(p.bus.point);
          final pickup = scope.prefs.pickup;
          Eta? eta;
          if (pickup != null) {
            for (final e in model.etasTo(pickup.point, p.direction, scope.feed.buses)) {
              if (e.bus.bus.key == p.bus.key) eta = e;
            }
          }
          final speed = p.bus.speedKmh;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${near == null ? 'On the route' : 'Now near ${stationLabel(near)}'}${speed != null ? ', moving ${speed.round()} km/h' : ''}',
                style: const TextStyle(fontSize: 17),
              ),
              const SizedBox(height: 8),
              const Align(alignment: Alignment.centerLeft, child: FreshnessPill()),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(GB.radius)),
                child: eta == null
                    ? Text(
                        pickup == null ? 'Set a stop to see when it reaches you' : 'This bus has passed your stop or goes the other way',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: GB.ink),
                      )
                    : ApproxText('At your stop in ≈${eta.minutes} min', style: num(21, color: GB.ink)),
              ),
              const SizedBox(height: 14),
              const NoteBox(
                title: 'Coming with the phone app',
                text: 'Alerts and following a bus on the Lock Screen will work in the iPhone and Android app.',
                icon: Icons.phone_iphone,
              ),
            ],
          );
        },
      );
    },
  );
}

/// Colours of the Live map's bottom sheet: black in dark mode, white with a shadow in light mode.
class _SheetPalette {
  const _SheetPalette._(this.light);
  final bool light;
  factory _SheetPalette.of(BuildContext context) => _SheetPalette._(Theme.of(context).brightness == Brightness.light);

  Color get bg => light ? Colors.white : const Color(0xFF191B18);
  Color get fg => light ? GB.ink : Colors.white;
  Color get muted => light ? GB.muted : GB.mutedOnInk;
  Color get tabBg => light ? GB.grey : const Color(0xFF262924);
  Color get tabSel => light ? GB.ink : GB.accent;
  Color get tabSelFg => light ? Colors.white : GB.ink;
  Color get solid => light ? GB.ink : GB.accent; // line behind the bus, passed dots
  Color get dash => light ? const Color(0xFFC9CCC4) : GB.inkLine;
  Color get ring => light ? GB.ink : Colors.white; // the stop's ring
}
