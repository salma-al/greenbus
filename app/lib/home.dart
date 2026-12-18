import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'alerts.dart';
import 'feed.dart';
import 'geo.dart';
import 'live_map.dart';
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
            const SizedBox(height: 10),
            Row(
              children: [
                Flexible(
                  child: Text(
                    pickup == null ? 'No pickup yet' : 'Your usual pickup: ${pickup.label}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                InfoButton(label: 'How pickups work', onTap: () => PickupGuide.show(context)),
              ],
            ),
            const SizedBox(height: 6),
            _MiniMap(model: model, feed: feed, pickup: pickup?.point, direction: direction, onOpen: () => onOpenTab(1)),
            const SizedBox(height: 14),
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
                  child: _Tile(
                    small: 'Ride home',
                    big: finish == null ? 'Set' : '≈${clock(finish)}',
                    background: c.block,
                    bigColor: GB.accent,
                    smallColor: GB.mutedOnInk,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RideHomeScreen())),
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

class _ActiveAlerts extends StatelessWidget {
  const _ActiveAlerts({required this.prefs, required this.now, required this.onOpen});
  final Prefs prefs;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.gb;
    final on = prefs.alerts.where((a) => a.on).toList();
    return Material(
      color: c.fill,
      borderRadius: BorderRadius.circular(GB.radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(GB.radius),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Active alerts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                  Icon(Icons.chevron_right, color: c.muted),
                ],
              ),
              for (final a in on.take(3))
                SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: c.block,
                        child: Icon(a.kind == 'zone' ? Icons.radar : Icons.schedule, size: 18, color: GB.accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alertTitle(a, prefs),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              alertSchedule(a),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: num(13, weight: FontWeight.w400, color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      if (alertActiveNow(a, now)) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? GB.accent : GB.greenText, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        alertState(a, now),
                        style: num(13, weight: FontWeight.w500, color: c.text),
                      ),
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
            height: 220,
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
        sub = 'Leave in $leave min to catch it · ±${eta.spread} min';
      } else if (leave == 0) {
        sub = 'Leave now to catch it · ±${eta.spread} min';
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
