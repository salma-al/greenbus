import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'alerts.dart';
import 'feed.dart';
import 'geo.dart';
import 'live_map.dart';
import 'my_trips.dart';
import 'ride_home.dart';
import 'theme.dart';
import 'widgets.dart';

String greeting(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  return 'Good evening';
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return Live(
      builder: (context, prefs, feed) {
        final c = context.gb;
        final model = feed.routeFor(prefs.line);
        final now = DateTime.now();
        // An alert that's running now decides which pickup we follow; otherwise the current trip does.
        final active = prefs.alerts.where((a) => alertActiveNow(a, now) && a.pickupIndex < prefs.pickups.length).firstOrNull;
        final pickup = active != null ? prefs.pickups[active.pickupIndex] : prefs.pickup;
        final direction = active != null ? dirOf(pickup) : dirNamed(prefs.tripDirection(now));
        final etas = (model != null && pickup != null) ? model.etasTo(pickup.point, direction, feed.buses) : <Eta>[];
        final finish = rideHomeFinish(prefs);

        return ListView(
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 120),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      prefs.name.isEmpty ? greeting(DateTime.now()) : '${greeting(DateTime.now())},\n${prefs.name}',
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w400, height: 1.05, letterSpacing: -1),
                    ),
                  ),
                ),
                SquareButton(icon: Symbols.notifications, label: 'Alerts', onTap: () => onOpenTab(2)),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: 'Settings',
                  child: GestureDetector(
                    onTap: () => onOpenTab(3),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: GB.accent,
                      child: prefs.name.isEmpty
                          ? const Icon(Symbols.person, color: GB.ink)
                          : Text(
                              prefs.name.characters.first.toUpperCase(),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: GB.ink),
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _LinePill(
              line: prefs.line,
              destination: model?.destination(direction) ?? (direction == Direction.go ? 'Nasr City' : 'October'),
              pickup: pickup?.label,
              onTap: () => MyTripsScreen.open(
                context,
                onOpenMap: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  onOpenTab(1);
                },
              ),
            ),
            const SizedBox(height: 12),
            _MiniMap(model: model, feed: feed, pickup: pickup?.point, direction: direction, onOpen: () => onOpenTab(1)),
            const SizedBox(height: 12),
            _NextBusCard(
              etas: etas,
              model: model,
              pickupSet: pickup != null,
              direction: direction,
              freshness: feed.freshness,
              stopLabel: pickup?.label,
              now: now,
              onTap: pickup == null ? prefs.openMapToSetStop : () => onOpenTab(1),
            ),
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                // One optional tile: Ride home if it's set up, else the next alert, else nothing.
                final next = prefs.rideHomeOn ? null : nextAlert(prefs, now);
                final Widget? second = prefs.rideHomeOn
                    ? _Tile(
                        icon: Symbols.home,
                        small: 'Ride home',
                        big: !prefs.workdaySet ? 'Set work day' : (finish == null ? 'Set' : '≈${clock(finish)}'),
                        background: c.block,
                        bigColor: GB.accent,
                        smallColor: GB.mutedOnInk,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen())),
                      )
                    : next == null
                    ? null
                    : _Tile(
                        icon: Symbols.notifications,
                        small: 'Next alert',
                        big: next.$2,
                        suffix: next.$3,
                        background: c.fill,
                        bigColor: c.text,
                        smallColor: c.muted,
                        onTap: () => onOpenTab(2),
                      );
                return Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        icon: Symbols.directions_bus,
                        small: 'Bus after that',
                        big: etas.length > 1 ? '≈${etas[1].minutes} min' : '–',
                        background: c.fill,
                        bigColor: c.text,
                        smallColor: c.muted,
                      ),
                    ),
                    if (second != null) ...[const SizedBox(width: 8), Expanded(child: second)],
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// The line and trip under the greeting. Opens My trips to change them.
class _LinePill extends StatelessWidget {
  const _LinePill({required this.line, required this.destination, required this.pickup, required this.onTap});
  final String line;
  final String destination;
  final String? pickup;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final setUp = pickup != null;
    return Semantics(
      button: true,
      label: setUp ? 'Your trip: $line to $destination from $pickup. Change in My trips' : 'Pick your line and stop',
      excludeSemantics: true,
      child: Material(
        color: c.fill,
        borderRadius: BorderRadius.circular(GB.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(GB.pill),
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                const SizedBox(width: 8),
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: setUp ? c.block : GB.accent, borderRadius: BorderRadius.circular(GB.pill)),
                  child: Text(
                    line,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: setUp ? GB.accent : GB.ink),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: setUp
                      ? Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'To $destination',
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              TextSpan(
                                text: ' · from $pickup',
                                style: TextStyle(color: c.muted),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pick your line and stop',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'So times count to where you wait',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: c.muted),
                            ),
                          ],
                        ),
                ),
                if (setUp) Text('Change', style: TextStyle(fontSize: 13, color: c.muted)),
                Icon(Symbols.chevron_right, size: 18, color: c.muted),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMap extends StatelessWidget {
  const _MiniMap({required this.model, required this.feed, required this.pickup, required this.direction, required this.onOpen});
  final RouteModel? model;
  final Feed feed;
  final LatLng? pickup;
  final Direction direction;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final m = model;
    return Semantics(
      button: true,
      label: 'Open the live map',
      child: GestureDetector(
        onTap: onOpen,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(GB.radius),
          child: SizedBox(
            height: 290,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: GB.ink,
                    child: m == null
                        ? const SizedBox()
                        : IgnorePointer(
                            child: FlutterMap(
                              key: ValueKey('${m.route.id}-${pickup?.latitude}'),
                              options: MapOptions(
                                initialCameraFit: pickup != null
                                    ? CameraFit.coordinates(
                                        coordinates: [
                                          pickup!,
                                          ...m
                                              .line(direction)
                                              .slice((m.line(direction).project(pickup!)?.along ?? 0) - 4000, m.line(direction).project(pickup!)?.along ?? 0),
                                        ],
                                        padding: const EdgeInsets.all(36),
                                      )
                                    : CameraFit.coordinates(coordinates: m.go.points, padding: const EdgeInsets.all(24)),
                                interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                                backgroundColor: GB.ink,
                              ),
                              children: routeLayers(model: m, direction: direction, buses: feed.buses, dark: true, pickup: pickup, labels: false),
                            ),
                          ),
                  ),
                ),
                const Positioned(left: 14, top: 14, child: FreshnessPill(onDark: true, long: false)),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(GB.pill)),
                    child: const Text(
                      'Open map',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GB.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NextBusCard extends StatelessWidget {
  const _NextBusCard({
    required this.etas,
    required this.model,
    required this.pickupSet,
    required this.direction,
    required this.freshness,
    required this.stopLabel,
    required this.now,
    required this.onTap,
  });
  final List<Eta> etas;
  final RouteModel? model;
  final bool pickupSet;
  final Direction direction;
  final Freshness freshness;
  final String? stopLabel;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String sub;
    if (!pickupSet) {
      title = 'Set your stop';
      sub = 'Pick the place on the map where you wait';
    } else if (etas.isNotEmpty) {
      final eta = etas.first;
      title = 'Next bus in ≈${eta.minutes} min';
      // The bus time at the stop. No walk time anywhere (Salma, 19 Dec).
      sub = 'At ${stopLabel ?? 'your stop'}, ≈${clock(now.add(Duration(minutes: eta.minutes)))}';
    } else if (freshness == Freshness.offHours) {
      title = 'No buses right now';
      sub = 'Buses start running ≈5:00';
    } else {
      title = 'No bus on its way yet';
      sub = 'To ${model?.destination(direction) ?? 'your stop'}. We\'ll show it the moment one is';
    }
    return Semantics(
      button: true,
      label: '$title. $sub',
      child: ExcludeSemantics(
        child: Material(
          color: GB.accent,
          borderRadius: BorderRadius.circular(GB.radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(GB.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ApproxText(title, style: num(21, color: GB.ink)),
                        ApproxText(sub, style: const TextStyle(fontSize: 14, color: GB.onAccentMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: GB.ink,
                    child: Icon(Symbols.arrow_forward, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.big,
    required this.small,
    required this.background,
    required this.bigColor,
    required this.smallColor,
    this.suffix,
    this.onTap,
  });
  final IconData icon;
  final String big;
  final String small;
  final String? suffix;
  final Color background;
  final Color bigColor;
  final Color smallColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(GB.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(GB.radius),
        onTap: onTap,
        child: Container(
          height: 80,
          padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
          alignment: Alignment.centerLeft,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: smallColor),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      small,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: smallColor),
                    ),
                  ),
                  if (onTap != null) Icon(Symbols.arrow_forward, size: 16, color: smallColor),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: ApproxText(
                      big,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: num(big.length > 8 ? 20 : 26, color: bigColor, height: 1.1),
                    ),
                  ),
                  if (suffix != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        suffix!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: smallColor),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
