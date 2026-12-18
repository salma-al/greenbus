import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';

/// How often the map asks our backend for buses while it is on screen.
/// The backend itself calls the official API at most once per 5 s for everyone.
const livePollInterval = Duration(seconds: 5);

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.api, this.showTiles = true});

  final GreenBusApi api;

  /// Off in tests, which have no network for map tiles.
  final bool showTiles;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  List<BusRoute> _routes = [];
  LiveData? _live;
  String? _error;
  String _selectedLine = 'G1';
  Timer? _timer;
  bool _polling = false;
  final _mapController = MapController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadRoutes();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // Poll only while the app is in the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _startPolling() {
    _timer?.cancel();
    _refreshLive();
    _timer = Timer.periodic(livePollInterval, (_) => _refreshLive());
  }

  Future<void> _loadRoutes() async {
    try {
      final routes = await widget.api.routes();
      if (!mounted) return;
      setState(() => _routes = routes);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load routes');
    }
  }

  Future<void> _refreshLive() async {
    if (_polling) return; // never stack requests
    _polling = true;
    try {
      final live = await widget.api.live();
      if (!mounted) return;
      setState(() {
        _live = live;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'No connection to the bus feed');
    } finally {
      _polling = false;
    }
  }

  BusRoute? get _route {
    for (final r in _routes) {
      if (r.line == _selectedLine) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final route = _route;
    final color = route != null ? _parseColor(route.color) : Colors.green;
    final buses = (_live?.buses ?? []).where((b) => b.line == _selectedLine).toList();
    final lines = {..._routes.map((r) => r.line), 'G1', 'G2'}.toList()..sort();

    return Scaffold(
      appBar: AppBar(
        title: const Text('GreenBus'),
        actions: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(line),
                selected: _selectedLine == line,
                onSelected: (_) => setState(() => _selectedLine = line),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(initialCenter: LatLng(30.0, 31.2), initialZoom: 11),
            children: [
              if (widget.showTiles)
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.salmaal.greenbus',
                ),
              if (route != null)
                PolylineLayer(polylines: [
                  Polyline(points: route.back, color: color.withValues(alpha: 0.45), strokeWidth: 4),
                  Polyline(points: route.go, color: color, strokeWidth: 5),
                ]),
              if (route != null)
                MarkerLayer(markers: [
                  for (final s in route.stations)
                    Marker(
                      point: s.point,
                      width: 18,
                      height: 18,
                      child: Tooltip(
                        message: s.name,
                        triggerMode: TooltipTriggerMode.tap,
                        child: _StationDot(color: color),
                      ),
                    ),
                ]),
              MarkerLayer(markers: [
                for (final b in buses)
                  Marker(point: b.point, width: 44, height: 44, child: BusMarker(bus: b, color: color)),
              ]),
              if (widget.showTiles)
                SimpleAttributionLayer.singleLink(text: '© OpenStreetMap contributors'),
            ],
          ),
          Positioned(left: 12, right: 12, bottom: 24, child: _StatusCard(live: _live, error: _error, busCount: buses.length, line: _selectedLine)),
        ],
      ),
    );
  }
}

Color _parseColor(String hex) {
  final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return v == null ? Colors.green : Color(0xFF000000 | v);
}

class _StationDot extends StatelessWidget {
  const _StationDot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 3),
        ),
      );
}

/// A bus: an arrow pointing the way it's driving, or a dot when the heading is unknown.
class BusMarker extends StatelessWidget {
  const BusMarker({super.key, required this.bus, required this.color});
  final Bus bus;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final heading = bus.heading;
    return Container(
      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: color, width: 3)),
      child: heading == null
          ? Icon(Icons.directions_bus, color: color, size: 24)
          : Transform.rotate(
              angle: heading * math.pi / 180,
              child: Icon(Icons.navigation, color: color, size: 26, semanticLabel: 'Bus heading ${heading.round()}°'),
            ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.live, required this.error, required this.busCount, required this.line});
  final LiveData? live;
  final String? error;
  final int busCount;
  final String line;

  @override
  Widget build(BuildContext context) {
    final String text;
    if (error != null) {
      text = error!;
    } else if (live == null) {
      text = 'Loading buses…';
    } else {
      final age = DateTime.now().difference(live!.fetchedAt).inSeconds;
      final when = live!.stale ? 'Official feed is down, data is $age s old' : 'Updated $age s ago';
      text = busCount == 0 ? 'No $line buses running right now · $when' : '$busCount $line ${busCount == 1 ? 'bus' : 'buses'} · $when';
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}
