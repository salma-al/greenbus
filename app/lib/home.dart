import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'alerts.dart';
import 'feed.dart';
import 'geo.dart';
import 'live_map.dart';
import 'my_trips.dart';
import 'prefs.dart';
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
                SquareButton(icon: Icons.notifications_none, label: 'Alerts', onTap: () => onOpenTab(2)),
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
                          ? const Icon(Icons.person_outline, color: GB.ink)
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
              walkMinutes: prefs.walkMinutes,
              onTap: () => onOpenTab(1),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _Tile(
                    small: 'Bus after that',
                    big: etas.length > 1 ? '≈${etas[1].minutes} min' : '–',
                    background: c.fill,
                    bigColor: c.text,
                    smallColor: c.muted,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: prefs.rideHomeOn
                      ? _Tile(
                          small: 'Ride home',
                          big: finish == null ? 'Set' : '≈${clock(finish)}',
                          background: c.block,
                          bigColor: GB.accent,
                          smallColor: GB.mutedOnInk,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen())),
                        )
                      : _SetUpTile(
                          onTap: () {
                            prefs.setRideHome(true);
                            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen()));
                          },
                        ),
                ),
              ],
            ),
            if (prefs.alerts.any((a) => a.on)) ...[const SizedBox(height: 8), _ActiveAlerts(prefs: prefs, now: now, onOpen: () => onOpenTab(2))],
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
      label: setUp ? 'Your trip: $line to $destination from $pickup. Change in My trips' : 'Pick your line and pickup',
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
                              'Pick your line and pickup',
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
                Icon(Icons.chevron_right, size: 18, color: c.muted),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dashed Ride home tile while the optional feature isn't set up.
class _SetUpTile extends StatelessWidget {
  const _SetUpTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: 'Set up Ride home, optional',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(GB.radius),
        onTap: onTap,
        child: CustomPaint(
          painter: DashedBorderPainter(color: dark ? GB.inkLine : const Color(0xFFC4C8BE), radius: GB.radius),
          child: Container(
            height: 80,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ride home',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: c.muted),
                      ),
                    ),
                    Text('Optional', style: TextStyle(fontSize: 12, color: c.muted)),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.add, size: 18, color: c.text),
                    const SizedBox(width: 6),
                    const Flexible(
                      child: Text(
                        'Set up',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveAlerts extends StatelessWidget {
  const _ActiveAlerts({required this.prefs, required this.now, required this.onOpen});
  final Prefs prefs;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final on = prefs.alerts.where((a) => a.on).take(3).toList();
    return Material(
      color: c.fill,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Active alerts', style: TextStyle(fontSize: 13, color: c.muted)),
                  ),
                  const Text('See all', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
              for (var i = 0; i < on.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    border: i < on.length - 1 ? Border(bottom: BorderSide(color: dark ? GB.inkLine : const Color(0xFFDFE1DB))) : null,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: dark ? c.blockInner : Colors.white, shape: BoxShape.circle),
                        child: Icon(on[i].kind == 'zone' ? Icons.radar : Icons.schedule, size: 18, color: c.text),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alertTitle(on[i], prefs),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              alertActiveNow(on[i], now) && on[i].kind == 'zone' ? '${on[i].value} m zone · until ${hhmm(on[i].to)}' : alertSchedule(on[i]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: num(12, weight: FontWeight.w400, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (alertActiveNow(on[i], now)) ...[
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: dark ? GB.accent : GB.greenText, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                      ],
                      Text(alertState(on[i], now), style: num(12, color: c.text)),
                    ],
                  ),
                ),
            ],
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
            height: 140,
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
    required this.walkMinutes,
    required this.onTap,
  });
  final List<Eta> etas;
  final RouteModel? model;
  final bool pickupSet;
  final Direction direction;
  final Freshness freshness;
  final int walkMinutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String sub;
    if (!pickupSet) {
      title = 'Set your pickup';
      sub = 'Press and hold on the Live map where you wait';
    } else if (etas.isNotEmpty) {
      final eta = etas.first;
      final leave = eta.minutes - walkMinutes;
      title = 'Next bus in ≈${eta.minutes} min';
      if (leave > 0) {
        sub = 'Leave in $leave min ($walkMinutes min walk)';
      } else if (leave == 0) {
        sub = 'Leave now ($walkMinutes min walk)';
      } else if (etas.length > 1) {
        sub = 'Too close to catch. Next in ≈${etas[1].minutes} min';
      } else {
        sub = 'Hurry, it\'s close · to ${model?.destination(direction) ?? ''}';
      }
    } else if (freshness == Freshness.offHours) {
      title = 'No buses right now';
      sub = 'Buses start running ≈5:00';
    } else {
      title = 'No bus on its way yet';
      sub = 'To ${model?.destination(direction) ?? 'your pickup'}. We\'ll show it the moment one is';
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
                    child: Icon(Icons.arrow_forward, color: Colors.white),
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
  const _Tile({required this.big, required this.small, required this.background, required this.bigColor, required this.smallColor, this.onTap});
  final String big;
  final String small;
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
          padding: const EdgeInsets.fromLTRB(24, 0, 16, 0),
          alignment: Alignment.centerLeft,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(small, style: TextStyle(fontSize: 13, color: smallColor)),
                  ),
                  if (onTap != null) Icon(Icons.arrow_forward, size: 16, color: smallColor),
                ],
              ),
              ApproxText(big, style: num(26, color: bigColor, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }
}
