import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'geo.dart';
import 'live_map.dart';
import 'places.dart';
import 'prefs.dart';
import 'theme.dart';
import 'widgets.dart';

/// "Set a stop": a pin fixed in the middle, the rider moves the map (or searches) until it sits
/// where they wait, then confirms. The pin snaps to the bus line for the direction of that stop.
class SetStopScreen extends StatefulWidget {
  const SetStopScreen({super.key, required this.model, required this.prefs, this.work, this.showTiles = true});

  final RouteModel model;
  final Prefs prefs;

  /// Preselects the Work chip (null = whichever is still empty, Home first).
  final bool? work;
  final bool showTiles;

  static Future<void> open(BuildContext context, {required RouteModel model, required Prefs prefs, bool? work, bool showTiles = true}) => Navigator.of(context)
      .push(
        MaterialPageRoute<void>(
          builder: (_) => SetStopScreen(model: model, prefs: prefs, work: work, showTiles: showTiles),
        ),
      );

  @override
  State<SetStopScreen> createState() => _SetStopScreenState();
}

class _SetStopScreenState extends State<SetStopScreen> {
  final _map = MapController();
  late bool _work = widget.work ?? (widget.prefs.homeStop != null && widget.prefs.workStop == null);
  late LatLng _center;
  String? _message;

  Prefs get prefs => widget.prefs;
  RouteModel get model => widget.model;
  Direction get _dir => dirNamed(_work ? prefs.eveningDir : prefs.morningDir);

  @override
  void initState() {
    super.initState();
    final existing = _work ? prefs.workStop : prefs.homeStop;
    _center = existing?.point ?? prefs.homeStop?.point ?? prefs.workStop?.point ?? const LatLng(30.03, 31.2);
  }

  void _goTo(LatLng p) {
    _map.move(p, 16);
    setState(() {
      _message = null;
      _center = p;
    });
  }

  Future<void> _useMyLocation() async {
    final p = await Places.locate();
    if (!mounted) return;
    if (p == null) {
      setState(() => _message = 'Couldn\'t get your location. Check that Location is on, or move the map instead.');
      return;
    }
    _goTo(p);
  }

  void _confirm() {
    final snapped = model.line(_dir).project(_center);
    if (snapped == null || snapped.offset > 1200) {
      setState(() => _message = 'That spot is too far from the bus line. Move the pin closer to the green route.');
      return;
    }
    final near = model.nearestStation(snapped.point);
    final stop = Pickup(label: near == null ? 'On the route' : stationLabel(near), point: snapped.point, direction: _dir.name);
    if (_work) {
      prefs.setWorkStop(stop);
    } else {
      prefs.setHomeStop(stop);
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${_work ? 'Work' : 'Home'} stop saved: ${stop.label}')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final top = MediaQuery.of(context).padding.top;
    final bottom = MediaQuery.of(context).padding.bottom;
    final colors = context.gb;
    return Scaffold(
      backgroundColor: colors.page,
      body: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: dark ? const Color(0xFF1A1C19) : GB.mapLight,
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(initialCenter: _center, initialZoom: 15, onPositionChanged: (camera, _) => _center = camera.center),
                children: [
                  if (widget.showTiles) mapTiles(context, dark),
                  PolylineLayer(
                    polylines: [Polyline(points: model.line(_dir).points, strokeWidth: 5, color: GB.accent.withValues(alpha: 0.9))],
                  ),
                  if (widget.showTiles) mapAttribution(),
                ],
              ),
            ),
          ),
          // The pin stays in the middle; its tip is the map's centre.
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 44),
                child: Icon(Symbols.location_on, size: 44, color: GB.ink, fill: 1),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: top + 10,
            child: PlaceSearch(
              leading: SquareButton(
                icon: Symbols.arrow_back,
                label: 'Back',
                background: Colors.white,
                color: GB.ink,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              onPick: (p) => _goTo(p.point),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 210 + bottom,
            child: SquareButton(icon: Symbols.my_location, label: 'Use my location', background: Colors.white, color: GB.ink, onTap: _useMyLocation),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 12 + bottom,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.page,
                borderRadius: BorderRadius.circular(GB.radius),
                boxShadow: const [BoxShadow(color: Color(0x33111311), blurRadius: 24)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _KindChip(icon: Symbols.home, label: 'Home stop', selected: !_work, onTap: () => setState(() => _work = false)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KindChip(icon: Symbols.work, label: 'Work stop', selected: _work, onTap: () => setState(() => _work = true)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    prefs.homeStop == null && prefs.workStop == null
                        ? 'No stop saved yet.'
                        : 'Saved: ${[if (prefs.homeStop != null) 'Home ${prefs.homeStop!.label}', if (prefs.workStop != null) 'Work ${prefs.workStop!.label}'].join(' · ')}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _message ?? 'Move the map so the pin is where you wait.',
                    style: TextStyle(fontSize: 14, color: _message == null ? colors.muted : GB.danger),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 58,
                    child: FilledButton(
                      onPressed: _confirm,
                      style: FilledButton.styleFrom(
                        backgroundColor: GB.ink,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                      child: const Text('Confirm stop'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(GB.pill),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: selected ? GB.accent : context.gb.fill, borderRadius: BorderRadius.circular(GB.pill)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: selected ? GB.ink : context.gb.muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w500, color: selected ? GB.ink : context.gb.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
