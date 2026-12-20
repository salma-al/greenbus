import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'alerts.dart';
import 'api.dart';
import 'feed.dart';
import 'geo.dart';
import 'places.dart';
import 'prefs.dart';
import 'set_stop.dart';
import 'theme.dart';
import 'timeline.dart';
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

  // Green stretch: from the next bus coming to the pickup, to the pickup.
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

/// A bus: green = towards the route's end (Nasr City on G1), black = towards October.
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

/// The base map: OpenStreetMap's free tiles with a soft filter in light mode and a dark filter in dark mode.
/// (CARTO's styles now need an API key, so they are not used.) To change the map, change only this function.
Widget mapTiles(BuildContext context, bool dark) => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: 'com.salmaal.greenbus',
  tileBuilder: dark ? darkModeTileBuilder : _softTiles,
);

Widget _softTiles(BuildContext context, Widget tile, TileImage image) => ColorFiltered(
  colorFilter: const ColorFilter.matrix([
    0.55, 0.3, 0.1, 0, 30, //
    0.2, 0.65, 0.1, 0, 30,
    0.2, 0.3, 0.45, 0, 30,
    0, 0, 0, 1, 0,
  ]),
  child: tile,
);

Widget mapAttribution() => SimpleAttributionLayer.singleLink(text: '© OpenStreetMap contributors');

class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({super.key, this.showTiles = true});
  final bool showTiles;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final _map = MapController();
  Direction? _direction;
  Prefs? _prefs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prefs = AppScope.of(context).prefs;
    if (_prefs == prefs) return;
    _prefs?.mapHint.removeListener(_showHint);
    _prefs?.setStopRequest.removeListener(_openSetStop);
    _prefs = prefs
      ..mapHint.addListener(_showHint)
      ..setStopRequest.addListener(_openSetStop);
  }

  void _showHint() {
    final text = _prefs?.mapHint.value;
    if (text == null || !mounted) return;
    _prefs!.mapHint.value = null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 7)));
  }

  void _openSetStop() {
    final model = AppScope.of(context).feed.routeFor(_prefs!.line);
    if (!mounted || model == null) return;
    SetStopScreen.open(context, model: model, prefs: _prefs!, work: _prefs!.setStopWork, showTiles: widget.showTiles);
  }

  @override
  void dispose() {
    _prefs?.setStopRequest.removeListener(_openSetStop);
    _prefs?.mapHint.removeListener(_showHint);
    super.dispose();
  }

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
                    if (widget.showTiles) mapTiles(context, dark),
                    if (model != null)
                      ...routeLayers(
                        model: model,
                        direction: direction,
                        buses: feed.buses,
                        dark: dark,
                        pickup: pickup?.point,
                        onBusTap: (p) => showBusDetail(context, model, p),
                      ),
                    MarkerLayer(
                      markers: [
                        for (final (stop, icon) in [(prefs.homeStop, Symbols.home), (prefs.workStop, Symbols.work)])
                          if (stop != null)
                            Marker(
                              point: stop.point,
                              width: 34,
                              height: 34,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: GB.ink,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: GB.accent, width: 2),
                                ),
                                child: Icon(icon, size: 18, color: GB.accent),
                              ),
                            ),
                      ],
                    ),
                    if (widget.showTiles) mapAttribution(),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: top + 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PlaceSearch(
                    onPick: (p) => _map.move(p.point, 15.5),
                    trailing: _LineButton(line: prefs.line, onTap: () => _pickLine(context, prefs, feed)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FreshnessPill(),
                      const Spacer(),
                      SquareButton(
                        icon: Symbols.my_location,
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
                ],
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 104 + MediaQuery.of(context).padding.bottom,
              child: _DirectionSheet(
                model: model,
                feed: feed,
                prefs: prefs,
                direction: direction,
                onDirection: (d) => setState(() => _direction = d),
                onFocusBus: (p) => _map.move(p, 15),
                onSetStop: ([work]) => SetStopScreen.open(context, model: model!, prefs: prefs, work: work, showTiles: widget.showTiles),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickLine(BuildContext context, Prefs prefs, Feed feed) {
    final lines = {'G1', 'G2', ...feed.routes.map((r) => r.route.line)}.toList()..sort();
    return showGbSheet(
      context,
      title: 'Line',
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final l in lines)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Symbols.directions_bus, color: l == prefs.line ? GB.greenText : sheetContext.gb.muted),
              title: Text(l, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              trailing: l == prefs.line ? const Icon(Symbols.check) : null,
              onTap: () {
                prefs.setLine(l);
                setState(() => _direction = null);
                Navigator.of(sheetContext).pop();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _confirmPickup(BuildContext context, Prefs prefs, RouteModel model, LatLng point, Direction direction) async {
    final p = model.line(direction).project(point);
    if (p == null) return;
    if (p.offset > 1200) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('That spot is too far from the bus line. Move the pin closer to the green route line.')));
      return;
    }
    final near = model.nearestStation(p.point);
    final label = near == null ? 'On the route' : stationLabel(near);
    await showGbSheet(
      context,
      title: 'Wait here?',
      builder: (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your stop: $label, for buses to ${model.destination(direction)}.', style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 6),
            Text('The pin snapped to the bus line. Times will be counted to this spot.', style: TextStyle(fontSize: 14, color: sheetContext.gb.muted)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Set as my home stop',
              onTap: () {
                prefs.setHomeStop(Pickup(label: label, point: p.point, direction: direction.name));
                Navigator.of(sheetContext).pop();
              },
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Set as my work stop',
              secondary: true,
              onTap: () {
                prefs.setWorkStop(Pickup(label: label, point: p.point, direction: direction.name));
                Navigator.of(sheetContext).pop();
              },
            ),
          ],
        );
      },
    );
  }
}

class _LineButton extends StatelessWidget {
  const _LineButton({required this.line, required this.onTap});
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Line $line, change',
    child: InkWell(
      borderRadius: BorderRadius.circular(GB.pill),
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.only(left: 16, right: 10),
        decoration: BoxDecoration(color: GB.ink, borderRadius: BorderRadius.circular(GB.pill)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Line $line',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 16),
            ),
            const Icon(Symbols.keyboard_arrow_down, color: GB.accent, size: 22),
          ],
        ),
      ),
    ),
  );
}

class _DirectionSheet extends StatelessWidget {
  const _DirectionSheet({
    required this.model,
    required this.feed,
    required this.prefs,
    required this.direction,
    required this.onDirection,
    required this.onFocusBus,
    required this.onSetStop,
  });
  final RouteModel? model;
  final Feed feed;
  final Prefs prefs;
  final Direction direction;
  final ValueChanged<Direction> onDirection;
  final ValueChanged<LatLng> onFocusBus;
  final void Function([bool? work]) onSetStop;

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
              const SizedBox(height: 10),
              _StopsStrip(prefs: prefs, onTap: onSetStop),
              const SizedBox(height: 12),
              ..._body(context, m, muted),
            ],
          ],
        ),
      ),
    );
  }

  /// No stop set: list the line's buses with where each one is, so the screen is useful without a stop.
  List<Widget> _noStopBody(BuildContext context, RouteModel m, TextStyle muted) {
    final p = _SheetPalette.of(context);
    final placed = [
      for (final b in feed.buses)
        if (m.place(b) case final x? when x.direction == direction) x,
    ];
    return [
      Row(
        children: [
          Expanded(
            child: Text('${m.route.line} buses now', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          Semantics(
            button: true,
            label: 'Set my stop',
            child: InkWell(
              borderRadius: BorderRadius.circular(GB.pill),
              onTap: () => onSetStop(),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: GB.accent, borderRadius: BorderRadius.circular(GB.pill)),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.location_on, size: 16, color: GB.ink),
                    SizedBox(width: 4),
                    Text(
                      'Set my stop',
                      style: TextStyle(color: GB.ink, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (placed.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text('No buses to ${m.destination(direction)} right now.', style: muted),
        )
      else
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [for (final b in placed) _BusRow(model: m, placed: b, palette: p, direction: direction, onTap: () => onFocusBus(b.bus.point))],
          ),
        ),
    ];
  }

  List<Widget> _body(BuildContext context, RouteModel m, TextStyle muted) {
    final pickup = prefs.pickup;
    if (pickup == null) return _noStopBody(context, m, muted);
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
    final resting = bus.bus.resting;
    final shown = ahead.length > 3 ? ahead.sublist(ahead.length - 3) : ahead; // the last few stops before the pickup
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(next.waiting ? 'Bus waiting at the stop' : 'Next at your stop', style: muted),
                ApproxText(
                  next.waiting ? 'Not before ≈${next.minutes} min' : '≈${next.minutes} min',
                  style: num(next.waiting ? 28 : 40, color: _SheetPalette.of(context).fg, height: 1),
                ),
              ],
            ),
          ),
          if (speed != null || resting)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(resting ? 'Resting' : '$speed km/h', style: num(20, color: _SheetPalette.of(context).fg)),
                Text(resting ? 'not moving for a while' : 'avg speed', style: muted.copyWith(fontSize: 13)),
              ],
            ),
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        label: 'Stops ahead',
        container: true,
        child: StopTimeline(
          colors: _SheetPalette.of(context).timeline,
          children: [
            if (passed != null)
              StopRow(name: stationLabel(passed.$1), trailing: 'passed', state: StopState.passed, above: TimelineLine.none, below: TimelineLine.solid),
            StopRow(
              name: near != null && near != passed?.$1 && !ahead.any((l) => l.$1 == near) ? stationLabel(near) : 'On the way',
              trailing: 'now',
              state: StopState.bus,
              above: passed != null ? TimelineLine.solid : TimelineLine.none,
              below: TimelineLine.dashed,
            ),
            if (ahead.length > shown.length)
              StopRow(name: '${ahead.length - shown.length} more', trailing: '', state: StopState.more, above: TimelineLine.dashed, below: TimelineLine.dashed),
            for (final l in shown)
              StopRow(
                name: stationLabel(l.$1),
                trailing: '≈${((l.$2 - busAt) / mPerMin).round()} min',
                state: StopState.next,
                above: TimelineLine.dashed,
                below: TimelineLine.dashed,
              ),
            StopRow(
              name: 'Your stop, ${pickup.label}',
              trailing: next.waiting ? 'not before ≈${next.minutes} min' : '≈${next.minutes} min',
              state: StopState.pickup,
              above: TimelineLine.dashed,
              below: TimelineLine.none,
            ),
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

/// One row of the Bus details timeline: a stop and when this bus reaches it (null = already passed).
typedef StopTime = ({String name, DateTime? at, StopState state});

/// Estimated clock time this bus reaches a point [along] metres down its line.
DateTime _arrival(PlacedBus p, double along, DateTime now) {
  final speed = (p.bus.speedKmh != null && p.bus.speedKmh! >= 8) ? p.bus.speedKmh! : fallbackSpeedKmh;
  final minutes = math.max(0.0, along - p.projection.along) / (speed * 1000 / 60);
  return now.add(Duration(seconds: (minutes * 60).round()));
}

/// The stops this bus will reach, with times from its ETA along the route: the last passed stop,
/// the next two before your stop, your stop, and (if set and ahead) your work stop, with the stops
/// in between collapsed into "N more stops".
({DateTime? stop, DateTime? work, List<StopTime> rows}) busDetailStops(RouteModel m, PlacedBus p, Pickup? pickup, Pickup? workStop, DateTime now) {
  final line = m.line(p.direction);
  final busAt = p.projection.along;
  final stopAt = pickup != null && pickup.direction == p.direction.name ? line.project(pickup.point)?.along : null;
  final rows = <StopTime>[];
  if (stopAt == null || stopAt < busAt - 30) return (stop: null, work: null, rows: rows);
  final workAt = workStop != null && workStop.direction == p.direction.name ? line.project(workStop.point)?.along : null;
  final hasWork = workAt != null && workAt > stopAt + 150;
  final landmarks = m.landmarks(p.direction);
  (Station, double)? passed;
  final before = <(Station, double)>[];
  var between = 0;
  for (final l in landmarks) {
    if (l.$2 <= busAt) {
      passed = l;
    } else if (l.$2 < stopAt - 150) {
      before.add(l);
    } else if (hasWork && l.$2 > stopAt + 150 && l.$2 < workAt - 150) {
      between++;
    }
  }
  if (passed != null) rows.add((name: stationLabel(passed.$1), at: null, state: StopState.passed));
  for (final l in before.length > 2 ? before.sublist(before.length - 2) : before) {
    rows.add((name: stationLabel(l.$1), at: _arrival(p, l.$2, now), state: StopState.next));
  }
  final stopTime = _arrival(p, stopAt, now);
  rows.add((name: 'Your stop, ${pickup!.label}', at: stopTime, state: StopState.pickup));
  DateTime? workTime;
  if (hasWork) {
    if (between > 0) rows.add((name: '$between more stop${between == 1 ? '' : 's'}', at: null, state: StopState.more));
    workTime = _arrival(p, workAt, now);
    rows.add((name: '${workStop!.label}, your work stop', at: workTime, state: StopState.work));
  }
  return (stop: stopTime, work: workTime, rows: rows);
}

/// Bus details: where it is, when it reaches your stop and the stops after, and your work stop if set.
Future<void> showBusDetail(BuildContext context, RouteModel model, PlacedBus p) {
  final scope = AppScope.of(context);
  return showGbSheet(
    context,
    title: 'Bus to ${model.destination(p.direction)}',
    builder: (sheetContext) {
      return ListenableBuilder(
        listenable: Listenable.merge([scope.feed, scope.prefs]),
        builder: (context, _) {
          final c = context.gb;
          final light = Theme.of(context).brightness == Brightness.light;
          final near = model.nearestStation(p.bus.point);
          final prefs = scope.prefs;
          final pickup = prefs.pickups.where((x) => x.direction == p.direction.name).firstOrNull;
          final now = DateTime.now();
          final d = busDetailStops(model, p, pickup, prefs.workGetOff, now);
          final speed = p.bus.speedKmh;
          final colors = TimelineColors(
            bg: c.page,
            fg: c.text,
            muted: c.muted,
            solid: light ? GB.ink : GB.accent,
            dash: light ? const Color(0xFFC9CCC4) : GB.inkLine,
            ring: light ? GB.ink : Colors.white,
            light: light,
            targetStop: true,
          );
          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.72),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${near == null ? 'On the route' : 'Now at ${stationLabel(near)}'}${p.bus.resting
                        ? ', resting'
                        : speed != null
                        ? ', avg ${speed.round()} km/h'
                        : ''}',
                    style: const TextStyle(fontSize: 17),
                  ),
                  const SizedBox(height: 8),
                  const Align(alignment: Alignment.centerLeft, child: FreshnessPill()),
                  const SizedBox(height: 18),
                  if (d.stop == null)
                    Text(
                      pickup == null ? 'Set a stop to see when it reaches you' : 'This bus has passed your stop',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: c.text),
                    )
                  else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('At your stop in', style: TextStyle(fontSize: 15, color: c.muted)),
                              ApproxText('≈${d.stop!.difference(now).inMinutes} min', style: num(52, weight: FontWeight.w500, height: 1)),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: ApproxText('${pickup!.label} ≈${clock(d.stop!)}', style: num(15)),
                        ),
                      ],
                    ),
                    if (d.work != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: c.fill, borderRadius: BorderRadius.circular(GB.radius)),
                        child: Row(
                          children: [
                            const Icon(Symbols.work, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(text: 'You reach '),
                                    TextSpan(
                                      text: prefs.workStop!.label,
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                            ApproxText('≈${clock(d.work!)}', style: num(17)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'NEXT STOPS',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.7, color: c.muted),
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      label: 'Next stops',
                      container: true,
                      child: StopTimeline(
                        colors: colors,
                        children: [
                          for (final (i, r) in d.rows.indexed)
                            StopRow(
                              name: r.name,
                              trailing: r.state == StopState.passed ? 'passed' : (r.at == null ? '' : '≈${clock(r.at!)}'),
                              state: r.state,
                              above: i == 0
                                  ? TimelineLine.none
                                  : (r.state == StopState.more || d.rows[i - 1].state == StopState.more ? TimelineLine.dashed : TimelineLine.solid),
                              below: i == d.rows.length - 1
                                  ? TimelineLine.none
                                  : (r.state == StopState.more || d.rows[i + 1].state == StopState.more ? TimelineLine.dashed : TimelineLine.solid),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Alert me before it arrives',
                    onTap: prefs.pickups.isEmpty
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            showNewAlert(context, prefs);
                          },
                  ),
                  const SizedBox(height: 8),
                  PrimaryButton(
                    label: 'Follow on Lock Screen',
                    secondary: true,
                    onTap: () =>
                        ScaffoldMessenger.of(context)
                            .showSnackBar(const SnackBar(content: Text('Following on the Lock Screen works in the iPhone and Android app.'))),
                  ),
                ],
              ),
            ),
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
  TimelineColors get timeline => TimelineColors(bg: bg, fg: fg, muted: muted, solid: solid, dash: dash, ring: ring, light: light, targetStop: light);
}

/// One bus in the no-stop list: its number, which station it is at, where it is going next.
class _BusRow extends StatelessWidget {
  const _BusRow({required this.model, required this.placed, required this.palette, required this.direction, required this.onTap});
  final RouteModel model;
  final PlacedBus placed;
  final _SheetPalette palette;
  final Direction direction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bus = placed.bus;
    final at = model.nearestStation(bus.point);
    final busAt = placed.projection.along;
    Station? next;
    for (final l in model.landmarks(direction)) {
      if (l.$2 > busAt + 50) {
        next = l.$1;
        break;
      }
    }
    final detail = bus.resting
        ? 'To ${model.destination(direction)}, resting'
        : next == null
        ? 'To ${model.destination(direction)}'
        : 'To ${model.destination(direction)}, next ${stationLabel(next)}';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: palette.tabBg, borderRadius: BorderRadius.circular(GB.radiusSmall)),
              child: Text(bus.busNum ?? '·', style: num(20, color: palette.fg)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    at == null ? 'On the route' : 'At ${stationLabel(at)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: palette.muted),
                  ),
                ],
              ),
            ),
            Icon(Symbols.chevron_right, size: 20, color: palette.muted),
          ],
        ),
      ),
    );
  }
}

/// Your two saved stops, always visible: the name when set (with a check), or "Add" when not. Tap to change.
class _StopsStrip extends StatelessWidget {
  const _StopsStrip({required this.prefs, required this.onTap});
  final Prefs prefs;
  final void Function([bool? work]) onTap;

  @override
  Widget build(BuildContext context) {
    final p = _SheetPalette.of(context);
    Widget pill(IconData icon, String kind, Pickup? stop, bool work) => Expanded(
      child: Semantics(
        button: true,
        label: stop == null ? 'Add your $kind stop' : '$kind stop ${stop.label}, tap to change',
        child: InkWell(
          borderRadius: BorderRadius.circular(GB.pill),
          onTap: () => onTap(work),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: p.tabBg, borderRadius: BorderRadius.circular(GB.pill)),
            child: Row(
              children: [
                Icon(icon, size: 16, color: stop == null ? p.muted : p.fg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    stop == null ? 'Add $kind stop' : stop.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: stop == null ? p.muted : p.fg),
                  ),
                ),
                Icon(stop == null ? Symbols.add : Symbols.check_circle, size: 16, color: stop == null ? p.muted : GB.accent),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(children: [pill(Symbols.home, 'Home', prefs.homeStop, false), const SizedBox(width: 8), pill(Symbols.work, 'Work', prefs.workStop, true)]);
  }
}
